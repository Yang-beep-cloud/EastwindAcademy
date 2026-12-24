"""Apply the reviewed map anchors to the native models and player geometry.
The original editable footprints in registration_base never accumulate transforms.
Map measurements use 760 units of image height. Game distances are metres.
"""
from collections import defaultdict, Counter
import argparse
import json
import math
from pathlib import Path
import numpy as np
import shapely as s
from shapely import Point, Polygon, LineString
from audit_campus_landscape import geometry, read, ROOT, projector
from build_campus_walk_graph import REGIONS

DATA=ROOT/'data/blender_models'
BASE=ROOT/'tools/registration_base'
def footprints(doc):
    by_id=defaultdict(list)
    for p in doc['parts']:
        poly=Polygon(p['polygon'])
        assert poly.is_valid, p['id']
        by_id[p['building_id']].append(poly)
    return {k:s.union_all(parts) for k,parts in by_id.items()}

def conflicts(shells):
    pairs={}
    for i,(a,p) in enumerate(shells.items()):
        for b,q in list(shells.items())[i+1:]:
            if not p.intersects(q):continue
            area=p.intersection(q).area
            if area>.001:pairs[a+'/'+b]=round(area,3)
    return pairs

def register(doc,c):
    fits={}
    p=doc['reference_projection']
    source=DATA/f"registration/{c}.json"
    anchor_map=read(source) if source.is_file() else {}
    by_id={item["id"]:item for item in doc["buildings"]}
    if c=='east':
        # Retain the original as an editable source. The four-bay revision
        # is separate and has its own measured footprint and glazing.
        school=read("art/blender/registered/p10624.json")
        b=by_id['p10624']
        doc["assets"][doc["assets"].index(b['glb'])]=school['glb']
        b.update({key:school[key] for key in ['glb','blend','mesh_objects']})
        b.update(parts=len(school['parts']),features=["四个浅蓝教学单元","内凹连廊","西侧楼梯间","两组屋顶机房"])
        doc['parts']=[item for item in doc['parts'] if item['building_id']!='p10624']+school['parts']
        doc['window_replacements']={'p10624':school['windows']}
    # XY in the authoring software, XZ in Godot and screen coordinates for the anchors.
    B=np.array([p["right"][:2],[-v for v in p["up"][:2]]])/p["unit"]
    origin=np.array(p['origin'])
    for key,reg in anchor_map.items():
        raw=np.array(reg["anchors"])
        A=np.c_[raw[:,:2],np.ones(len(raw))]
        T,_,rank,_=np.linalg.lstsq(A,raw[:,2:],rcond=None)
        assert rank==3 and np.linalg.det(T[:2])>0 and reg['note'],key
        linear=np.linalg.solve(B,T[:2].T@B)
        move=np.linalg.solve(B,origin@T[:2]+T[2]-origin)
        M=np.c_[linear,move]
        for part in doc['parts']:
            if part['building_id']!=key: continue
            for shape in [part]+([part['roof_void']] if part.get("roof_void") else [])+part.get("roof_voids",[]):
                if isinstance(shape,dict) and "polygon" in shape:
                    shape["polygon"]=(np.asarray(shape["polygon"])@linear.T+move).round(6).tolist()
        M[1,:]*=-1
        M[:,1]*=-1
        fits[by_id[key]['glb']]=M.round(10).ravel().tolist()
    doc["asset_registration"]=fits
    return fits

def build(c,apply=False,plant=False):
    doc,auth,g,roads,water,boundary,_,field=geometry(c,include_extensions=False)
    doc.update(read(BASE/(c+'.json')))
    before=conflicts(footprints(doc))
    fits=register(doc,c)
    shells=footprints(doc)
    doc['street_paths']=[]
    for label,width,raw in read(DATA/'registration/lanes.json')[c]:
        pts=[g(k) for k in raw]
        band=LineString(pts).buffer(width/2+.4)
        assert boundary.covers(band) and band.disjoint(water) and (field is None or band.disjoint(field)),label
        roads.append((label,band))
        doc['street_paths'].append(dict(id=label,width=width,points=pts))
    doc['paving_asset']='assets/blender_campus/registered/'+c+'_paths.glb'
    beds=read('assets/campus_spring/'+c+'.json')['beds']
    keep_clear=s.union_all([q for _,q in roads]+list(shells.values())).buffer(.15)
    s.prepare(keep_clear)
    doc['excluded_beds']=np.flatnonzero(s.contains_xy(keep_clear,[v[0] for v in beds],[-v[1] for v in beds])).tolist()
    collisions=conflicts(shells)
    terrain=s.union_all([p for _,p in roads]+[water]+([field] if field else []))
    violations=[(k,round(v.intersection(terrain).area,2),round(v.difference(boundary).area,2))for k,v in shells.items()
                if v.intersection(terrain).area>.05 or v.difference(boundary).area>.05]
    print(c,'models',len(shells),'fits',len(fits),'overlaps',len(before),'->',len(collisions),collisions,'site',violations,flush=True)
    if plant:
        from place_map_trees import populate
        populate(c,doc,auth,g,boundary,terrain,shells)
    nearby=s.union_all(list(shells.values()))
    print(" trunk issues",[(i,round(nearby.distance(Point(x,y)),2))for i,(x,y,h) in enumerate(doc['trees'])if nearby.distance(Point(x,y))<.5][:15])
    if apply:
        assert not violations and not collisions,c
        (DATA/(c+'_campus.json')).write_text(json.dumps(doc,ensure_ascii=False,indent=2)+"\n",encoding="utf8",newline="\n")
    return doc

if __name__=="__main__":
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("regions",nargs="*")
    ap.add_argument("--apply",action="store_true")
    ap.add_argument("--plant",action="store_true")
    args=ap.parse_args()
    for region in args.regions or REGIONS:
        build(region,args.apply,args.plant)
