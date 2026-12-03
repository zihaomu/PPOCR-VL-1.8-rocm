import argparse
import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("dataset", choices=["omni", "mdp"])
    parser.add_argument("--phase", choices=["smoke", "author-smoke"], default="smoke")
    args = parser.parse_args()
    out = ROOT / "artifacts" / args.dataset / args.phase
    folder = out / "result"
    if args.dataset == "omni":
        cdm_dir = folder / "markdown_quick_match_display_formula/CDM"
        scores = folder / "markdown_quick_match_display_formula_per_sample_CDM.json"
    else:
        cdm_dir = folder / "markdown_result/CDM"
        scores = folder / "markdown_result/markdown_result_display_formula_All_per_sample_CDM.json"
    values = json.loads(scores.read_text())
    positive = sum(isinstance(v, (int, float)) and v > 0 for v in values.values())
    assert positive > 0
    checks = {"formula_entries": len(values), "positive_cdm": positive}
    for side in ("gt", "pred"):
        images = sorted((cdm_dir / side / "vis").glob("*_base.png"))
        jsonl = list((cdm_dir / side / "bbox").glob("*.jsonl"))
        assert images and jsonl
        sample = images[len(images) // 2]
        with Image.open(sample) as picture:
            picture.load()
            assert any(lo < hi for lo, hi in picture.convert("RGB").getextrema())
            checks[side] = {
                "render_files": len(images), "bbox_files": len(jsonl),
                "verified_png": str(sample.relative_to(ROOT)), "png_dimensions": picture.size,
            }
    log = (ROOT / "logs" / f"{args.dataset}-{args.phase}-score.log").read_text()
    assert all(error not in log for error in ("magick: not found", "xelatex: not found", "pdflatex: not found"))
    (out / "cdm-verification.json").write_text(json.dumps(checks, indent=2) + "\n")
    print(json.dumps(checks))


if __name__ == "__main__":
    main()
