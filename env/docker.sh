#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/setup.sh"
source "$WORKSPACE/env/versions.sh"

require_workspace_docker() {
  local docker_root
  docker_root=$(docker info --format '{{.DockerRootDir}}')
  if [[ "$docker_root" != "$WORKSPACE/"* ]]; then
    printf 'Docker data-root must be below %s (server reports %s).\n' "$WORKSPACE" "$docker_root" >&2
    return 1
  fi
  if [[ $(docker info --format '{{json .DriverStatus}}') == *io.containerd.snapshotter* ]]; then
    printf 'Use the dedicated Docker daemon with the classic image store.\n' >&2
    return 1
  fi
}

docker_workspace=(
  --rm --user "$(id -u):$(id -g)"
  --volume "$WORKSPACE:$WORKSPACE" --volume "$WORKSPACE/tmp:/tmp"
  --env "HOME=$BENCH_HOME"
)
# Forward the workspace cache paths to the isolated runtime.
for key in TMPDIR TMP TEMP XDG_CACHE_HOME XDG_CONFIG_HOME XDG_DATA_HOME XDG_STATE_HOME \
  XDG_RUNTIME_DIR HF_HOME PADDLE_PDX_CACHE_HOME PIP_CACHE_DIR UV_CACHE_DIR npm_config_cache \
  TORCH_HOME TORCHINDUCTOR_CACHE_DIR TRITON_CACHE_DIR VLLM_CACHE_ROOT VLLM_CONFIG_ROOT \
  VLLM_RPC_BASE_PATH MIOPEN_USER_DB_PATH MIOPEN_CUSTOM_CACHE_DIR MAGICK_TEMPORARY_PATH \
  MPLCONFIGDIR TEXMFHOME TEXMFVAR TEXMFCONFIG VARTEXFONTS PYTHONDONTWRITEBYTECODE; do
  docker_workspace+=(--env "$key")
done
