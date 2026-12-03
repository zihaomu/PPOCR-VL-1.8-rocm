#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/setup.sh"
dataset=$1
phase=${2:-full}
workers=${3:-12}
out="artifacts/$dataset/$phase"
mode=()
request=()
case "$phase" in
  smoke) manifest_phase=smoke ;;
  full) manifest_phase=full; mode=(--processes) ;;
  author-smoke) manifest_phase=smoke; request=(--request-options manifests/author-config.json) ;;
  author-config) manifest_phase=full; mode=(--processes); request=(--request-options manifests/author-config.json) ;;
  *) exit 2 ;;
esac
manifest="manifests/$dataset-$manifest_phase.json"
env/pipeline.sh scripts/infer.py "$manifest" "$out" --workers "$workers" "${mode[@]}" "${request[@]}"
if ! env/pipeline.sh scripts/coverage.py "$dataset" "$phase"; then
  # Retry only pages whose first attempt failed, keeping their original records.
  env/pipeline.sh scripts/infer.py "$manifest" "$out" --workers 2 "${request[@]}"
  env/pipeline.sh scripts/coverage.py "$dataset" "$phase"
fi
