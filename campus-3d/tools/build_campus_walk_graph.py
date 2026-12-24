"""Bake exact pedestrian corridors for the native 3D campuses (Shapely >=2.1).

Not an alternative map: every polygon is expressed in the same metres as the
collision model. Bake offline, and only search an active campus on demand.
"""
import argparse
import base64
from collections import defaultdict
import hashlib
import json
import math
from pathlib import Path
import struct
import zlib
import shapely as s
from shapely import affinity
from shapely.geometry import LineString, Point, Polygon, box
from shapely.ops import polygonize
from audit_campus_landscape import projector

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "data/blender_models"
REGIONS = ("east", "middle", "west", "north", "south", "hightech")
GRID = .001


def read(name):
    return json.loads((DATA / name).read_text("utf8"))


def xz(p):
    return p[0], -p[1]


def footprint(raw):
    return Polygon([xz(p) for p in raw])


def polygons(shape):
    if shape.geom_type == "Polygon":
        return [shape]
    return [poly for part in getattr(shape, "geoms", ()) for poly in polygons(part)]


def mesh_source(region):
    names = [f"{region}_campus.json", f"{region}_campus_landscape_authored.json", "campus_gameplay.json"]
    data, authored, gameplay = [read(name) for name in names]
    ground = projector(data)
    convert = lambda p: xz(ground(p))
    paths = authored["paths"]
    if region == "hightech":
        names.append("hightech_living_authored.json")
        paths = read(names[-1])["paths"] + paths
    scale = data["reference_projection"]["unit"] / authored.get("reference_unit", data["reference_projection"]["unit"])
    roads = [LineString([convert(p) for p in item["points"]]).buffer(item["width"] * scale / 2, quad_segs=4)
             for item in paths]
    roads.extend(LineString([xz(p) for p in item["points"]]).buffer(item["width"] / 2, quad_segs=4)
                 for item in data.get("street_paths", []))
    buildings = defaultdict(list)
    for part in data["parts"]:
        buildings[part.get("building_id", part["id"])].append(footprint(part["polygon"]))
    shells = {key: s.union_all(parts) for key, parts in buildings.items()}
    # Guard slightly beyond is_walkable's limits, including chord approximation.
    solids = [p.buffer(.70, quad_segs=4) for p in shells.values()]
    solids.extend(Point(xz(p)).buffer(.84, quad_segs=4) for p in data["trees"])
    water = s.union_all([footprint(w["polygon"]) for w in data.get("water", [])])
    bridges = s.union_all([footprint(p) for p in data.get("water_crossings", [])])
    roads.extend(polygons(bridges))
    solids.append(water.buffer(.70, quad_segs=4).difference(bridges.buffer(-.28)))
    marker_positions = {}
    for m in gameplay["regions"][region]["markers"]:
        x, y = convert(m["position"])
        marker_positions[m["id"]] = (x, y)
        if m.get("mode") == "tunnel" or m["kind"] == "avenue":
            continue
        # A 14 cm pole projects farther than the 12 cm sign. Leave 3 cm
        # beyond the 25 cm player capsule, including at the west bus stop.
        solids.append(box(x+.9-.876, y-.35, x+.9+.876, y+.35))
        if m["kind"] == "bus":
            solids.append(box(x-1.86, y-2.61, x+1.86, y-1.59))
            for dx in (-2.2, 2.2):
                solids.append(box(x+dx-.345, y-2.145, x+dx+.345, y-1.455))
    if "tunnel_portal" in data:
        names.append("tunnel_portals.json")
        g = read(names[-1])["geometry"]
        tunnel = data["tunnel_portal"]
        anchor = xz(tunnel["anchor"])
        fx, fy = xz(tunnel["outward"])
        unit = math.hypot(fx, fy)
        fx, fy = fx/unit, fy/unit
        def wall(left, back, right, front):
            return affinity.affine_transform(box(left, back, right, front), [fy, fx, -fx, fy, *anchor])
        edge = g["half_width"] + g["wall_width"] + .28
        solids.append(wall(-edge, -g["end_depth"]-.43, edge, -g["end_depth"]+.43))
        for x in [-g["wall_center_x"], g["wall_center_x"]]:
            d = g["wall_width"]/2 + .28
            solids.append(wall(x-d, g["wall_back_z"]-.28, x+d, g["wall_front_z"]+.28))
    names.append("field_fixture_collisions.json")
    fixtures = list(data.get("sports_obstacles", [])) + read(names[-1])["regions"][region]["obstacles"]
    if "layout_resource" in data:
        path = ROOT / data["layout_resource"].removeprefix("res://")
        fixtures = fixtures + json.loads(path.read_text("utf8")).get("sports_obstacles", [])
        names.append(path.relative_to(DATA).as_posix())
    for ob in fixtures:
        w, h = ob["size"][0]/2, ob["size"][2]/2
        rect = affinity.rotate(box(-w,-h,w,h), -ob["yaw"], origin=(0,0), use_radians=True)
        solids.append(affinity.translate(rect, *ob["center"]).buffer(.3, quad_segs=4))
    # Sports grounds are walkable, but should not be an attractive shortcut.
    fields = [footprint(f["polygon"]) for f in data.get("sports_fields", [])]
    if "track" in data:
        tr = data["track"]
        c, a, h = tr["center"], tr["axis"], tr["half_straight"]
        line = LineString([xz([c[0]+k*h*a[0], c[1]+k*h*a[1]]) for k in [-1,1]])
        fields.append(line.buffer(tr["radius"],quad_segs=24))
    free = s.set_precision(footprint(data["ground_polygon"]).buffer(-.70).difference(s.union_all(solids)), GRID)
    roads = s.set_precision(s.union_all(roads), GRID)
    fields = s.set_precision(s.union_all(fields), GRID)
    return free, roads, fields, shells, marker_positions, data, names


