#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/setup.sh"
dataset=$1
phase=$2
out="$WORKSPACE/artifacts/$dataset/$phase"
export BENCH_CWD="$out"
mkdir -p "$out"
case "$dataset" in
  omni)
    scorer="$WORKSPACE/src/OmniDocBench"
    gt="$WORKSPACE/datasets/omni/OmniDocBench.json"
    python="${BENCH_OMNI_PYTHON:-/opt/omni/bin/python}"
    ;;
  mdp)
    scorer="$WORKSPACE/src/mdp-reference/MDPBench"
    gt="$WORKSPACE/datasets/mdp/MDPBench_public.json"
    python="${BENCH_MDP_PYTHON:-/opt/mdp/bin/python}"
    ;;
  *) exit 2 ;;
esac
if [[ "$phase" == smoke || "$phase" == author-smoke ]]; then
  gt="$WORKSPACE/manifests/$dataset-smoke-gt.json"
fi
env/pipeline.sh - "$scorer/configs/end2end.yaml" "$out" "$gt" <<'PY'
from pathlib import Path
import sys
import yaml

template, out, gt = map(Path, sys.argv[1:])
config = yaml.safe_load(template.read_text())
data = config["end2end_eval"]["dataset"]
data["ground_truth"]["data_path"] = str(gt)
data["prediction"]["data_path"] = str(out / "markdown")
(out / "eval.yaml").write_text(yaml.safe_dump(config, sort_keys=False))
PY

env/run-score.sh "$python" -u "$scorer/pdf_validation.py" --config "$out/eval.yaml"
if [[ "$dataset" == mdp ]]; then
  env/run-score.sh "$python" -u "$scorer/tools/calculate_scores.py" \
    --result_folder "$out/result/markdown_result" | tee "$out/aggregate.txt"
  env/run-score.sh "$python" -u "$WORKSPACE/scripts/mdp_score_coverage.py" "$phase"
fi
