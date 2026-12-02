#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/docker.sh"
if [[ -n ${BENCH_SCORE_RUNNER:-} ]]; then exec "$BENCH_SCORE_RUNNER" "$@"; fi
require_workspace_docker
exec docker run "${docker_workspace[@]}" --network none --workdir "$BENCH_CWD" \
  --env OMP_NUM_THREADS=1 --env OPENBLAS_NUM_THREADS=1 --env MKL_NUM_THREADS=1 \
  --env MAGICK_THREAD_LIMIT=1 --entrypoint /bin/bash "$SCORE_IMAGE" -ec '
    if [[ ! -d "$TEXMFVAR/web2c" ]]; then
      mkdir -p "$TEXMFVAR"
      cp -a --no-preserve=ownership /var/lib/texmf/. "$TEXMFVAR"
    fi
    exec "$@"
  ' -- "$@"
