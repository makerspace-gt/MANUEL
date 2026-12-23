#!/bin/bash
# Test of Gufo with the settings planned for operation, before the real Zammad switches to it:
# Qwen4 Q4 with DFlash2, 64K context, 2 sessions, thinking off by default, model name qwen4.
# 1. one request like the agent "Problem as reported" with role and instruction from zammad/prompts
# 2. two of them at the same time
# 3. one request with reasoning_effort high, as opencode would send for thinking
# 4. one prompt of 40000 tokens, to use the 64K context
# Ollama, a quadlet with --rm, is stopped through systemctl and started again whatever happens.
# Expects the model in ~/bench/models/gufo and the prompts in ~/bench/prompts.
set -u
cd ~/bench || exit 1
OUT=results/2026-12-23-gufo-betrieb
MODELS=$HOME/bench/models/gufo
IMG=ghcr.io/gufo-org/toolboxes/gufo-runtime:latest
DRAFTER=/models/qwen4-35b-a3b-q4/Qwen4-35B-A3B-DFlash2-Q4_K_M.gguf
PORT=8082
URL=http://127.0.0.1:$PORT/v1
export OLLAMA_HOST=http://$(sudo podman port ollama 11434/tcp | head -1)
mkdir -p "$OUT"
say() { echo "$(date '+%F %T') $*" | tee -a "$OUT/run.log"; }

STOPPED=
finish() {
    kill "${SAMPLER:-}" 2>/dev/null
    sudo podman logs bench-gufo > "$OUT/server.log" 2>&1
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
    busy=$(curl -fsS -m 10 "$OLLAMA_HOST/api/ps" | jq -r '.models[].name')
    [ -z "$busy" ] && break
    say "Ollama ist beschäftigt ($busy), warte"
    sleep 60
done
[ -z "$busy" ] || { say "abgebrochen, Ollama 10 Minuten nicht frei"; exit 1; }

dev=$(dirname "$(ls /sys/class/drm/card*/device/gpu_busy_percent | head -1)")
( echo "time,gpu_busy,vram_used,gtt_used,gpu_uw,temp_mc,mem_available_kb"
  while :; do
    echo "$(date +%s),$(cat $dev/gpu_busy_percent),$(cat $dev/mem_info_vram_used),$(cat $dev/mem_info_gtt_used),$(cat $dev/hwmon/hwmon*/power1_average 2>/dev/null | head -1),$(cat $dev/hwmon/hwmon*/temp1_input 2>/dev/null | head -1),$(awk '/MemAvailable/{print $2}' /proc/meminfo)"
    sleep 2
  done ) > "$OUT/samples.csv" &
SAMPLER=$!

sudo systemctl stop ollama.service && STOPPED=1
say "Ollama gestoppt"
sudo podman rm -f bench-gufo >/dev/null 2>&1
sudo podman run -d --name bench-gufo --security-opt label=disable \
    --device /dev/kfd --device /dev/dri --ulimit memlock=-1 \
    -v "$MODELS:/models:ro" -e GUFO_MODELS_DIR=/models -p 127.0.0.1:$PORT:8080 "$IMG" \
    gufo serve --host 0.0.0.0 --port 8080 llm --model qwen4-35b-a3b-q4 --served-model-name qwen4 --think off \
    --context 65536 --sessions 2 --speculative dflash2 --dflash-model "$DRAFTER" >/dev/null
ready=
for _ in $(seq 1 300); do
    curl -fsS -m 2 http://127.0.0.1:$PORT/ready >/dev/null 2>&1 && { ready=1; break; }
    [ "$(sudo podman inspect -f '{{.State.Running}}' bench-gufo 2>/dev/null)" = true ] || break
    sleep 1
done
[ -n "$ready" ] || { say "FEHLER Gufo wurde nicht bereit"; exit 1; }
say "Gufo bereit, MemAvailable $(awk '/MemAvailable/{print int($2/1024)}' /proc/meminfo) MiB"

ticket='Betreff: Kaffeemaschine

Hallo, meine Kaffeemaschine pumpt seit letzter Woche kein Wasser mehr. Sie brummt nur laut und im Display steht E3. Entkalkt habe ich sie im Sommer. Kann ich am Samstag vorbeikommen? Viele Grüße'
body() { # reasoning effort or empty
    jq -n --rawfile role prompts/problem_reported.role.md --rawfile instruction prompts/problem_reported.instruction.md \
        --arg ticket "$ticket" --arg effort "$1" '{
        model: "qwen4", temperature: 0.1, stream: false,
        messages: [{role: "system", content: ($role + "\n\n" + $instruction)},
                   {role: "user", content: ("Answer as JSON with the field problem_reported.\n\n" + $ticket)}]}
        + (if $effort == "" then {} else {reasoning_effort: $effort} end)'
}
ask() { # file name, reasoning effort or empty
    local start=$(date +%s.%N)
    body "$2" | curl -fsS -m 600 "$URL/chat/completions" -H "Content-Type: application/json" -d @- > "$OUT/$1.json"
    say "$1 $(awk -v a="$start" -v b="$(date +%s.%N)" 'BEGIN { printf "%.1f", b - a }') s, Antwort $(jq -c '.choices[0].message.content' "$OUT/$1.json"), Nachdenken $(jq -r '.choices[0].message.reasoning_content // "" | length' "$OUT/$1.json") Zeichen, Tokens $(jq -c '.usage' "$OUT/$1.json")"
}

say "Test 1, eine Anfrage wie Zammad"
ask single ""
say "Test 2, zwei Anfragen gleichzeitig"
ask parallel-a "" & ask parallel-b "" & wait
say "Test 3, mit reasoning_effort high"
ask thinking high
say "Test 4, Prompt mit 40000 Tokens"
./ollama-bench -openai "$URL" -model qwen4 -epochs 1 -warmup 0 -max-tokens 50 -prompt-tokens 40000 \
    -temperature 0 -seed 42 -timeout 900 -format csv -output "$OUT/long-p40000.csv" 2> "$OUT/long-p40000.err" \
    || say "FEHLER langer Prompt"
say "Test 4 fertig, MemAvailable $(awk '/MemAvailable/{print int($2/1024)}' /proc/meminfo) MiB"
say "fertig"
