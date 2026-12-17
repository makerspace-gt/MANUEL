#!/bin/bash
# Speed of Qwen4-35B-A3B UD-Q5_K_M by Unsloth, for comparison with qwen4:35b-a3b (Q4_K_M) of 2026-12-15.
# Ollama cannot pull split files, so its own llama-server runs in a second container with the same flags.
# Waits until Ollama has no model loaded and removes its container at once when somebody loads one.
set -u
cd ~/bench || exit 1
OUT=results/2026-12-16-qwen4-q5
DIR=$HOME/bench/models/qwen4-q5
REV=3260a77d6f04ad2a5b227b1915b6a1d148140fad
URL=https://huggingface.co/unsloth/Qwen4-35B-A3B-GGUF/resolve/$REV/UD-Q5_K_M
F1=Qwen4-35B-A3B-UD-Q5_K_M-00001-of-00002.gguf
F2=Qwen4-35B-A3B-UD-Q5_K_M-00002-of-00002.gguf
DEADLINE=$(date -d "tomorrow 07:00" +%s)
OLLAMA=http://$(sudo podman port ollama 11434/tcp | head -1)
mkdir -p "$OUT" "$DIR"; rm -f "$OUT/done" "$OUT/foreign"
say() { echo "$(date '+%F %T') $*" | tee -a "$OUT/run.log"; }
end() { say "$*"; kill "${SAMPLER:-}" "${WATCH:-}" 2>/dev/null; sudo podman rm -f -t 5 bench-q5 >/dev/null 2>&1; echo "$*" > "$OUT/done"; exit; }
loaded() { curl -fsS -m 10 "$OLLAMA/api/ps" | jq -r '.models[].name'; }

say "lade die Dateien"
# The line gives each connection only about 0.5 MB/s, so eight parts of 256 MB load at once and survive a restart
PART=268435456
part() { # url file size offset
    local out="$DIR/parts/$2.$4" last=$(( $4 + PART - 1 )) want
    [ $last -ge $3 ] && last=$(( $3 - 1 )); want=$(( last - $4 + 1 ))
    until [ "$(stat -c %s "$out" 2>/dev/null)" = $want ]; do
        [ "$(date +%s)" -gt "$DEADLINE" ] && return 1
        curl -fsSL --speed-limit 10000 --speed-time 60 -r $4-$last -o "$out.tmp" "$1/$2" && mv "$out.tmp" "$out" || sleep 10
    done
}
export -f part; export DIR PART DEADLINE
fetch() { # file size
    [ "$(stat -c %s "$DIR/$1" 2>/dev/null)" = $2 ] && return
    seq 0 $PART $(( $2 - 1 )) | xargs -P 8 -I{} bash -c 'part "$0" "$1" "$2" "$3"' "$URL" "$1" "$2" {} || return 1
    seq 0 $PART $(( $2 - 1 )) | sed "s|^|$DIR/parts/$1.|" | xargs cat > "$DIR/$1.join" && mv "$DIR/$1.join" "$DIR/$1" && rm -f "$DIR/parts/$1."*
}
mkdir -p "$DIR/parts"
fetch "$F1" 27017822816 && fetch "$F2" 15360344256 || end "abgebrochen, Download nicht fertig"
say "prüfe die Prüfsummen"
( cd "$DIR" && sha256sum -c - <<SUM
c771c1adb2327a9948a272853e727b2e416a2e8f05b1f2dd4dfc73a9cb05db5d  $F1
936673997e4764f046df6db5b59875c26b2b7cd0dfeb4e369458b02bb9c2f25e  $F2
SUM
) >> "$OUT/run.log" 2>&1 || end "abgebrochen, Prüfsumme falsch"
say "Dateien da, warte bis Ollama frei ist"
# An empty list alone may be the gap while Ollama switches models, so nobody may have asked for 10 minutes
until ps=$(loaded) && [ -z "$ps" ] && ! sudo podman logs --since 10m ollama 2>&1 | grep -qE "\[GIN\].*POST"; do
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
( while sleep 3; do
    if [ -n "$(loaded)" ]; then touch "$OUT/foreign"; sudo podman rm -f -t 2 bench-q5 >/dev/null 2>&1; exit; fi
  done ) &
WATCH=$!

IMG=$(sudo podman inspect ollama --format '{{.Image}}')
for n in 4 2; do
    [ -e "$OUT/foreign" ] && end "abgebrochen, jemand nutzt Ollama"
    sudo podman rm -f bench-q5 >/dev/null 2>&1
    sudo podman run -d --name bench-q5 --device /dev/dri --security-opt label=disable -v "$DIR:/models:ro" \
        -p 127.0.0.1:8081:8080 -e GGML_BACKEND_PATH=/usr/lib/ollama/vulkan/libggml-vulkan.so \
        -e LD_LIBRARY_PATH=/usr/lib/ollama:/usr/lib/ollama/vulkan --entrypoint /usr/lib/ollama/llama-server "$IMG" \
        --model "/models/$F1" --host 0.0.0.0 --port 8080 --no-webui --offline -c 65536 -np 2 \
        --spec-type draft-mtp --spec-draft-n-max $n --spec-draft-backend-sampling --load-mode mmap \
        --cache-type-k q8_0 --cache-type-v q8_0 --flash-attn on -b 512 -ub 512 --cache-ram 0 >/dev/null
    for _ in $(seq 1 300); do curl -fsS -m 2 http://127.0.0.1:8081/health >/dev/null 2>&1 && break; sleep 1; done
    for tokens in 512 4096; do
        [ -e "$OUT/foreign" ] && end "abgebrochen, jemand nutzt Ollama"
        say "messe Q5_K_M mit $n Vorhersagen und $tokens Tokens"
        ./ollama-bench -openai http://127.0.0.1:8081/v1 -model qwen4-q5 -epochs 5 -warmup 1 -max-tokens 200 -prompt-tokens "$tokens" \
            -temperature 0 -seed 42 -timeout 900 -format csv -output "$OUT/n$n-p$tokens.csv" 2> "$OUT/n$n-p$tokens.err" || say "FEHLER n$n p$tokens"
    done
    sudo podman logs bench-q5 2>&1 | grep -E "draft acceptance|memory_breakdown|model buffer|KV buffer|offloaded|error|eval time" > "$OUT/server-n$n.txt"
done
end "fertig"