def packed(code, values):
    return base64.b64encode(zlib.compress(struct.pack(f"<{len(values)}{code}", *values),9)).decode("ascii")


def build(region):
    free, roads, fields, buildings, markers, data, names = mesh_source(region)
    lines = [free.boundary]
    for kind in (roads, fields):
        if not kind.is_empty:
            lines.append(s.intersection(kind.boundary, free, grid_size=GRID))
    faces = polygonize(s.union_all(lines, grid_size=GRID))
    vs, vi, ts, neighbors, half_edges, weights, polys = [], {}, [], [], {}, [], []
    for face in faces:
        sample = face.representative_point()
        if not free.covers(sample):
            continue
        weight = 10 if roads.covers(sample) else (52 if fields.covers(sample) else 18)
        for triangle in s.constrained_delaunay_triangles(face).geoms:
            pts = list(s.orient_polygons(triangle).exterior.coords)[:3]
            ids = []
            for p in pts:
                if p not in vi:
                    vi[p] = len(vs)
                    vs.append(p)
                ids.append(vi[p])
            i = len(ts)
            polys.append(triangle)
            ts.append(ids)
            weights.append(weight)
            neighbors.append([-1,-1,-1])
            for j in range(3):
                edge = tuple(sorted((ids[j],ids[(j+1)%3])))
                if edge not in half_edges:
                    half_edges[edge] = (i,j)
                else:
                    n,k = half_edges.pop(edge)
                    neighbors[i][j] = n
                    neighbors[n][k] = i
    # Component identity refuses routes across walls or between sealed courts.
    components = [-1] * len(ts)
    for i in range(len(ts)):
        if components[i] >= 0:
            continue
        components[i] = i
        pending = [i]
        while pending:
            for k in neighbors[pending.pop()]:
                if k >= 0 and components[k] < 0:
                    components[k] = i
                    pending.append(k)
    lookup = s.STRtree(polys)
    def locate(p):
        hits = lookup.query(p, predicate="intersects")
        return int(hits[0]) if len(hits) else -1
    spawn_id = locate(Point(xz(data["spawn"])))
    if spawn_id < 0:
        raise ValueError(f"{region}: player spawn excluded by walkable mesh")
    main = components[spawn_id]
    for name, point in markers.items():
        t = locate(Point(point))
        if t < 0 or components[t] != main:
            raise ValueError(f"{region}: marker {name} cannot be reached from spawn")
    # Fill holes *only* to select destinations from the outside. The walkable
    # mesh still preserves courtyards, entrances and gaps between separate wings.
    stops = {}
    for name, shape in buildings.items():
        outer = s.union_all([Polygon(poly.exterior) for poly in polygons(shape)])
        targets = []
        for offset in (1.65, 2.75, 4.0):
            for piece in polygons(outer.buffer(offset, quad_segs=4)):
                ring = piece.exterior
                n = max(4, math.ceil(ring.length/6))
                for k in range(n):
                    p = ring.interpolate((k+.5)/n, normalized=True)
                    p = Point(round(p.x,3), round(p.y,3))
                    i = locate(p)
                    if i >= 0:
                        targets.append([p.x,p.y,i])
            if any(components[t[2]] == main for t in targets):
                break
        if not any(components[t[2]] == main for t in targets):
            raise ValueError(f"{region}/{name}: no external approach in the spawn component")
        stops[name] = targets
    flat = lambda seq: [x for row in seq for x in row]
    digest = hashlib.sha256()
    for name in names:
        # CRLF checkouts must produce the same input fingerprint as LF.
        digest.update((DATA/name).read_bytes().replace(b"\r\n",b"\n"))
    result = dict(schema=1, region=region, source_sha256=digest.hexdigest(),
                  vertex_count=len(vs), triangle_count=len(ts), vertices=packed("f",flat(vs)),
                  triangles=packed("i",flat(ts)), neighbors=packed("i",flat(neighbors)),
                  components=packed("i",components), weights=packed("B",weights), approaches=stops)
    result["metrics"] = {"components":len(set(components)), "buildings":len(stops), "markers":len(markers)}
    return json.dumps(result, ensure_ascii=False, separators=(",",":")) + "\n", result["metrics"]


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("regions", nargs="*", default=list(REGIONS))
    parser.add_argument("--check", action="store_true", help="verify committed data without writing")
    args = parser.parse_args()
    for region in args.regions:
        if region not in REGIONS:
            parser.error(f"unknown region: {region}")
        text, metrics = build(region)
        path = ROOT / "data/campus_walk" / f"{region}.json"
        if args.check:
            if not path.exists() or path.read_text("utf8") != text:
                raise SystemExit(f"stale pedestrian mesh: {path}")
        else:
            path.parent.mkdir(exist_ok=True)
            path.write_bytes(text.encode("utf8"))
        print(region, metrics, f"{len(text)//1024} KiB", flush=True)
