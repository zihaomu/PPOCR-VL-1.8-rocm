#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/setup.sh"
dataset=$1
phase=${2:-full}
workers=${3:-12}
out="artifacts/$dataset/$phase"
mode=()
if [[ "$phase" == full ]]; then mode=(--processes); fi
env/pipeline.sh scripts/infer.py "manifests/$dataset-$phase.json" "$out" --workers "$workers" "${mode[@]}"
if ! env/pipeline.sh scripts/coverage.py "$dataset" "$phase"; then
  # Retry only pages whose first attempt failed, keeping their original records.
  env/pipeline.sh scripts/infer.py "manifests/$dataset-$phase.json" "$out" --workers 2
  env/pipeline.sh scripts/coverage.py "$dataset" "$phase"
fi
