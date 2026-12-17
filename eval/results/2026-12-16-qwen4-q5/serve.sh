#!/bin/bash
# Serves Qwen4 Q5_K_M in the tailnet for eval/enrich, removed when somebody loads a model in Ollama or after 60 min
IP=$(tailscale ip -4); IMG=$(sudo podman inspect ollama --format '{{.Image}}')
sudo podman rm -f bench-q5 >/dev/null 2>&1
sudo podman run -d --name bench-q5 --device /dev/dri --security-opt label=disable -v "$HOME/bench/models/qwen4-q5:/models:ro" \
    -p "$IP:8081:8080" -e GGML_BACKEND_PATH=/usr/lib/ollama/vulkan/libggml-vulkan.so \
    -e LD_LIBRARY_PATH=/usr/lib/ollama:/usr/lib/ollama/vulkan --entrypoint /usr/lib/ollama/llama-server "$IMG" \
    --model /models/Qwen4-35B-A3B-UD-Q5_K_M-00001-of-00002.gguf --host 0.0.0.0 --port 8080 --no-webui --offline -c 65536 -np 2 \
    --spec-type draft-mtp --spec-draft-n-max 2 --spec-draft-backend-sampling --load-mode mmap \
    --cache-type-k q8_0 --cache-type-v q8_0 --flash-attn on -b 512 -ub 512 --cache-ram 0 >/dev/null
for _ in $(seq 1 720); do
    sleep 5
    sudo podman container exists bench-q5 || exit
    if [ -n "$(curl -fsS -m 10 "http://$IP:11434/api/ps" | jq -r '.models[].name')" ]; then echo "Ollama wird gebraucht, Server beendet"; break; fi
done
sudo podman rm -f -t 2 bench-q5 >/dev/null 2>&1
