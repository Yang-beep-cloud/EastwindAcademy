"""Exact geometric diagnostics for authored campus roads, fields and water.

Run with the workspace Python (Shapely); never edits an authored footprint.
"""
import argparse
import json
import math
from pathlib import Path
from shapely.geometry import LineString, Polygon, Point
from shapely.ops import unary_union

ROOT=Path(__file__).resolve().parents[1]
def read(path):return json.loads((ROOT/path).read_text(encoding="utf-8"))
def projector(data):
    p=data["reference_projection"]
    r,u,origin,unit=p["right"],p["up"],p["origin"],p["unit"]
    a,b,c,d=r[0],r[1],-u[0],-u[1]
    det=a*d-b*c
    def ground(raw):
        x,y=(raw[0]-origin[0])*unit,(raw[1]-origin[1])*unit
        return ((d*x-b*y)/det,(-c*x+a*y)/det)
    return ground
def individual_fields(data, authored, ground):
    fields={}
    if authored.get("track"):
        # Check the authored configuration before baking as well as the runtime
        # export (see south_sport_reference.py). A union hides overlaps.
        t=authored["track"];c=ground(t["center"])
        start,end=map(ground,t["axis_points"])
        dx,dy=end[0]-start[0],end[1]-start[1]
        length=math.hypot(dx,dy)
        scale=data["reference_projection"]["unit"]/authored.get("reference_unit",data["reference_projection"]["unit"])
        a,b=dx/length*t["half_straight"]*scale,dy/length*t["half_straight"]*scale
        fields["track"]=LineString([(c[0]-a,c[1]-b),(c[0]+a,c[1]+b)]).buffer(t["radius"]*scale,quad_segs=48)
    courts=authored.get("courts",[])
    if courts and isinstance(courts[0],dict):
        fields.update((court["id"],Polygon([ground(p) for p in court["points"]])) for court in courts)
    elif courts:
        fields["courts"]=Polygon([ground(p) for p in courts])
    return fields
def geometry(region,include_extensions=True):
    data=read("data/blender_models/"+region+"_campus.json")
    authored=read("data/blender_models/"+region+"_campus_landscape_authored.json")
    ground=projector(data)
    specs=authored["paths"]
    if region=="hightech":specs=read("data/blender_models/hightech_living_authored.json")["paths"]+specs
    layout_scale=data["reference_projection"]["unit"]/authored.get("reference_unit",data["reference_projection"]["unit"])
    roads=[(s["id"],LineString([ground(p) for p in s["points"]]).buffer(s["width"]*layout_scale/2+.4,cap_style=1,join_style=1)) for s in specs]
    if include_extensions:
        roads.extend((s["id"],LineString(s["points"]).buffer(s["width"]/2+.4)) for s in data.get("street_paths",[]))
    if "lakes" in authored:
        water=unary_union([Polygon([ground(p) for p in w["points"]]) for w in authored["lakes"]])
    else:
        water=unary_union([Polygon(w["polygon"]) for w in data.get("water",[])])
    boundary=Polygon([ground(p) for p in authored["boundary"]])
    buildings=[(p["id"],Polygon(p["polygon"])) for p in data["parts"]]
    fields=individual_fields(data,authored,ground)
    field=unary_union(list(fields.values())) if fields else None
    return data,authored,ground,roads,water,boundary,buildings,field
