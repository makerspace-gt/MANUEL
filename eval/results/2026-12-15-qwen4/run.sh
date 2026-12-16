#!/bin/bash
# Short speed comparison of qwen4:35b-a3b and qwen3.6:35b-a3b against the running Ollama, which stays up.
# Waits for the download and until no model is loaded, stops when somebody else loads one.
set -u
cd ~/bench || exit 1
HOST=$(sudo podman port ollama 11434/tcp | head -1)
export OLLAMA_HOST=http://$HOST
OUT=results/2026-12-15-qwen4
NEW=qwen4:35b-a3b OLD=qwen3.6:35b-a3b
DEADLINE=$(date -d "tomorrow 07:00" +%s)
mkdir -p "$OUT"; rm -f "$OUT/done"
say() { echo "$(date '+%F %T') $*" | tee -a "$OUT/run.log"; }
end() { say "$*"; echo "$*" > "$OUT/done"; kill "${SAMPLER:-}" 2>/dev/null; exit; }
loaded() { curl -fsS -m 10 "$OLLAMA_HOST/api/ps" | jq -r '.models[].name'; }

say "warte auf den Download"
until curl -fsS -m 10 "$OLLAMA_HOST/api/tags" | jq -e --arg m "$NEW" '.models[] | select(.name == $m)' >/dev/null; do
    [ "$(date +%s)" -gt "$DEADLINE" ] && end "abgebrochen, Download bis 07:00 nicht fertig"
    if ! pgrep -f "ollama pull $NEW" >/dev/null; then
        say "Download läuft nicht mehr, setze ihn fort"
        sudo podman exec ollama ollama pull "$NEW" > qwen4-pull.log 2>&1 < /dev/null
    fi
    sleep 60
done
say "Modell da, warte bis kein Modell geladen ist"
until ps=$(loaded) && [ -z "$ps" ]; do
    [ "$(date +%s)" -gt "$DEADLINE" ] && end "abgebrochen, Ollama bis 07:00 nicht frei"
    sleep 60
done

dev=/sys/class/drm/card0/device
( echo "time,gpu_busy,vram_used,gtt_used,gpu_uw,temp_mc,mem_available_kb"
  while :; do
    echo "$(date +%s),$(cat $dev/gpu_busy_percent),$(cat $dev/mem_info_vram_used),$(cat $dev/mem_info_gtt_used),$(cat $dev/hwmon/hwmon*/power1_average 2>/dev/null | head -1),$(cat $dev/hwmon/hwmon*/temp1_input 2>/dev/null | head -1),$(awk '/MemAvailable/{print $2}' /proc/meminfo)"
    sleep 2
  done ) > "$OUT/samples.csv" &
SAMPLER=$!

for model in "$OLD" "$NEW"; do
    for tokens in 512 4096; do
        other=$(loaded | grep -vxF "$model")
        [ -n "$other" ] && end "abgebrochen, jemand nutzt $other"
        name=${model//[:.]/-}-p$tokens
        say "messe $model mit $tokens Tokens"
        ./ollama-bench -model "$model" -epochs 5 -warmup 1 -max-tokens 200 -prompt-tokens "$tokens" \
            -temperature 0 -seed 42 -timeout 900 -num-ctx 32768 -format csv -output "$OUT/$name.csv" 2> "$OUT/$name.err" \
            || say "FEHLER $name"
        curl -fsS "$OLLAMA_HOST/api/ps" > "$OUT/$name.ps.json"
    done
    sudo podman exec ollama ollama stop "$model"
    sleep 30
done
sudo podman exec ollama ollama --version > "$OUT/system.txt" 2>&1
sudo podman inspect ollama --format '{{.ImageDigest}}{{range .Config.Env}}{{println .}}{{end}}' | grep -E "sha256|^OLLAMA_" >> "$OUT/system.txt"
uname -r >> "$OUT/system.txt"; cat $dev/mem_info_vram_total $dev/mem_info_gtt_total >> "$OUT/system.txt"
end "fertig"
