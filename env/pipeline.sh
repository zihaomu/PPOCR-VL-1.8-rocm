#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/setup.sh"
exec bwrap --ro-bind / / --dev /dev --proc /proc --bind "$WORKSPACE" "$WORKSPACE" \
  --bind "$WORKSPACE/tmp" /tmp --bind "$WORKSPACE/tmp/shm" /dev/shm --setenv HOME "$BENCH_HOME" \
  --chdir "$WORKSPACE" "${BENCH_PIPELINE_PYTHON:-$WORKSPACE/env/pipeline/bin/python}" -u "$@"
