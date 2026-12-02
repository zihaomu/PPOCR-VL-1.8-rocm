#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/docker.sh"
require_workspace_docker
gpu_node=$(realpath -e "/dev/dri/by-path/pci-$BENCH_PCI-render")
: "${BENCH_GPU_UUID:?Set BENCH_GPU_UUID to the ROCr GPU UUID for BENCH_PCI (see README)}"
model="$WORKSPACE/models/PaddleOCR-VL-1.8_infer"
exec docker run "${docker_workspace[@]}" --workdir "$WORKSPACE" --network host --shm-size 8g \
  --name ppocr-vl18-bench --device /dev/kfd --device "$gpu_node" \
  --group-add "$(stat -c %g /dev/kfd)" --group-add "$(stat -c %g "$gpu_node")" \
  --env "ROCR_VISIBLE_DEVICES=$BENCH_GPU_UUID" --env BENCH_PCI \
  --entrypoint /bin/bash "$VLLM_IMAGE" -ec '
    python -c "import os, torch; assert torch.cuda.device_count() == 1; p = torch.cuda.get_device_properties(0); domain, bus, slot = os.environ[\"BENCH_PCI\"].split(\":\"); assert (p.pci_domain_id, p.pci_bus_id, p.pci_device_id) == (int(domain,16),int(bus,16),int(slot.split(\".\")[0],16)); print(p)"
    exec vllm serve "$@"
  ' -- "$model" --served-model-name PaddleOCR-VL-1.8-0.9B --host 127.0.0.1 --port 18118 \
  --trust-remote-code --dtype bfloat16 --max-model-len 16384 --gpu-memory-utilization 0.50 \
  --chat-template "$model/chat_template.jinja" --no-enable-prefix-caching \
  --mm-processor-cache-gb 0 --disable-uvicorn-access-log
