"""Make the on-foot trunk inventory from visible crowns, keeping hand counts first."""
from collections import Counter, defaultdict
import math
from pathlib import Path
import shapely as s
from shapely import Point, LineString, Polygon
from audit_campus_landscape import read, ROOT

HEIGHT={'broadleaf':5.8,'columnar':6.7,'conifer':7.8,'golden':4.65,'flowering':4.8,'palm':6.0}
# Canopy extents including the coarse voxel level.
RADIUS={'broadleaf':.46,'columnar':.24,'conifer':.31,'golden':.46,'flowering':.6,'palm':.47}

def populate(c,doc,auth,g,boundary,terrain,shells):
    symbols=read(f"data/blender_models/tree_symbols/{c}.json")
    original=read(f"data/blender_models/vegetation_reference/{c}.json")
    reserved=[Polygon([g(q) for q in z["polygon"]]).buffer(.12) for z in original["areas"]]
    fixed=doc.get("reference_trees",[])+doc.get("avenue_trees",[])
    assert sorted(v['tree_index'] for v in fixed)==list(range(len(fixed)))
    # The baseline's unverified decorative placements are replaced as a set.
    trees=doc["trees"][:len(fixed)]
    canopy=[]
    for z in original['areas']:
        for t in z['trees']: canopy.append(Point(g(t['crown'])))
    reserved.extend([Point(tuple(doc['spawn'][:2])).buffer(6)])
    for marker in read('data/blender_models/campus_gameplay.json')['regions'][c]['markers']:
        reserved.append(Point(g(marker['position'])).buffer(6 if marker['kind']=='bus' else 2.2))
    if doc.get('tunnel_portal'):
        reserved.append(Point(doc['tunnel_portal']['anchor'][:2]).buffer(9))
    for obj in doc.get('water_crossings',[]):
        reserved.append(Polygon(obj).buffer(.9))
    for obj in doc.get('sports_fields',[]):
        reserved.append(Polygon(obj['polygon']).buffer(.9))
    for lane in doc.get('street_paths',[]):
        reserved.append(LineString(lane['points']).buffer(lane['width']*.5+.7))
    for item in fixed:
        if item.get('road'):
            reserved.append(Point(trees[item['tree_index']][:2]).buffer(3.0))
    # Preserve exact census plots and tree-lined walks even at their edges.
    reserved.extend(p.buffer(1.55) for p in canopy)
    allowed=boundary.buffer(-.85).difference(terrain.buffer(.32)).difference(s.union_all(reserved))
    s.prepare(allowed)
    walls=s.STRtree(list(shells.values()))
    bins=defaultdict(list)
    cell=lambda x,y:(math.floor(x/3),math.floor(y/3))
    for x,y,h in trees:bins[cell(x,y)].append((x,y))
    output=[]
    rejects=Counter()
    scale=doc['reference_projection']['unit']
    # Root pixels under tall trees are usually occluded. Test the vertical
    # interval below the same canopy, never jump a road or choose another plot.
    for i,row in sorted(enumerate(symbols),key=lambda kv:-kv[1]['score']):
        kind=row['kind']
        x0,y0=row['at']
        dy=y0-row['crown'][1]
        if row['score']<.54:
            rejects['weak']+=1
            continue
        stem=min(HEIGHT[kind]*1.26,max(HEIGHT[kind]*.78,dy*scale/0.515))
        best=None
        for du,dv in [(0,0),(0,-.18),(0,.18),(-.11,0),(.11,0),(0,-.33),(0,.33),(-.18,.15),(.18,.15),(-.18,-.16),(.18,-.16)]:
            x,y=g([x0+du*dy,y0+dv*dy])
            pt=Point(x,y)
            if not allowed.contains(pt):continue
            wall=walls.geometries[walls.nearest(pt)]
            gap=wall.distance(pt)
            height=min(stem,(gap-.42)/RADIUS[kind])
            if height<max(2.75,.63*stem):continue
            bx,by=cell(x,y)
            if any((a-x)**2+(b-y)**2<1.78**2 for j in range(bx-1,bx+2) for k in range(by-1,by+2) for a,b in bins.get((j,k),())):continue
            best=(round(x,4),round(y,4),round(height,3))
            break
        if best is None:
            rejects['obstructed_or_duplicate']+=1
            continue
        x,y,_=best
        bins[cell(x,y)].append((x,y))
        output.append(dict(tree_index=len(trees),kind=kind,source=i,crown=row['crown'],score=row['score']))
        trees.append(best)
    doc['trees']=trees
    doc['illustrated_trees']=output
    print(" map trees",len(trees),"fixed",len(fixed),"inferred",dict(Counter(t["kind"] for t in output)),dict(rejects),flush=True)
