"""Choose outdoor game interaction points, never real-world door coordinates.
Use the same buffered walkable polygons as the route baker. No changes to
campus footprints, buildings, collision solids or reference tree counts.
"""
from pathlib import Path
import json
import math
import shapely as geom
from shapely import Point, LineString
from shapely.ops import nearest_points
from build_campus_walk_graph import ROOT, REGIONS, mesh_source, xz, polygons

OUT = ROOT / "data/campus_life"


def coords(p):
    return [round(p.x, 4), round(p.y, 4)]


def shifted(p, n, t, distance, lateral):
    return Point(p.x + n[0]*distance + t[0]*lateral, p.y + n[1]*distance + t[1]*lateral)


def bake(region):
    free, roads, fields, shells, signs, data, _ = mesh_source(region)
    spawn = Point(xz(data["spawn"]))
    ground = next(part for part in polygons(free) if part.covers(spawn))
    geom.prepare(ground)
    occupied = [Point(p) for p in signs.values()]
    markers = geom.MultiPoint(occupied)
    rows = {}
    edges = {key: shape.boundary for key, shape in shells.items()}
    options = json.loads((ROOT / "data/campus_walk" / (region+".json")).read_bytes())["approaches"]
    for key, points in options.items():
        boundary = edges[key]
        best = -math.inf
        for x,z,_ in points:
            stop = Point(x,z)
            if not ground.contains(stop) or markers.distance(stop)<3.65:
                continue
            floor = nearest_points(boundary, stop)[0]
            delta = floor.distance(stop)
            if delta < .7 or delta > 4.05:
                continue
            n = ((stop.x-floor.x)/delta,(stop.y-floor.y)/delta)
            t = (n[1],-n[0])
            # Entire upper canopy needs a flat wall behind it and free space
            # in front. The doorway is a shallow relief on the outdoor shell.
            ends = [shifted(floor,n,t,0,i) for i in (-1.55,-.76,.76,1.55)]
            aligned = all(boundary.distance(pt)<.025 for pt in ends)
            clear = all(ground.covers(shifted(floor,n,t,1.02,i)) for i in (-1.52,0,1.52))
            front = aligned and clear
            for side in (-1,1):
                npc = shifted(floor,n,t,1.2,side*1.18)
                if not ground.contains(npc) or markers.distance(npc)<3.7: continue
                if not ground.covers(LineString([stop,npc])):continue
                if any(p.distance(stop)<3.65 or p.distance(npc)<3.0 for p in occupied):continue
                far = npc
                for track in (3.4,2.5,1.6):
                    dst = shifted(npc,n,t,0,side*track)
                    if ground.covers(LineString([npc,dst]).buffer(.105)) and markers.distance(dst)>3.5:
                        far = dst
                        break
                score = (100 if front else 0) + 4*far.distance(npc) - min(stop.distance(roads),30)*.57
                score += n[1]*5 + n[0]*2 - abs(delta-1.65)*3 - stop.distance(spawn)*.017
                if key in signs: score-=min(100,Point(signs[key]).distance(stop))*.15
                if score>best:
                    best=score
                    rows[key]={"stop":coords(stop),"wall":coords(floor),"normal":[round(a,6) for a in n],
                               "host":coords(npc),"patrol":coords(far),"front":front}
        if key not in rows:
            raise ValueError(region+"/"+key+": no accessible service point")
        occupied.append(Point(rows[key]["stop"]))
    traced = json.loads((ROOT / "data/reconstruction/individual_rebuild" / (region+".json")).read_bytes())
    for entry in traced["buildings"]:
        if entry.get("asset_kind")=="dormitory":
            rows[entry["id"]]["residential"]=True
    for building in data["buildings"]:
        if any("住宅" in detail for detail in building.get("features",[])):
            rows[building["id"]]["residential"]=True
    print(region,len(rows),"facades",sum(r['front'] for r in rows.values()),"walks",sum(r["host"]!=r["patrol"] for r in rows.values()))
    return rows


if __name__=="__main__":
    OUT.mkdir(parents=True,exist_ok=True)
    result = {region:bake(region) for region in REGIONS}
    (OUT/"locations.json").write_text(json.dumps(result,indent=1)+"\n",encoding='utf8',newline="\n")
