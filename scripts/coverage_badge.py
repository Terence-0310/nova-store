"""Line coverage from a JaCoCo XML or LCOV report -> shields.io endpoint JSON (+ GitHub job summary).

Usage:
  python -I scripts/coverage_badge.py --jacoco backend/target/site/jacoco/jacoco.xml --label "coverage backend" --out coverage-backend.json
  python -I scripts/coverage_badge.py --lcov mobile/coverage/lcov.info --label "coverage mobile" --out coverage-mobile.json

The badge is rendered by https://img.shields.io/endpoint?url=<raw URL of the JSON file>.
"""
import argparse
import json
import os
import pathlib
import xml.etree.ElementTree as ET


def jacoco_lines(path: pathlib.Path) -> tuple[int, int]:
    root = ET.parse(path).getroot()
    # Report-level counters are direct children of <report>.
    counter = next(c for c in root.findall("counter") if c.get("type") == "LINE")
    covered, missed = int(counter.get("covered")), int(counter.get("missed"))
    return covered, covered + missed


def lcov_lines(path: pathlib.Path) -> tuple[int, int]:
    hit = found = 0
    for line in path.read_text(encoding="utf-8").splitlines():
        if line.startswith("LH:"):
            hit += int(line[3:])
        elif line.startswith("LF:"):
            found += int(line[3:])
    return hit, found


def color(pct: float) -> str:
    for limit, name in ((90, "brightgreen"), (80, "green"), (70, "yellowgreen"), (60, "yellow"), (50, "orange")):
        if pct >= limit:
            return name
    return "red"


def main() -> None:
    parser = argparse.ArgumentParser()
    source = parser.add_mutually_exclusive_group(required=True)
    source.add_argument("--jacoco", type=pathlib.Path)
    source.add_argument("--lcov", type=pathlib.Path)
    parser.add_argument("--label", required=True)
    parser.add_argument("--out", type=pathlib.Path, required=True)
    args = parser.parse_args()

    covered, total = jacoco_lines(args.jacoco) if args.jacoco else lcov_lines(args.lcov)
    if total == 0:
        raise SystemExit("Coverage report contains no lines")
    pct = 100.0 * covered / total
    args.out.write_text(json.dumps({"schemaVersion": 1, "label": args.label, "message": f"{pct:.1f}%",
                                    "color": color(pct)}), encoding="utf-8")
    print(f"{args.label}: {pct:.1f}% ({covered}/{total} lines)")

    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary:
        with open(summary, "a", encoding="utf-8") as f:
            f.write(f"### {args.label}: {pct:.1f}%\n\n{covered} / {total} dòng được test chạy qua.\n\n")


if __name__ == "__main__":
    main()
