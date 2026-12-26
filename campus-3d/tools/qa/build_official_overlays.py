"""Overlay runtime building footprints and tree trunks on official map sheets.

The official sheets use the 760-pixel overview coordinate space recorded in
each campus manifest. This tool does not edit game data. It creates visual QA
boards and a small alignment report so source-map drift is easy to inspect.
"""
from __future__ import annotations

import json
from pathlib import Path
from statistics import mean

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
CAMPUSES = ("east", "middle", "west", "north", "south", "hightech")
TREE_COLORS = {
    "broadleaf": "#4de3ff",
    "columnar": "#a5ff73",
    "conifer": "#ffe66d",
    "golden": "#ff9138",
    "flowering": "#ff86dd",
    "palm": "#f4c6a0",
    "fixed": "#ffffff",
}


def read(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def screen(project: dict, point: tuple[float, float]) -> tuple[float, float]:
    right = project["right"]
    up = project["up"]
    ox, oy = project["origin"]
    unit = float(project["unit"])
    x, y = point
    return (
        ox + (right[0] * x + right[1] * y) / unit,
        oy + (-up[0] * x - up[1] * y) / unit,
    )


def pixels(point: tuple[float, float], scale: float) -> tuple[float, float]:
    return point[0] * scale, point[1] * scale


def tree_kind(data: dict) -> dict[int, str]:
    result: dict[int, str] = {}
    for record in data.get("reference_trees", []) + data.get("avenue_trees", []):
        result[int(record["tree_index"])] = str(record.get("kind", "fixed"))
    for record in data.get("illustrated_trees", []):
        result[int(record["tree_index"])] = str(record.get("kind", "fixed"))
    return result


def polygon_area(poly: list[list[float]]) -> float:
    return abs(sum(poly[i][0] * poly[(i + 1) % len(poly)][1] - poly[(i + 1) % len(poly)][0] * poly[i][1] for i in range(len(poly))) / 2.0)


def run(campus: str) -> dict:
    data = read(ROOT / f"data/blender_models/{campus}_campus.json")
    image = Image.open(ROOT / f"assets/reconstruction/references/full_{campus}/official_zoom2.png").convert("RGB")
    draw = ImageDraw.Draw(image)
    project = data["reference_projection"]
    image_scale = image.height / 760.0
    tree_kinds = tree_kind(data)

    for part in data.get("parts", []):
        points = [pixels(screen(project, (float(p[0]), float(p[1]))), image_scale) for p in part.get("polygon", [])]
        if len(points) >= 3:
            draw.line(points + [points[0]], fill="#ff315d", width=2)

    for index, tree in enumerate(data.get("trees", [])):
        x, y = pixels(screen(project, (float(tree[0]), float(tree[1]))), image_scale)
        radius = max(3, min(14, round(float(tree[2]) * 0.45 * image_scale)))
        color = TREE_COLORS.get(tree_kinds.get(index, "fixed"), TREE_COLORS["fixed"])
        draw.ellipse((x - radius, y - radius, x + radius, y + radius), fill=color, outline="#18231c", width=1)

    # Draw source-traced building parts in gold where a direct individual
    # rebuild footprint is available. This makes model-to-source drift visible
    # separately from buildings whose source record is still legacy/infill.
    source = read(ROOT / f"data/reconstruction/individual_rebuild/{campus}.json")
    source_parts = 0
    for building in source.get("buildings", []):
        for part in building.get("parts", []):
            footprint = part.get("footprint", [])
            if len(footprint) < 3:
                continue
            source_parts += 1
            points = [(float(x) * image_scale, float(y) * image_scale) for x, y in footprint]
            draw.line(points + [points[0]], fill="#ffd54a", width=2)

    thumb = image.copy()
    thumb.thumbnail((1800, 1200), Image.Resampling.LANCZOS)
    out = ROOT / f"tools/qa/official_overlay_{campus}.png"
    thumb.save(out)

    return {
        "campus": campus,
        "runtime_building_parts": len(data.get("parts", [])),
        "source_traced_parts": source_parts,
        "runtime_trees": len(data.get("trees", [])),
        "overlay": str(out.relative_to(ROOT)),
    }


if __name__ == "__main__":
    report = [run(campus) for campus in CAMPUSES]
    output = ROOT / "tools/qa/official_overlay_report.json"
    output.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    for item in report:
        print(item["campus"], "parts=", item["runtime_building_parts"], "source_parts=", item["source_traced_parts"], "trees=", item["runtime_trees"])
