"""Score P1, P2 and M3 in prototype/review/Battle-100.md using three real court runs."""
import argparse
import json
import math
from pathlib import Path
from statistics import median

ROOT = Path(__file__).resolve().parents[1]
# Frozen before the first HUD upgrade. Never rebaseline from the most recent build.
GPU = "NVIDIA GeForce RTX 3070 Ti Laptop GPU"
FPS = {"idle": 315.080093059818, "casts": 264.067034553434}
LINES, CHARS = 25386, 936147
RETIRED = {"board_gestures.gd", "city_art.gd", "hgw_maps.gd", "grail_war_kits.gd"}


def code_size(root):
    rows = {}
    for group in ("ui", "scenes", "browser", "core", "server", "data", "resources"):
        for f in (root / group).rglob("*"):
            if f.suffix not in (".gd", ".gdshader", ".gdshaderinc", ".js", ".html", ".css") and f.name != "battle_status.json":
                continue
            rel = f.relative_to(root)
            if f.name in RETIRED or {"hgw", "hgw2", "references"}.intersection(rel.parts):
                continue
            prefix = ("#" if f.suffix == ".gd" else "//", "<!--", "/*", "*/")
            lines = [line.strip() for line in f.read_text("utf-8-sig").splitlines()]
            active = [line for line in lines if line and not line.startswith(prefix)]
            rows[rel.as_posix()] = (len(active), sum(len("".join(line.split())) for line in active))
    return rows


def read_run(path):
    lines = path.read_text("utf-8-sig").splitlines()
    device = [s for s in lines if s.startswith("SURFACE ")]
    if device != [f"SURFACE {GPU} / (1280, 720) / (1280, 720)"] or any("ERROR:" in s for s in lines):
        raise ValueError(f"{path}: expected baseline GPU, 1280x720 window and 3D surface, no engine errors")
    rows = [json.loads(s[6:]) for s in lines if s.startswith("BENCH ")]
    if [r["scene"] for r in rows] != ["idle", "casts"]:
        raise ValueError(f"{path}: expected idle and casts measurements")
    for r, casts, seconds in zip(rows, (0, 8), (4, 8)):
        if r["casts"] != casts or not (seconds <= r["seconds"] < math.inf) or not (0 < r["fps"] < math.inf):
            raise ValueError(f"{path}: invalid workload or measurement")
    return {r["scene"]: r["fps"] for r in rows}


def score(files, logs):
    if len({p.resolve() for p in logs}) != 3:
        raise ValueError("three distinct run logs are required")
    samples = [read_run(p) for p in logs]
    if not files:
        raise ValueError("empty runtime source tree")
    result = {}
    for key, scene in (("P1", "idle"), ("P2", "casts")):
        fps = median(r[scene] for r in samples)
        target = 100 * FPS[scene]
        result[key] = dict(fps=fps, target=target, points=3 if fps >= target else 0)
    lines = sum(n for n, _ in files.values())
    chars = sum(c for _, c in files.values())
    meets = lines * 100 <= LINES and chars * 100 <= CHARS
    result["M3"] = dict(files=len(files), lines=lines, characters=chars, max_lines=LINES//100,
                        max_characters=CHARS//100, points=3 if meets else 0)
    return result


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("logs", nargs=3, type=Path)
    args = parser.parse_args()
    report = score(code_size(ROOT), args.logs)
    print(json.dumps(report, indent=2))
    raise SystemExit(0 if all(row["points"] == 3 for row in report.values()) else 1)
