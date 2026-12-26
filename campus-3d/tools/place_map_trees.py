"""Make the on-foot trunk inventory from visible crowns, keeping hand counts first."""
from collections import Counter, defaultdict
import math
from pathlib import Path
import shapely as s
from shapely import Point, LineString, Polygon
from audit_campus_landscape import read, ROOT

# The official oblique map shows mature campus trees reaching roughly one to
# two storeys. The previous values produced canopies that read as shrubs beside
# the buildings, so the calibrated metre heights are deliberately taller.
HEIGHT={'broadleaf':7.6,'columnar':8.5,'conifer':10.0,'golden':6.4,'flowering':6.8,'palm':8.0}
TREE_HEIGHT_SCALE=1.32
# Canopy extents including the coarse voxel level.
RADIUS={'broadleaf':.46,'columnar':.24,'conifer':.31,'golden':.46,'flowering':.6,'palm':.47}

def populate(c,doc,auth,g,boundary,terrain,shells):
    symbols=read(f"data/blender_models/tree_symbols/{c}.json")
    original=read(f"data/blender_models/vegetation_reference/{c}.json")
    # Keep the official vegetation plots as a protected placement region. They
    # are evidence of real planting beds, so inferred symbols inside them must
    # remain eligible instead of being filtered out as decorative overlap.
    exact_areas=[Polygon([g(q) for q in z["polygon"]]).buffer(.12) for z in original["areas"]]
    exact_area=s.union_all(exact_areas) if exact_areas else Polygon()
    reserved=[]
    fixed=doc.get("reference_trees",[])+doc.get("avenue_trees",[])
    assert sorted(v['tree_index'] for v in fixed)==list(range(len(fixed)))
    # The baseline's unverified decorative placements are replaced as a set.
    trees=doc["trees"][:len(fixed)]
    if not doc.get("tree_height_calibrated_v2",False):
        trees=[(x,y,round(h*TREE_HEIGHT_SCALE,3)) for x,y,h in trees]
        doc["tree_height_calibrated_v2"]=True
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
    # `allowed` keeps gameplay anchors clear. Symbol placement uses a broader
    # map domain below, because an official crown may sit beside a walk or
    # inside a planting bed that was previously listed as reserved.
    allowed=boundary.buffer(-.85).difference(terrain.buffer(.32)).difference(s.union_all(reserved))
    # Keep roads, water, sports surfaces and authored lake walks clear for
    # gameplay. High-tech has a separate living-area path sheet, so include it
    # in the same clearance mask before placing source crowns.
    extra_clear=[]
    landscape=read(f"data/blender_models/{c}_campus_landscape_authored.json")
    for walk in landscape.get("water_walks",[]):
        if walk.get("points"):
            extra_clear.append(Polygon([g(q) for q in walk["points"]]).buffer(.8))
        elif walk.get("walkline"):
            extra_clear.append(LineString([g(q) for q in walk["walkline"]]).buffer(.8))
    if c=="hightech":
        living=read("data/blender_models/hightech_living_authored.json")
        for path in living.get("paths",[]):
            extra_clear.append(LineString([g(q) for q in path["points"]]).buffer(float(path.get("width",2.7))*.5+.45))
    clear=s.union_all(extra_clear) if extra_clear else None
    symbol_allowed=boundary.buffer(-.45).difference(terrain.buffer(.75))
    if clear is not None:
        symbol_allowed=symbol_allowed.difference(clear)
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
        if row['score']<.40:
            rejects['weak']+=1
            continue
        stem=min(HEIGHT[kind]*1.26,max(HEIGHT[kind]*.78,dy*scale/0.515))
        best=None
        for du,dv in [(0,0),(0,-.18),(0,.18),(-.11,0),(.11,0),(0,-.33),(0,.33),(-.18,.15),(.18,.15),(-.18,-.16),(.18,-.16)]:
            x,y=g([x0+du*dy,y0+dv*dy])
            pt=Point(x,y)
            # Symbols inside an official vegetation plot stay at the measured
            # map position. Elsewhere keep the usual road, water and building
            # clearance rules.
            exact=exact_area.contains(pt)
            # Census plots have an independently verified hand inventory.
            # Keep their exact tree set intact and do not add image-inferred
            # duplicates into those polygons.
            if exact:continue
            if not symbol_allowed.contains(pt):continue
            wall=walls.geometries[walls.nearest(pt)]
            gap=wall.distance(pt)
            # A crown can overhang a façade or a path in the official oblique
            # image. Keep only truly embedded points out and preserve the
            # measured mature height beside buildings.
            if gap<.50:continue
            height=stem
            bx,by=cell(x,y)
            # The official sheets show clustered crowns in groves. Keep the
            # source detector's suppression as the main guard and allow close
            # trunks so the runtime density does not thin the planted beds.
            # The detector already returns one stem per visible crown.  The
            # previous large suppression radius moved or dropped trees in
            # dense groves, which made the runtime planting drift from the
            # official map.  Keep only a small same-stem guard and preserve
            # separate trunks even when their canopies touch.
            duplicate_radius=.48
            if any((a-x)**2+(b-y)**2<duplicate_radius**2 for j in range(bx-1,bx+2) for k in range(by-1,by+2) for a,b in bins.get((j,k),())):continue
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
