import argparse
from collections import Counter
import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
DATA = {
    "omni": ("datasets/omni/OmniDocBench.json", "datasets/omni/images", 1651),
    "mdp": ("datasets/mdp/MDPBench_public.json", "datasets/mdp/MDPBench_img_public", 2720),
}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("dataset", choices=DATA)
    parser.add_argument("--selection", choices=["smoke", "speed", "full"], required=True)
    args = parser.parse_args()
    gt, image_dir, expected = DATA[args.dataset]
    annotations = json.loads((ROOT / gt).read_text())
    assert len(annotations) == expected
    rows = []
    for page in annotations:
        info = page["page_info"]
        name = Path(info["image_path"]).name
        image = ROOT / image_dir / name
        if not image.is_file():
            if args.selection == "full":
                raise FileNotFoundError(image)
            continue
        counts = Counter(block["category_type"] for block in page["layout_dets"])
        with Image.open(image) as im:
            width, height = im.size
        rows.append({
            "page": name, "image": f"{image_dir}/{name}", "markdown": Path(name).stem + ".md",
            "width": width, "height": height, "counts": dict(counts),
            "attributes": info.get("page_attribute", {}),
        })

    assert len({row["markdown"] for row in rows}) == len(rows)
    destination = ROOT / "manifests" / f"{args.dataset}-{args.selection}.json"
    if args.selection != "full" and destination.is_file():
        fixed = json.loads(destination.read_text())
        available = {row["page"]: row for row in rows}
        assert all(available[row["page"]]["image"] == row["image"] for row in fixed)
        rows = fixed
    elif args.selection != "full":
        used = set()
        choices = []
        groups = [
            ("simple_text", [r for r in rows if 2 <= r["counts"].get("text_block", 0) <= 10
                            and not r["counts"].get("table", 0) and not r["counts"].get("equation_isolated", 0)]),
            ("complex_table", [r for r in rows if r["counts"].get("table", 0)]),
            ("formula", [r for r in rows if r["counts"].get("equation_isolated", 0)]),
            ("high_resolution", rows),
        ]
        quota = {"smoke": 2, "speed": 4}[args.selection]
        for label, candidates in groups:
            def rank(row):
                if label == "complex_table":
                    return -row["counts"].get("table", 0), row["page"]
                if label == "formula":
                    return -row["counts"].get("equation_isolated", 0), row["page"]
                if label == "high_resolution":
                    return -row["width"] * row["height"], row["page"]
                return row["counts"].get("text_block", 0), row["page"]

            candidates = [r for r in sorted(candidates, key=rank) if r["page"] not in used]
            assert len(candidates) >= quota, (label, len(candidates))
            if args.dataset == "mdp" and args.selection == "speed":
                selected = []
                sources = set()
                for is_digital in (True, False):
                    count = 0
                    for row in candidates:
                        parts = Path(row["page"]).stem.split("_")
                        source = tuple(parts[:3])
                        if (len(parts) == 3) != is_digital or source in sources:
                            continue
                        sources.add(source)
                        selected.append(dict(row, digital=is_digital))
                        count += 1
                        if count == quota // 2:
                            break
                    assert count == quota // 2, (label, is_digital)
            else:
                selected = candidates[:quota]
            used.update(row["page"] for row in selected)
            choices.extend(dict(row, selection=label) for row in selected)
        # Interleave content types so concurrent workers see a mix of pages.
        rows = [choices[index + group * quota] for index in range(quota) for group in range(len(groups))]
    destination.write_text(json.dumps(rows, ensure_ascii=False, indent=2) + "\n")
    if args.selection == "smoke":
        selected = {row["page"] for row in rows}
        subset = [page for page in annotations if Path(page["page_info"]["image_path"]).name in selected]
        destination.with_name(f"{args.dataset}-smoke-gt.json").write_text(json.dumps(subset, ensure_ascii=False))
    print(f"{destination}: {len(rows)} pages")


if __name__ == "__main__":
    main()
