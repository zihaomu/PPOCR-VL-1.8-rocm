import argparse
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def main():
    p = argparse.ArgumentParser()
    p.add_argument("dataset", choices=["omni", "mdp"])
    p.add_argument("phase", choices=["smoke", "full", "author-smoke", "author-config"])
    args = p.parse_args()
    out = ROOT / "artifacts" / args.dataset / args.phase
    manifest_phase = "smoke" if args.phase.endswith("smoke") else "full"
    manifest = ROOT / "manifests" / f"{args.dataset}-{manifest_phase}.json"
    pages = json.loads(manifest.read_text())
    expected = {p["markdown"]: p["page"] for p in pages}
    files = list((out / "markdown").glob("*.md"))
    existing = {path.name for path in files}
    empty_pages = [expected[path.name] for path in files
                   if path.name in expected and not path.read_text().strip()]
    attempt_log = out / "pages.jsonl"
    last = {}
    error_attempts = 0
    if attempt_log.exists():
        for line in attempt_log.read_text().splitlines():
            page = json.loads(line)
            last[page["page"]] = page
            error_attempts += "error" in page
    failures = [last.get(name, {"page": name, "error": "Missing prediction"})
                for md, name in expected.items() if md not in existing]
    extra = sorted(existing - expected.keys())
    result = {
        "expected": len(pages), "markdown_present": len(existing & expected.keys()),
        "failed_pages": len(failures), "failures": failures, "error_attempts": error_attempts,
        "empty_markdown_pages": sorted(empty_pages), "unexpected_markdown": extra,
    }
    report_name = "coverage-incomplete.json" if failures or extra else "coverage.json"
    (out / report_name).write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n")
    print(json.dumps({k: v for k, v in result.items() if k != "failures"}, ensure_ascii=False))
    if failures or extra:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
