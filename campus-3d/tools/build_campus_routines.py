"""Compute road traffic lanes and playable hoops from the same ground as the 3D game."""
import json
import math
from shapely.geometry import LineString, Point
from shapely.ops import unary_union
from build_campus_walk_graph import ROOT, REGIONS, read, xz, projector, mesh_source, polygons

BASE = ROOT / "data/campus_life"
NAME = {"east":"东区", "west":"西区", "south":"南区", "hightech":"高新"}
END = {"east":.36, "west":.36, "south":.36, "hightech":.87}
SIGN = {"east":"p10631","hightech":"p18006","south":"p10775"}


def spacing(width):
    # Metres per walker on each line, with room for two-way foot traffic.
    if width >= 3.5:
        return 4.6
    if width >= 2.1:
        return 5.6
    # Narrow paths only get one line instead of two.
    return 4.8


def rounded(pt):
    return [round(c, 4) for c in pt]


def build(region):
    free, roads, fields, _, markers, model, _ = mesh_source(region)
    ground = next(p for p in polygons(free) if p.covers(Point(xz(model["spawn"]))))
    layout = read(region + "_campus_landscape_authored.json")
    paths = layout["paths"]
    if region == "hightech":
        paths = read("hightech_living_authored.json")["paths"] + paths
    scale = model["reference_projection"]["unit"]/layout.get("reference_unit",model["reference_projection"]["unit"])
    convert = projector(model)
    # The two goal posts of each line mesh are exported together, in pairs.
    posts = [p for p in read("field_fixture_collisions.json")["regions"][region]["obstacles"]
             if p.get("kind") == "basket_post"]
    assert len(posts)%2 == 0
    hoops = []
    for number in range(0,len(posts),2):
        a,b = posts[number:number+2]
        assert a["source_node"] == b["source_node"]
        for side, (near,far) in enumerate([(a,b),(b,a)]):
            p,q = near["center"],far["center"]
            distance = math.dist(p,q)
            assert 14 < distance < 31
            n = [(v-u)/distance for u,v in zip(p,q)]
            def along(length):
                return rounded([u+v*length for u,v in zip(p,n)])
            mark = along(END[region]+4.45)
            assert ground.contains(Point(mark)) and fields.contains(Point(mark))
            assert ground.covers(LineString([mark,along(END[region]+1.2)]))
            hoops.append(dict(id=region+"_hoop_"+str(number+side),label=NAME[region]+"篮球场 "+str(number//2+1)+" 号",
                              post=near["id"],mark=mark,rim=along(END[region]),direction=rounded(n),
                              height=3.07 if region=="hightech" else 3.05,board=.24 if region=="hightech" else .36,
                              credit=SIGN.get(region,""),side=side))
    stops = json.loads((BASE/"locations.json").read_bytes())[region]
    avoid = [Point(p).buffer(1.3) for p in markers.values()]
    avoid += [Point(p['host']).buffer(1.1) for p in stops.values()]
    if model.get("tunnel_portal"): avoid.append(Point(xz(model["tunnel_portal"]["anchor"])).buffer(9.))
    area = ground.buffer(-.36).intersection(roads.buffer(-.34)).difference(unary_union(avoid)).difference(fields.buffer(.5))
    lanes=[]
    def add(line, width):
        if line.geom_type != "LineString":
            for part in getattr(line,"geoms",[]): add(part, width)
            return
        if line.length < 7: return
        points=[rounded(p) for p in line.simplify(.015).coords]
        if not ground.covers(LineString(points).buffer(.31)): return
        lanes.append(dict(path=points, count=max(1,round(line.length/spacing(width)))))
    lanes_to_build=[([convert(p) for p in row["points"]],row["width"]*scale) for row in paths]
    lanes_to_build.extend((row["points"],row["width"]) for row in model.get("street_paths",[]))
    for points,width in lanes_to_build:
        spine=LineString([xz(p) for p in points])
        for side in ([-1,1] if width>2.1 else [1]):
            add(spine.offset_curve(min(1.22,width*.22)*side,join_style="bevel").intersection(area), width)
    assert lanes
    print(region,len(hoops),"hoops",len(lanes),"lanes",sum(l['count'] for l in lanes),"walkers")
    return dict(lanes=lanes,hoops=hoops)


if __name__ == "__main__":
    data = {region:build(region) for region in REGIONS}
    (BASE/"routines.json").write_text(json.dumps(data,ensure_ascii=False,separators=(',',':'))+'\n',encoding="utf8",newline="\n")
