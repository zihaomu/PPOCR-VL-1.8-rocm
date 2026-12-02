#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/setup.sh"
dataset=${1:-all}
case "$dataset" in omni|mdp|all) ;; *) exit 2 ;; esac
for key in omni mdp; do
  [[ "$dataset" == all || "$dataset" == "$key" ]] || continue
  case "$key" in
    omni)
      slug=opendatalab/OmniDocBench
      revision=aa1ee96d106dbe53d0ae59474d75c6e6d9b53fec
      annotations=OmniDocBench.json
      images=images
      count=1651
      ;;
    mdp)
      slug=Delores-Lin/MDPBench
      revision=252df132fe1b418dbd5830515ef4b5a06fa7164f
      annotations=MDPBench_public.json
      images=MDPBench_img_public
      count=2720
      ;;
  esac
  target="datasets/$key"
  base="https://huggingface.co/datasets/$slug/resolve/$revision"
  mkdir -p "$target/$images"
  if [[ ! -s "$target/$annotations" ]]; then
    curl -fsSL --retry 4 -o "$target/$annotations.partial" "$base/$annotations"
    mv "$target/$annotations.partial" "$target/$annotations"
  fi
  rg -F "  $target/$annotations" manifests/inputs.sha256 | sha256sum --check
  python3 - "$target" "$annotations" "$images" "$count" <<'PY' |
import json
from pathlib import Path
import sys
from urllib.parse import quote

target, annotations, images, count = sys.argv[1:]
data = json.loads((Path(target) / annotations).read_text())
paths = [f"{images}/{Path(row['page_info']['image_path']).name}" for row in data]
assert len(paths) == len(set(paths)) == int(count)
sys.stdout.write("".join(f"{target}/{path}\0{quote(path)}\0" for path in paths))
PY
  xargs -0 -P 24 -n 2 bash -c '
    set -e
    if [[ ! -s "$1" ]]; then
      curl -fsSL --connect-timeout 20 --max-time 180 --retry 4 -o "$1.partial" "$0/$2"
      mv "$1.partial" "$1"
    fi
  ' "$base"
done
