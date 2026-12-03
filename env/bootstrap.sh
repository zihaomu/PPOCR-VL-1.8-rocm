#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/docker.sh"
require_workspace_docker
mkdir -p src/mdp-reference models cache/downloads
fetch() {
  if [[ ! -s "$2" ]]; then
    curl -fL --retry 4 --output "$2.partial" "$1"
    mv "$2.partial" "$2"
  fi
}
checkout() {
  local url=$1 revision=$2 target=$3
  if [[ ! -e "$target/.git" ]]; then
    git init -q "$target"
    git -C "$target" remote add origin "$url"
  fi
  if ! git -C "$target" cat-file -e "$revision^{commit}" 2>/dev/null; then
    git -C "$target" fetch --depth=1 origin "$revision"
  fi
  git -C "$target" checkout --detach "$revision"
}
checkout https://github.com/scyyh11/PaddleX.git "$PADDLEX_COMMIT" src/PaddleX
crop_patch="$WORKSPACE/patches/paddlex-use-crop-margin.patch"
if ! git -C src/PaddleX apply --reverse --check "$crop_patch" 2>/dev/null; then
  git -C src/PaddleX apply "$crop_patch"
fi
checkout https://github.com/scyyh11/PaddleOCR.git "$PADDLEOCR_COMMIT" src/PaddleOCR
checkout https://github.com/opendatalab/OmniDocBench.git "$OMNI_EVAL_COMMIT" src/OmniDocBench
if [[ ! -d src/mdp-reference/MDPBench ]]; then
  fetch "https://codeload.github.com/Yuliang-Liu/MultimodalOCR/tar.gz/$MDP_EVAL_COMMIT" "cache/downloads/mdp-reference.tar.gz"
  tar -xzf cache/downloads/mdp-reference.tar.gz -C src/mdp-reference --strip-components=1 --wildcards '*/MDPBench'
fi

base=https://paddle-model-ecology.bj.bcebos.com/paddlex/official_inference_model/paddle3.0.0
for model in PP-DocLayoutV4_infer PaddleOCR-VL-1.8_infer; do
  if [[ ! -d "models/$model" ]]; then
    archive="cache/downloads/$model.tar"
    fetch "$base/$model.tar" "$archive"
    staging=$(mktemp -d)
    tar -xf "$archive" -C "$staging" --no-same-owner
    mv "$staging/$model" "models/$model"
    rmdir "$staging"
  fi
done
rg -F '  models/' manifests/inputs.sha256 | sha256sum --check
fetch https://paddle-model-ecology.bj.bcebos.com/paddlex/imgs/demo_image/paddleocr_vl_demo.png manifests/warmup.png

if [[ ! -x env/pipeline/bin/python ]]; then python3.12 -m venv env/pipeline; fi
export SETUPTOOLS_SCM_PRETEND_VERSION_FOR_PADDLEX=3.8.0
export SETUPTOOLS_SCM_PRETEND_VERSION_FOR_PADDLEOCR=3.8.0
env/pipeline.sh -m pip install -r manifests/pipeline-requirements.txt
env/pipeline.sh -m pip install --no-deps -e src/PaddleX -e src/PaddleOCR
env/pipeline.sh -c 'import paddle,paddleocr,paddlex; print(paddle.__version__,paddlex.__file__,paddleocr.__file__,sep="\n")'
docker pull "$VLLM_IMAGE"
docker build --network host -t "$SCORE_IMAGE" -f env/scorer.Dockerfile .
