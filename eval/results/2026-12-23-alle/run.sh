#!/bin/bash
# All candidates for the language model measured again on one day and under the same conditions:
# qwen3.6:35b-a3b, qwen3.8:27b and qwen4:35b-a3b in Ollama, then Qwen4 Q4 in Gufo with DFlash2 and
# without speculation. 5 runs after 1 warmup, 512 and 4096 prompt tokens, 200 tokens answer,
# temperature 0, seed 42, 32K context, as on 2026-12-15 and earlier on 2026-12-23.
# Phase 1 measures against the running Ollama, as on 2026-12-15, and stops when somebody else loads
# a model. Phase 2 stops Ollama, a quadlet with --rm, through systemctl and starts it again whatever
# happens. Expects Gufo's model in ~/bench/models/gufo.
set -u
cd ~/bench || exit 1
OUT=results/2026-12-23-alle
MODELS=$HOME/bench/models/gufo
IMG=ghcr.io/gufo-org/toolboxes/gufo-runtime:latest
DRAFTER=/models/qwen4-35b-a3b-q4/Qwen4-35B-A3B-DFlash2-Q4_K_M.gguf
PORT=8082
export OLLAMA_HOST=http://$(sudo podman port ollama 11434/tcp | head -1)
mkdir -p "$OUT"
say() { echo "$(date '+%F %T') $*" | tee -a "$OUT/run.log"; }
loaded() { curl -fsS -m 10 "$OLLAMA_HOST/api/ps" | jq -r '.models[].name'; }
bench() { # file name, then flags for ollama-bench
    local name=$1
    shift
    ./ollama-bench "$@" -epochs 5 -warmup 1 -max-tokens 200 -temperature 0 -seed 42 -timeout 900 \
        -format csv -output "$OUT/$name.csv" 2> "$OUT/$name.err" || say "FEHLER $name"
}

STOPPED=
finish() {
    kill "${SAMPLER:-}" 2>/dev/null
    sudo podman rm -f -t 5 bench-gufo >/dev/null 2>&1
    if [ -n "$STOPPED" ]; then
        sudo systemctl start ollama.service || say "FEHLER ollama.service startet nicht"
        for _ in $(seq 1 30); do
            curl -fsS -m 2 "$OLLAMA_HOST/api/version" >/dev/null 2>&1 && { say "Ollama wieder gestartet"; return; }
            sleep 2
        done
        say "FEHLER Ollama antwortet nach 60 Sekunden nicht"
    fi
}
trap finish EXIT
trap 'say "abgebrochen"; exit 1' INT TERM

for _ in $(seq 1 10); do
    busy=$(loaded)
    [ -z "$busy" ] && break
    say "Ollama ist beschäftigt ($busy), warte"
    sleep 60
done
[ -z "$busy" ] || { say "abgebrochen, Ollama 10 Minuten nicht frei"; exit 1; }

{
    uname -r
    rpm-ostree status --booted | sed -n 3,5p
    sudo podman exec ollama ollama --version
    sudo podman inspect ollama --format '{{.ImageDigest}}{{range .Config.Env}}{{println .}}{{end}}' | grep -E "sha256|^OLLAMA_"
    echo "image $IMG $(sudo podman image inspect "$IMG" --format '{{.Digest}}')"
    cat /sys/class/drm/card*/device/mem_info_vram_total /sys/class/drm/card*/device/mem_info_gtt_total
} > "$OUT/system.txt" 2>&1

dev=$(dirname "$(ls /sys/class/drm/card*/device/gpu_busy_percent | head -1)")
( echo "time,gpu_busy,vram_used,gtt_used,gpu_uw,temp_mc,mem_available_kb"
  while :; do
    echo "$(date +%s),$(cat $dev/gpu_busy_percent),$(cat $dev/mem_info_vram_used),$(cat $dev/mem_info_gtt_used),$(cat $dev/hwmon/hwmon*/power1_average 2>/dev/null | head -1),$(cat $dev/hwmon/hwmon*/temp1_input 2>/dev/null | head -1),$(awk '/MemAvailable/{print $2}' /proc/meminfo)"
    sleep 2
  done ) > "$OUT/samples.csv" &
SAMPLER=$!

# Phase 1, Ollama
for model in qwen3.6:35b-a3b qwen3.8:27b qwen4:35b-a3b; do
    for tokens in 512 4096; do
        other=$(loaded | grep -vxF "$model")
        [ -n "$other" ] && { say "abgebrochen, jemand nutzt $other"; exit 1; }
        name=ollama-${model//[:.]/-}-p$tokens
        say "messe $name"
        bench "$name" -model "$model" -prompt-tokens "$tokens" -num-ctx 32768
        curl -fsS "$OLLAMA_HOST/api/ps" > "$OUT/$name.ps.json"
    done
    sudo podman exec ollama ollama stop "$model"
    sleep 30
done

# Phase 2, Gufo with Ollama stopped
other=$(loaded)
[ -n "$other" ] && { say "abgebrochen vor Gufo, jemand nutzt $other"; exit 1; }
sudo systemctl stop ollama.service && STOPPED=1
say "Ollama gestoppt"
for variant in dflash2 off; do
    flags=(--speculative "$variant")
    [ "$variant" = dflash2 ] && flags+=(--dflash-model "$DRAFTER")
    sudo podman rm -f bench-gufo >/dev/null 2>&1
    sudo podman run -d --name bench-gufo --security-opt label=disable \
        --device /dev/kfd --device /dev/dri --ulimit memlock=-1 \
        -v "$MODELS:/models:ro" -e GUFO_MODELS_DIR=/models -p 127.0.0.1:$PORT:8080 "$IMG" \
        gufo serve --host 0.0.0.0 --port 8080 llm --model qwen4-35b-a3b-q4 --served-model-name qwen4-gufo \
        --context 32768 --sessions 1 "${flags[@]}" >/dev/null
    ready=
    for _ in $(seq 1 300); do
        curl -fsS -m 2 http://127.0.0.1:$PORT/ready >/dev/null 2>&1 && { ready=1; break; }
        [ "$(sudo podman inspect -f '{{.State.Running}}' bench-gufo 2>/dev/null)" = true ] || break
        sleep 1
    done
    if [ -z "$ready" ]; then
        say "FEHLER Gufo wurde mit $variant nicht bereit"
        sudo podman logs bench-gufo > "$OUT/server-gufo-$variant.log" 2>&1
        continue
    fi
    for tokens in 512 4096; do
        name=gufo-$variant-p$tokens
        say "messe $name"
        bench "$name" -openai http://127.0.0.1:$PORT/v1 -model qwen4-gufo -prompt-tokens "$tokens"
    done
    sudo podman logs bench-gufo > "$OUT/server-gufo-$variant.log" 2>&1
done
say "fertig"
