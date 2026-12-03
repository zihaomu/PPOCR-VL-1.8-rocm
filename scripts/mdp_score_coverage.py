import argparse
from collections import Counter
import importlib.util
import json
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
REFERENCE = ROOT / "src/mdp-reference/MDPBench/tools/calculate_scores.py"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("phase", choices=["smoke", "full", "author-smoke", "author-config"])
    args = parser.parse_args()
    config = importlib.util.spec_from_file_location("mdp_reference_scores", REFERENCE)
    reference = importlib.util.module_from_spec(config)
    config.loader.exec_module(reference)
    out = ROOT / "artifacts/mdp" / args.phase
    folder = out / "result/markdown_result"
    manifest_phase = "smoke" if args.phase.endswith("smoke") else "full"
    manifest = ROOT / "manifests" / f"mdp-{manifest_phase}.json"
    expected = {Path(row["markdown"]).stem for row in json.loads(manifest.read_text())}
    covered = {}
    for group in ("All", "digit", "photo"):
        pieces = []
        for load in (reference.load_text_scores_and_counts,
                     reference.load_formula_scores_and_counts,
                     reference.load_table_scores_and_counts):
            scores, counts = load(result_folder=folder, ocr_prefix=folder.name, split_tag=group)
            if len(scores):
                pieces.append(scores.join(counts))
        pages = pd.concat(pieces, axis=1, join="outer")
        final_pages = reference.compute_present_tasks_overall(pages, empty_policy="nan")
        covered[group] = set(final_pages["overall_i_scheme2"].dropna().index)
    real_pages = {group: keys & expected for group, keys in covered.items()}
    missing_real_pages = expected - real_pages["All"]
    unmatched_text_keys = {}
    for sample in reference.iter_json_array(folder / "markdown_result_text_block_result.json"):
        page_id = sample["img_id"]
        if page_id in missing_real_pages:
            unmatched_text_keys.setdefault(page_id, set()).add(sample.get("image_name"))
    result = {
        "expected": len(expected),
        "aggregate_scored": len(real_pages["All"]),
        "scored_digital": len(real_pages["digit"]),
        "scored_photo": len(real_pages["photo"]),
        "scored_by_language": dict(sorted(Counter(reference.lang_from_img_id(page) for page in real_pages["All"]).items())),
        "unscored_pages": sorted(missing_real_pages),
        "unscored_pages_with_text_rows": {page: sorted(keys) for page, keys in unmatched_text_keys.items()},
        "reference_aggregate_key_counts": {group: len(keys) for group, keys in covered.items()},
        "reference_non_page_keys": {group: sorted(keys - expected) for group, keys in covered.items()},
    }
    (out / "score-coverage.json").write_text(json.dumps(result, indent=2, ensure_ascii=False) + "\n")
    print(json.dumps(result, ensure_ascii=False))


if __name__ == "__main__":
    main()
