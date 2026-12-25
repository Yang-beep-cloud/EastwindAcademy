"""Prepare metre-space strips and paved thresholds as triangles for Blender."""
import json
import shapely as s
from shapely.ops import substring
from shapely import LineString, Point, Polygon
from register_campuses import REGIONS, ROOT, geometry, footprints

def sweep(line,radius):
    return line.buffer(radius,quad_segs=4)

def build(region):
    d,a,g,roads,water,b,parts,field=geometry(region)
    by_id=footprints(d)
    built=s.union_all(list(by_id.values()))
    trunk=s.union_all([Point(x,y).buffer(.48,quad_segs=4) for x,y,h in d['trees']])
    lanes=d['street_paths']
    traces=[(LineString(row['points']),row['width']) for row in lanes]
    old=s.union_all([q for _,q in roads[:-len(lanes)]])
    exclude=old.union(built).union(water.buffer(.4))
    if field is not None:exclude=exclude.union(field)
    apron=s.union_all([s0.buffer(.94,quad_segs=2).difference(s0) for s0 in by_id.values()])
    # Give the curb/sidewalk strip enough width to read at the overview camera
    # while keeping the authored road centreline and collision widths intact.
    outer=s.union_all([sweep(p,w/2+.40) for p,w in traces]).difference(old)
    inner=s.union_all([sweep(p,w/2) for p,w in traces]).difference(old)
    road=s.union_all([sweep(p,w/2) for p,w in traces if w>=2.55]).difference(old)
    assert outer.disjoint(built) and outer.disjoint(trunk)
    apron=apron.intersection(b.buffer(-.2)).difference(exclude).difference(outer).difference(trunk)
    # Follow the inferred external thresholds. Preserve gardens, courtyards and water edges.
    groups={'apron_stone':(apron,.002),'path_dark':(inner.difference(road),.015),
            'road':(road,.015),'trim':(outer.difference(inner),.03)}
    marks=[]
    # The official campus sheets show centre marks on the wider internal
    # access roads as well as the two east-campus arterials. Keep the threshold
    # below the 3.2 m west/high-tech lanes so those roads do not read as bare
    # grey strips in the overview.
    for axis,width in traces:
        if width<2.9:continue
        for k in range(2,int(axis.length)-2,5):
            dash=substring(axis,k,k+1.78).buffer(.053,cap_style=2)
            if road.covers(dash):marks.append(dash)
    if marks:groups['marking']=(s.union_all(marks),.022)
    result={}
    for key,(shape,z) in groups.items():
        triangles=s.constrained_delaunay_triangles(s.set_precision(shape,.001))
        result[key]=[[[round(x,3),round(y,3),z] for x,y in list(s.orient_polygons(t).exterior.coords)[:3]]
                     for t in triangles.geoms if t.area>.00001]
    print(region,len(lanes),round(sum(p.length for p,w in traces),1),sum(len(row) for row in result.values()))
    return result

if __name__=="__main__":
    dest=ROOT/"tools/qa/paving_geometry.json"
    dest.write_text(json.dumps({k:build(k) for k in REGIONS},separators=(',',':')),encoding='utf8')
