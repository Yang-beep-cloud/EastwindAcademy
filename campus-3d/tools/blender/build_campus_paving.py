"""Build the native residential streets and building plinth aprons."""
from pathlib import Path
import sys
import json
import bpy
sys.path.insert(0,str(Path(__file__).parent))
import build_d201 as kit
src=kit.ROOT/"art/blender/registered"
out=kit.ROOT/"assets/blender_campus/registered"
scene=src/"campus_paths.blend"
report=src/"campus_paths.json"
kit.protect_hand_edits(report,[scene])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
for key,tint in dict(trim="c6c6bf",path_dark="b3a998",road="717a7d",marking="e5bd65",apron_stone="c6c3b5").items():
    kit.material(key,tint)
for region,groups in json.loads((kit.ROOT/"tools/qa/paving_geometry.json").read_bytes()).items():
    col=kit.collection(region+"_paths")
    objects=[]
    for name,triangles in groups.items():
        if not triangles:continue
        layer=kit.Mesh(region+"_"+name,col)
        for tri in triangles:layer.face(tri,name)
        objects.append(layer.finish())
    kit.export(objects,out/(region+"_paths.glb"))
for col in bpy.data.collections:col.hide_viewport=not col.name.startswith('east')
bpy.ops.wm.save_as_mainfile(filepath=str(scene),compress=True)
report.write_text(json.dumps(dict(generated_sources=kit.source_hashes([scene]))),encoding='utf8')
