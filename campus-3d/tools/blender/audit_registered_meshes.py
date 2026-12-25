"""Test all distinct building meshes in their registered Godot positions in Blender."""
import sys
import json
from pathlib import Path
import numpy as np
from mathutils.bvhtree import BVHTree
sys.path.insert(0,str(Path(__file__).parent))
from build_spring_details import SurfaceReader, ROOT, REGIONS

def load_mesh(doc,b):
    vertices=[]
    triangles=[]
    size=0
    # SurfaceReader applies per-node translations for repeated residences.
    for name,v,idx,_ in SurfaceReader(ROOT/b['glb']).surfaces(True):
        vertices.append(v)
        triangles.append(idx.astype(np.int32).reshape(-1,3)+size)
        size+=len(v)
    v=np.concatenate(vertices)
    fit=doc.get('asset_registration',{}).get(b['glb'])
    if fit:
        m=np.array(fit).reshape(2,3)
        v[:,[0,2]]=v[:,[0,2]]@m[:,:2].T + m[:,2]
    return v,np.concatenate(triangles)

def scan(region,doc):
    pairs=0
    hits=[]
    meshes=[]
    for b in doc["buildings"]:
        v,t=load_mesh(doc,b)
        low,high=v.min(0),v.max(0)
        tree=None
        for oid,lo,hi,other in meshes:
            if (hi<low).any() or (high<lo).any():continue
            if tree is None:tree=BVHTree.FromPolygons(v.tolist(),t.tolist(),all_triangles=True)
            pairs+=1
            overlap=tree.overlap(other)
            if overlap:
                point=v[t[overlap[0][0]]].mean(0).round(2).tolist()
                hits.append([oid,b['id'],len(overlap),point])
        if tree is None:tree=BVHTree.FromPolygons(v.tolist(),t.tolist(),all_triangles=True)
        meshes.append((b['id'],low,high,tree))
    print(region,len(meshes),"buildings",pairs,"bounds contacts",len(hits),"intersections",hits,flush=True)
    return hits

reports={}
for region in REGIONS:
    doc=json.loads((ROOT/f"data/blender_models/{region}_campus.json").read_bytes())
    reports[region]=scan(region,doc)
(ROOT/'tools/qa/registered_contacts.json').write_text(json.dumps(reports,indent=2),encoding='utf8')