def audit(region,include_trees=False):
    data,authored,ground,roads,water,boundary,buildings,field=geometry(region)
    issues=[]
    surfaces=list(individual_fields(data,authored,ground).items())
    for i,(name,shape) in enumerate(surfaces):
        for other,target in surfaces[i+1:]:
            overlap=shape.intersection(target).area
            if overlap>.02:issues.append({"field":name,"target":other,"area":round(overlap,3)})
    for name,road in roads:
        for target,shape in [("water",water),("outside_boundary",road.difference(boundary)),("sports_field",field)]:
            if shape is None:continue
            area=shape.area if target=="outside_boundary" else road.intersection(shape).area
            if area>.02:
                hit=shape if target=="outside_boundary" else road.intersection(shape)
                c=hit.centroid;p=data["reference_projection"]
                point=[p["origin"][0]+(p["right"][0]*c.x+p["right"][1]*c.y)/p["unit"],p["origin"][1]-(p["up"][0]*c.x+p["up"][1]*c.y)/p["unit"]]
                issues.append({"road":name,"target":target,"area":round(area,3),"at":[round(v,2) for v in point]})
        for bid,p in buildings:
            area=road.intersection(p).area
            if area>.05:issues.append({"road":name,"target":bid,"area":round(area,3)})
    if field:
        if field.intersection(water).area>.05:issues.append({"field":"sports","target":"water"})
        if field.difference(boundary).area>.05:issues.append({"field":"sports","target":"outside_boundary"})
        for bid,p in buildings:
            area=field.intersection(p).area
            if area>.05:issues.append({"field":"track","target":bid,"area":round(area,3)})
    for bid,shape in buildings:
        area=shape.intersection(water).area
        if area>.05:issues.append({"water":"lake","target":bid,"area":round(area,3)})
        outside=shape.difference(boundary).area
        if outside>.05:issues.append({"building":bid,"target":"outside_boundary","area":round(outside,3)})
    for bridge in authored.get("bridges",[]):
        a,b=[ground(p) for p in bridge["points"]]
        line=LineString([a,b])
        if not line.intersects(water):issues.append({"bridge":bridge["id"],"target":"no_water_crossing"})
        if water.contains(Point(a)) or water.contains(Point(b)):issues.append({"bridge":bridge["id"],"target":"end_in_water"})
        deck=line.buffer(bridge["width"]/2,cap_style=2)
        for bid,shape in buildings:
            if deck.intersection(shape).area>.02:issues.append({"bridge":bridge["id"],"target":bid})
    for walk in authored.get("water_walks",[]):
        deck=Polygon([ground(p) for p in walk["points"]])
        line=LineString([ground(p) for p in walk["walkline"]])
        if not deck.is_valid or not deck.covers(line):issues.append({"bridge":walk["id"],"target":"invalid_or_off_deck"})
        if not line.intersects(water) or any(Point(p).distance(water)<.8 for p in (line.coords[0],line.coords[-1])):
            issues.append({"bridge":walk["id"],"target":"no_bank_to_bank_connection"})
        corridor=line.buffer(.28,cap_style=2).intersection(water.buffer(.70))
        if not deck.covers(corridor):issues.append({"bridge":walk["id"],"target":"corridor_too_narrow"})
        for bid,shape in buildings:
            if deck.intersection(shape).area>.02:issues.append({"bridge":walk["id"],"target":bid})
        if include_trees:
            for i,tree in enumerate(data["trees"]):
                if deck.distance(Point(tree[:2]))<.8:issues.append({"tree":i,"target":walk["id"]})
    if include_trees:
        road_union=unary_union([shape for _,shape in roads])
        building_union=unary_union([shape for _,shape in buildings])
        for i,tree in enumerate(data["trees"]):
            p=Point(tree[:2])
            for name,shape in [("road",road_union),("water",water),("building",building_union),("sports_field",field)]:
                if shape is not None and shape.contains(p):issues.append({"tree":i,"target":name})
            if not boundary.covers(p):issues.append({"tree":i,"target":"outside_boundary"})
    return issues
if __name__=="__main__":
    parser=argparse.ArgumentParser();parser.add_argument("regions",nargs="*",default=["hightech","middle"])
    parser.add_argument("--strict",action="store_true");parser.add_argument("--include-trees",action="store_true")
    args=parser.parse_args();failures=0
    for region in args.regions:
        issues=audit(region,args.include_trees);failures+=len(issues)
        print(region,"issues=",len(issues))
        for issue in issues:print(json.dumps(issue,ensure_ascii=False))
    if args.strict and failures:raise SystemExit(1)
