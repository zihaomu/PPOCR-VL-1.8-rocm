#!/usr/bin/env bash
WORKSPACE=$(realpath "$(dirname "${BASH_SOURCE[0]}")/..")
export WORKSPACE
export TMPDIR="$WORKSPACE/tmp" TMP="$WORKSPACE/tmp" TEMP="$WORKSPACE/tmp"
BENCH_HOME="$WORKSPACE/cache/home"
export XDG_CACHE_HOME="$WORKSPACE/cache/xdg" XDG_CONFIG_HOME="$WORKSPACE/cache/config"
export XDG_DATA_HOME="$WORKSPACE/cache/data" XDG_STATE_HOME="$WORKSPACE/cache/state"
export XDG_RUNTIME_DIR="$WORKSPACE/cache/runtime"
export HF_HOME="$WORKSPACE/cache/hf" PADDLE_PDX_CACHE_HOME="$WORKSPACE/cache/paddlex"
export PIP_CACHE_DIR="$WORKSPACE/cache/pip" UV_CACHE_DIR="$WORKSPACE/cache/uv"
export UV_PYTHON_INSTALL_DIR="$WORKSPACE/env/python" npm_config_cache="$WORKSPACE/cache/npm"
export TORCH_HOME="$WORKSPACE/cache/torch" TORCHINDUCTOR_CACHE_DIR="$WORKSPACE/cache/inductor"
export TRITON_CACHE_DIR="$WORKSPACE/cache/triton" VLLM_CACHE_ROOT="$WORKSPACE/cache/vllm"
export VLLM_CONFIG_ROOT="$WORKSPACE/cache/vllm-config"
export VLLM_RPC_BASE_PATH="$WORKSPACE/tmp"
export MIOPEN_USER_DB_PATH="$WORKSPACE/cache/miopen-db" MIOPEN_CUSTOM_CACHE_DIR="$WORKSPACE/cache/miopen"
export MAGICK_TEMPORARY_PATH="$WORKSPACE/tmp" MPLCONFIGDIR="$WORKSPACE/cache/matplotlib"
export TEXMFHOME="$WORKSPACE/cache/texmf" TEXMFVAR="$WORKSPACE/cache/texmf-var"
export TEXMFCONFIG="$WORKSPACE/cache/texmf-config" VARTEXFONTS="$WORKSPACE/cache/tex-fonts"
export PYTHONDONTWRITEBYTECODE=1 PADDLE_PDX_DISABLE_MODEL_SOURCE_CHECK=True
export OMP_NUM_THREADS=4 OPENBLAS_NUM_THREADS=1 MKL_NUM_THREADS=4
export PYTHONPATH="$WORKSPACE/src/PaddleX:$WORKSPACE/src/PaddleOCR"
mkdir -p "$BENCH_HOME" "$XDG_RUNTIME_DIR" "$WORKSPACE/tmp/shm" "$PADDLE_PDX_CACHE_HOME"
chmod 700 "$XDG_RUNTIME_DIR"
cd "$WORKSPACE"
export BENCH_PCI=${BENCH_PCI:-0000:03:00.0}
mkdir -p "$WORKSPACE/logs"
