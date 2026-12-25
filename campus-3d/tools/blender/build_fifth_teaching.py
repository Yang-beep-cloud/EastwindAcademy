"""Teaching Building 5, official East reference, four front bays and recessed spine."""
from pathlib import Path
import sys
import json
import bpy
from mathutils import Vector

sys.path.insert(0,str(Path(__file__).parent))
import build_d201 as kit
from build_spring_details import apertures

root=kit.ROOT
folder=root/"art/blender/registered"
folder.mkdir(parents=True,exist_ok=True)
out=root/"assets/blender_campus/registered"
out.mkdir(parents=True,exist_ok=True)
source=folder/"p10624.blend"
target=out/"p10624.glb"
report=folder/"p10624.json"
kit.protect_hand_edits(report,[source])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
p=json.loads((root/"data/blender_models/east_campus.json").read_text("utf8"))["reference_projection"]
a,b=p["right"][:2]
c,d=[-v for v in p["up"][:2]]
# Front eaves at (869,128) ... (963,151); five storeys account for 19.2 map units.
def ground(u,v):
    x=(869+u+.63*v-p["origin"][0])*p["unit"]
    y=(147+.241*u-v-p["origin"][1])*p["unit"]
    return Vector(((d*x-b*y)/(a*d-b*c), (a*y-c*x)/(a*d-b*c)))

colors={"wall":"c8cfcd","side":"9ba9b4","limestone":"e3e2d5","trim":"f3efe6","blue":"b6dfeb",
        "glass":"4779a4","glass_shadow":"354761","metal":"687883","roof":"b4b9be","roof_dark":"838995",
        "roof_edge":"d7dbdc","entry":"7c4935","fins":"e3eeed","teal":"71b0bd"}
for key,value in colors.items(): kit.material(key,value)
parts=[]
wall=kit.wall_box

def panel(mesh,p,q,z,h,n,back=False):
    length=(q-p).length
    step=length/n
    for i in range(n):
        t=(i+.5)/n
        wall(mesh,p,q,t,z,step*.57,h,.073,"glass" if not back else "glass_shadow",.055)
        wall(mesh,p,q,t,z, .06,h,.06,"trim",.109)
        wall(mesh,p,q,t,z+.25,step*.57,.062,.06,"trim",.113)
        wall(mesh,p,q,t,z-h*.5,step*.63,.095,.18,"limestone",.123)
        if not back and i+1<n:
            wall(mesh,p,q,(i+1)/n,z,step*.345,h,.12,"blue",.102)

def block(name,u,v,w,depth,floors,role):
    pid="p10624__"+name
    col=kit.collection(pid)
    corners=[ground(x,y) for x,y in ((u,v),(u+w,v),(u+w,v+depth),(u,v+depth))]
    height=3.2*floors
    # The back corridor adjoins the bays. Do not double-face the shared walls.
    shell=kit.Mesh(name+"_mass",col)
    roof=kit.Mesh(name+"_parapet",col)
    facade=kit.Mesh(name+"_details",col)
    shell.face([(x,y,height) for x,y in corners],"roof")
    shell.face([(x,y,0) for x,y in corners[::-1]],"side")
    for side,(s,t) in enumerate(zip(corners,corners[1:]+corners[:1])):
        if role=="bay" and side==2: continue
        if role=="tower" and side==1:
            t=s.lerp(t,.5)
        length=(t-s).length
        shell.face([(*s,0),(*t,0),(*t,height),(*s,height)],"wall" if side==0 else "side")
        if not (role=="spine" and side==0):
            wall(roof,s,t,.5,height+.12,length,.26,.23,"roof_edge",-.105)
            wall(roof,s,t,.5,height-.075,length,.2,.14,"roof_dark",.018)
        if role=="spine" and side==0:
            for x,span in [(-11,11),(19,6),(44,6),(69,6)]:
                l,r=ground(x,9),ground(x+span,9)
                for level in range(5):
                    wall(facade,l,r,.5,level*3.2+1.6,(r-l).length*.98,2.44,.12,"glass_shadow",.05)
                    wall(facade,l,r,.5,level*3.2+.08,(r-l).length,.22,.31,"limestone",.13)
                    for i in range(1,5):
                        wall(facade,l,r,i/5,level*3.2+1.62,.066,2.43,.1,"metal",.14)
                wall(facade,l,r,.5,2.85,(r-l).length,.125,1.32,"teal",.64)
            continue
        if role=="tower":
            if side==0:
                wall(facade,s,t,.5,height*.5,length*.55,height*.96,.1,"glass",.063)
                for i in range(4):
                    wall(facade,s,t,.24+i*.17,height*.51,.15,height*1.03,.25,"fins",.2)
            continue
        if role=="spine" and side==1: continue
        for level in range(floors):
            base=level*3.2
            if role=="bay" and side==0:
                panel(facade,s,t,base+1.78,2.12,3)
                wall(facade,s,t,.5,base+2.99,length,.28,.18,"limestone",.075)
                for k in [.03,.97]:
                    wall(facade,s,t,k,base+1.6,.53,3.2,.26,"trim",.107)
            elif side==2:
                panel(facade,s,t,base+1.79,1.64,max(1,round(length/3.2)),True)
            elif side==3:
                wall(facade,s,t,.5,base+1.78,length*.77,1.68,.09,"glass",.06)
                wall(facade,s,t,.5,base+2.82,length,.19,.155,"trim",.09)
            else:
                wall(facade,s,t,.82,base+1.76,.84,1.7,.08,"glass_shadow",.06)
    if role=="spine":
        for start,width in [(42,14),(74,10)]:
            poly=[ground(x,y) for x,y in [(start,10),(start+width,10),(start+width,14),(start,14)]]
            roof.prism(poly,height,height+2.15,"side","roof_edge")
            wall(roof,poly[0],poly[1],.25,height+.94,1.05,1.86,.1,"entry")
            panel(roof,poly[0].lerp(poly[1],.43),poly[1],height+1.17,.64,2,True)
    for mesh in (shell,roof,facade):
        obj=mesh.finish()
        if obj:
            obj["building_id"]="p10624"
            obj["part_id"]=pid
    parts.append(dict(id=pid,building_id="p10624",polygon=[list(k) for k in corners],height=height,floors=floors,source_part=name))

for i,u in enumerate((0,25,50,75)):
    block("teaching_bay_"+str(i+1),u,0,19,9,5,"bay")
block("rear_gallery",-11,9,105,6,5,"spine")
block("west_stair",-19,3,8,12,5,"tower")
kit.export(kit.ASSET_OBJECTS,target)
bpy.ops.wm.save_as_mainfile(filepath=str(source),compress=True)
doc=dict(parts=parts,windows=apertures(target),blend=source.relative_to(root).as_posix(),glb=target.relative_to(root).as_posix(),
         mesh_objects=len(kit.ASSET_OBJECTS),generated_sources=kit.source_hashes([source]),
         reference="full_east/official_zoom2.png, box 835 90 986 201 in 760-high coordinates. Hidden stair and rear windows interpreted.")
report.write_text(json.dumps(doc,indent=1),encoding="utf8")
print("FIFTH",len(doc['parts']),len(doc['windows']))
