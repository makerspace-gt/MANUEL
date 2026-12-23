#!/bin/bash
# Speed of Qwen4-35B-A3B Q4 in Gufo, for comparison with qwen4:35b-a3b in Ollama of 2026-12-15 and
# UD-Q5_K_M in llama-server of 2026-12-16. Same load as then: 5 runs after 1 warmup, 512 and 4096 prompt
# tokens, 200 tokens answer, temperature 0. Gufo runs with 32K context and one session, once with its
# default drafter DFlash2 and once without speculation.
# Ollama is stopped for the run, as agreed on 2026-12-23, and started again whatever happens. It runs as the
# quadlet ollama.service with --rm, so podman stop would delete the container: always go through systemctl.
# Expects the model in ~/bench/models/gufo, loaded with gufo model install qwen4-35b-a3b-q4.
set -u
cd ~/bench || exit 1
OUT=results/2026-12-23-gufo-qwen4
MODELS=$HOME/bench/models/gufo
IMG=ghcr.io/gufo-org/toolboxes/gufo-runtime:latest
PORT=8082
mkdir -p "$OUT"
say() { echo "$(date '+%F %T') $*" | tee -a "$OUT/run.log"; }

OLLAMA=http://$(sudo podman port ollama 11434/tcp | head -1)
STOPPED=
finish() {
    kill "${SAMPLER:-}" 2>/dev/null
    sudo podman rm -f -t 5 bench-gufo >/dev/null 2>&1
    if [ -n "$STOPPED" ]; then
        sudo systemctl start ollama.service || say "FEHLER ollama.service startet nicht"
        for _ in $(seq 1 30); do
            curl -fsS -m 2 "$OLLAMA/api/version" >/dev/null 2>&1 && { say "Ollama wieder gestartet"; return; }
            sleep 2
        done
        say "FEHLER Ollama antwortet nach 60 Sekunden nicht"
    fi
}
trap finish EXIT
trap 'say "abgebrochen"; exit 1' INT TERM

# Ollama must be idle, so no summary of the real Zammad breaks off
for _ in $(seq 1 10); do
    loaded=$(curl -fsS -m 10 "$OLLAMA/api/ps" | jq -r '.models[].name')
    if [ -z "$loaded" ] && ! sudo podman logs --since 5m ollama 2>&1 | grep -qE "\[GIN\].*POST"; then break; fi
    say "Ollama ist beschäftigt ($loaded), warte"
    sleep 60
done
[ -z "$loaded" ] || { say "abgebrochen, Ollama 10 Minuten nicht frei"; exit 1; }
sudo systemctl stop ollama.service && STOPPED=1
say "Ollama gestoppt"

{
    uname -r
    rpm-ostree status --booted | sed -n 3,5p
    echo "image $IMG $(sudo podman image inspect "$IMG" --format '{{.Digest}}')"
    cat /sys/class/drm/card*/device/mem_info_vram_total /sys/class/drm/card*/device/mem_info_gtt_total
    ulimit -l
} > "$OUT/system.txt" 2>&1

run_gufo() { # name, then extra flags for gufo serve
    local name=$1
    shift
    sudo podman rm -f bench-gufo >/dev/null 2>&1
    sudo podman run -d --name bench-gufo --security-opt label=disable \
        --device /dev/kfd --device /dev/dri --ulimit memlock=-1 \
        -v "$MODELS:/models:ro" -e GUFO_MODELS_DIR=/models -p 127.0.0.1:$PORT:8080 "$IMG" \
        gufo serve --host 0.0.0.0 --port 8080 llm --model qwen4-35b-a3b-q4 --served-model-name qwen4-gufo \
        --context 32768 --sessions 1 "$@" >/dev/null
}

sudo podman run --rm --security-opt label=disable --device /dev/kfd --device /dev/dri --ulimit memlock=-1 \
    -v "$MODELS:/models:ro" -e GUFO_MODELS_DIR=/models "$IMG" gufo diagnose > "$OUT/diagnose.txt" 2>&1

dev=$(dirname "$(ls /sys/class/drm/card*/device/gpu_busy_percent | head -1)")
# Appends, so a second run with VARIANTS=dflash2 keeps the samples of the first
[ -s "$OUT/samples.csv" ] || echo "time,gpu_busy,vram_used,gtt_used,gpu_uw,temp_mc,mem_available_kb" > "$OUT/samples.csv"
( while :; do
    echo "$(date +%s),$(cat $dev/gpu_busy_percent),$(cat $dev/mem_info_vram_used),$(cat $dev/mem_info_gtt_used),$(cat $dev/hwmon/hwmon*/power1_average 2>/dev/null | head -1),$(cat $dev/hwmon/hwmon*/temp1_input 2>/dev/null | head -1),$(awk '/MemAvailable/{print $2}' /proc/meminfo)"
    sleep 2
  done ) >> "$OUT/samples.csv" &
SAMPLER=$!

# With its own models folder Gufo does not find the drafter by itself, the path is the one
# gufo model install printed at the end of download.log
DRAFTER=/models/qwen4-35b-a3b-q4/Qwen4-35B-A3B-DFlash2-Q4_K_M.gguf
for variant in ${VARIANTS:-dflash2 off}; do
    say "starte Gufo mit Vorhersage $variant"
    if [ "$variant" = dflash2 ]; then
        run_gufo "$variant" --speculative dflash2 --dflash-model "$DRAFTER"
    else
        run_gufo "$variant" --speculative "$variant"
    fi
    ready=
    for _ in $(seq 1 900); do
        curl -fsS -m 2 http://127.0.0.1:$PORT/ready >/dev/null 2>&1 && { ready=1; break; }
        [ "$(sudo podman inspect -f '{{.State.Running}}' bench-gufo 2>/dev/null)" = true ] || break
        sleep 1
    done
    if [ -z "$ready" ]; then
        say "FEHLER Gufo wurde mit $variant nicht bereit"
        sudo podman logs bench-gufo > "$OUT/server-$variant.log" 2>&1
        continue
    fi
    say "Gufo bereit"
    for tokens in 512 4096; do
        say "messe $variant mit $tokens Tokens"
        ./ollama-bench -openai http://127.0.0.1:$PORT/v1 -model qwen4-gufo -epochs 5 -warmup 1 -max-tokens 200 \
            -prompt-tokens "$tokens" -temperature 0 -seed 42 -timeout 900 -format csv \
            -output "$OUT/$variant-p$tokens.csv" 2> "$OUT/$variant-p$tokens.err" || say "FEHLER $variant p$tokens"
    done
    curl -fsS -m 5 http://127.0.0.1:$PORT/props > "$OUT/props-$variant.json" 2>/dev/null
    sudo podman logs bench-gufo > "$OUT/server-$variant.log" 2>&1
done
say "fertig"
