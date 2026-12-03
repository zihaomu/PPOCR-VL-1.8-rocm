#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/setup.sh"
dataset=$1
phase=${2:-full}
idle="$WORKSPACE/logs/$dataset-speed-preflight.log"
out="artifacts/$dataset"
request=()
case "$phase" in
  full) ;;
  author-config)
    out="$out/author-config"
    idle="$WORKSPACE/logs/$dataset-author-config-speed-preflight.log"
    request=(--request-options manifests/author-config.json)
    ;;
  *) exit 2 ;;
esac
{
  stable=0
  start=$SECONDS
  while (( stable < 3 && SECONDS - start < 180 )); do
    date -Is
    read -r busy < /sys/bus/pci/devices/"$BENCH_PCI"/gpu_busy_percent
    printf 'GPU %s busy percentage %s\n' "$BENCH_PCI" "$busy"
    if (( busy <= 5 )) && curl -fsS http://127.0.0.1:18118/metrics |
      awk '/^vllm:num_requests_(running|waiting)\{/ {print; if ($NF!=0) active=1; n++} END {exit (active || n<2)}'; then
      stable=$((stable + 1))
    else
      stable=0
    fi
    sleep 2
  done
  (( stable == 3 ))
  rocm-smi --showbus --showuse --showpids --showmeminfo vram
  fuser -v "/dev/dri/by-path/pci-$BENCH_PCI-render" || true
} > "$idle" 2>&1
for concurrency in 1 4; do
  env/pipeline.sh scripts/infer.py "manifests/$dataset-speed.json" \
    "$out/speed-c$concurrency" --workers "$concurrency" --speed --rounds 3 "${request[@]}"
done
