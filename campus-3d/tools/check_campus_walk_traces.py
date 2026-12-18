"""Check continuous Godot routes against polygons; point sampling misses thin barriers.

First run the scene tools/test_campus_walk_routes.tscn with -- --trace.
"""
import argparse
import json
from pathlib import Path
import tempfile
import shapely as s
from shapely.geometry import LineString, Point, Polygon
from build_campus_walk_graph import REGIONS, mesh_source, polygons


def check(path):
    traces = json.loads(path.read_text("utf8"))
    problems = []
    count = 0
    total = 0
    for region in REGIONS:
        free, _, _, buildings, markers, model, _ = mesh_source(region)
        allowed = free.buffer(.003, quad_segs=3)  # 3 mm float/JSON tolerance
        segments = lines = 0
        expected = ({f"building:{name}" for name in buildings}
                    | {f"marker:{name}" for name in markers}
                    | {f"bridge:{i}" for i in range(len(model.get('water_crossings', [])))})
        seen = set()
        for rid, name, pts in traces:
            if rid != region:
                continue
            seen.add(name)
            shape = LineString(pts) if len(pts)>1 else Point(pts[0])
            lines += 1
            segments += len(pts)-1
            if not allowed.covers(shape):
                problems.append(f"{rid}/{name}: {shape.difference(allowed).length:.3f} m outside walkable polygons")
            if name.startswith("building:"):
                footprint = buildings[name.split(":",1)[1]]
                exterior = s.union_all([Polygon(p.exterior) for p in polygons(footprint)])
                distance = exterior.distance(Point(pts[-1]))
                if distance < .70 or distance > 4.02:
                    problems.append(f"{rid}/{name}: endpoint outside exterior approach band ({distance:.2f} m)")
        if expected != seen or lines != len(expected):
            problems.append(f"{region}: missing/duplicate/unexpected route traces: {seen ^ expected}")
        count += lines
        total += segments
        print(f"{region}: {lines} complete routes / {segments} continuous segments")
    for p in problems:
        print("FAIL",p)
    print(f"{count} routes / {total} segments / {len(problems)} failures")
    return bool(problems)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("file", nargs="?", type=Path, default=Path(tempfile.gettempdir())/"ustc_campus_walk_routes_check.json")
    raise SystemExit(check(parser.parse_args().file))
