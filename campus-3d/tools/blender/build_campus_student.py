"""Editable metre-scale campus walker. Modelled from cross sections rather than sprites.

Coordinates below: right, FORWARD, height (metres). Forward becomes +Z in Godot.
Pivot nodes are a lightweight rigid rig; the same joint names drive in-game gait.
"""
import json
import math
import sys
from pathlib import Path

import bpy
import bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).parent))
import build_d201 as lib
from human_student_anatomy import Anatomy

ROOT = lib.ROOT
BLEND = ROOT / "art/blender/campus_student/campus_student.blend"
GLB = ROOT / "assets/student/campus_student.glb"
REPORT = GLB.parent / "build_report.json"
COLORS = {
    "JacketCloth":"#244a60","JacketShade":"#182e47","JacketLight":"#497691",
    "CottonIvory":"#ffefd3","Fleece":"#f6e3bf","FleeceShadow":"#d9ae83","Citrus":"#ffc365",
    "Canvas":"#db7644","Flap":"#f3a34f","Binding":"#873e32","Leather":"#513337",
    "Buckle":"#e6a64d","Jeans":"#333850","JeansLight":"#45516d","JeanCuff":"#616d86",
    "Skin":"#d39b7e","Complexion":"#ffffff","Hair":"#332b29","HairSilk":"#392e2a","Eyebrow":"#493c36",
    "Sclera":"#d8c8b9","IrisAmber":"#594433","IrisRim":"#392e2a","Pupil":"#252222",
    "ShoeDark":"#22374a","Rubber":"#fff1d8","Shoelace":"#e6b486","Tab":"#e7533e",
}

def xyz(pos):
    return Vector((pos[0]*.89, -pos[1], pos[2]))

def run():
    lib.protect_hand_edits(REPORT, [BLEND, GLB])
    BLEND.parent.mkdir(exist_ok=True, parents=True); GLB.parent.mkdir(exist_ok=True, parents=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = 'METRIC'
    col = lib.collection("CampusWalker_Editable")
    for key, color in COLORS.items(): lib.material(key,color)
    for key in ("Hair","HairSilk","IrisAmber","IrisRim","Pupil","Sclera"):
        shader=lib.MATERIALS[key].node_tree.nodes["Principled BSDF"]
        shader.inputs["Roughness"].default_value=.69 if key.startswith("Hair") else .32
        shader.inputs["Specular IOR Level"].default_value=.28
    anatomy=Anatomy(BLEND.parent/"makehuman_reference/hm08.obj",col,lib.MATERIALS)
    nodes={}; origins={}
    def joint(name, p, parent):
        n = bpy.data.objects.new(name,None)
        n.empty_display_type='PLAIN_AXES'; n.empty_display_size=.055
        col.objects.link(n); nodes[name]=n; origins[name]=xyz(p)
        if parent: n.parent=nodes[parent]
        n.location=origins[name]-(origins[parent] if parent else Vector((0,0,0)))
        return n
    meshes=[]
    def part(name, rig, faces):
        m=lib.Mesh(name,col)
        for points,mat in faces:
            # Author from front; reverse the horizontal handedness when storing Blender XYZ.
            m.face([xyz(p)-origins[rig] for p in reversed(points)],mat)
        obj=m.finish();obj.parent=nodes[rig];meshes.append(obj)
        bm=bmesh.new(); bm.from_mesh(obj.data)
        bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.000015)
        bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
        bm.to_mesh(obj.data); bm.free()
        if name.startswith(("HipYoke","ShapedFieldJacket","Bookbag","FoldoverFlap","DenimTrouser","RaglanOnePiece","Sneaker")):
            # Bake one cloth-smoothing pass so the runtime GLB and editable
            # blend have identical silhouettes. Keep soles/pivots unchanged.
            sub=obj.modifiers.new("Tailored fabric", "SUBSURF"); sub.levels=1
            bpy.context.view_layer.objects.active=obj
            bpy.ops.object.modifier_apply(modifier=sub.name)
        for f in obj.data.polygons: f.use_smooth=True
        return obj
    def shell(name, rig, rows, mat, count=20, power=1, drape=0):
        """Right, forward, elevation, half width, half depth. Positive drape
        offsets the rows at the sides of a garment to suggest slack fabric."""
        rings=[]
        for j,(x,f,z,w,d) in enumerate(rows):
            ring=[]
            for i in range(count):
                a=math.tau*(i+.5)/count
                u,v=math.cos(a),math.sin(a)
                fold=drape*math.sin(a*5+.48*j)*math.sin((j+.25)*math.pi/len(rows))
                ring.append((x+(w+fold)*math.copysign(abs(u)**power,u),
                             f+(d+fold)*math.copysign(abs(v)**power,v),
                             z+fold*1.4))
            rings.append(ring)
        def shade(j): return mat if isinstance(mat,str) else mat[j]
        faces=[(list(reversed(rings[0])),shade(0)),(rings[-1],shade(-1))]
        for k,(a,b) in enumerate(zip(rings,rings[1:])):
            for i in range(count):
                j=(i+1)%count
                faces.append(([a[i],a[j],b[j],b[i]],shade(k)))
        return part(name,rig,faces)

    def pipe(name, rig, path, radii, mat, n=9):
        """Run bindings, piping and drawstrings along a centre line."""
        rings=[]; pts=list(map(Vector,path))
        for k,p in enumerate(pts):
            axis=(pts[min(k+1,len(pts)-1)]-pts[max(0,k-1)]).normalized()
            u=axis.orthogonal().normalized() if k==0 else (u-axis*axis.dot(u)).normalized()
            v=axis.cross(u)
            r=radii[k] if isinstance(radii,list) else radii
            rings.append([p+r*(u*math.cos(math.tau*i/n)+v*math.sin(math.tau*i/n)) for i in range(n)])
        faces=[(rings[0],mat),(rings[-1],mat)]
        for a,b in zip(rings,rings[1:]):
            faces.extend(([a[i-1],a[i],b[i],b[i-1]],mat) for i in range(n))
        return part(name,rig,faces)

    def patch(name,rig,outline,thick,mat):
        """Small sewn patches and tabs. Outline points follow the worn fabric."""
        back=[(x,f-thick,z) for x,f,z in outline]
        faces=[(list(reversed(outline)),mat),(back,mat)]
        for i in range(len(back)):
            j=(i+1)%len(back)
            faces.append(([outline[i],outline[j],back[j],back[i]],mat))
        return part(name,rig,faces)

    joint("StudentRig",(0,0,0),None)
    joint("Pelvis",(0,0,.865),"StudentRig")
    joint("Spine",(0,0,.945),"Pelvis")
    joint("Neck",(0,.008,1.415),"Spine")
    shell("HipYoke","Pelvis",[(0,-.011,.777,.14,.079),(0,-.014,.813,.177,.106),
        (0,-.013,.886,.18,.119),(0,0,.93,.159,.097)],"Jeans",24,.82)
    # Cotton tee below the cropped, loose varsity jacket.
    shell("ShirtTail","Spine",[(0,.002,.837,.182,.12),(0,0,.855,.187,.125),
        (0,0,.915,.176,.121)],"CottonIvory",32,.86,.004)
    jacket=shell("ShapedFieldJacket","Spine",[
        (0,0,.887,.177,.114),(0,-.005,.917,.191,.13),(0,-.004,.95,.212,.139),
        (0,-.006,1.043,.199,.131),(0,-.003,1.156,.204,.136),
        (0,.002,1.254,.22,.144),(0,0,1.301,.234,.134),(0,-.003,1.335,.20,.109),
        (0,-.004,1.369,.126,.078)],"JacketCloth",32,.89,.004)
    coat=BVHTree.FromPolygons([v.co+origins["Spine"] for v in jacket.data.vertices],
                              [p.vertices[:] for p in jacket.data.polygons])
    def coat_point(p, offset):
        hit,normal,_,_=coat.find_nearest(xyz(p))
        q=hit+normal*offset
        return (q.x/.89,-q.y,q.z)
    def sewn_band(name,path,width,mat,outer):
        # A chord between two contact points cuts inside a convex shoulder.
        # Sample along the fabric and give the webbing a real rounded section.
        points=[]
        for a,b in zip(path,path[1:]):
            a,b=Vector(a),Vector(b)
            samples=max(1,math.ceil((b-a).length/.014))
            points.extend(a.lerp(b,i/samples) for i in range(samples))
        points.append(Vector(path[-1]))
        rows=[]
        for x,f,z in points:
            rows.append([coat_point((x+width*k,f,z),offset) for k,offset in
                         ((-1,.001),(-.92,outer),(.92,outer),(1,.001))])
        faces=[(list(reversed(rows[0])),mat),(rows[-1],mat)]
        for a,b in zip(rows,rows[1:]):
            for i in range(4):
                k=(i+1)%4; faces.append(([a[i],a[k],b[k],b[i]],mat))
        return part(name,"Spine",faces)
    stripe=["JacketShade","CottonIvory","JacketShade","Citrus","JacketShade"]
    shell("RibbedWaist","Spine",[(0,0,z,w,d) for z,w,d in [
        (.864,.187,.123),(.878,.19,.126),(.884,.191,.127),
        (.891,.192,.128),(.897,.193,.129),(.917,.197,.134)]],stripe,32,.89)
    # The turned hood rests on top of the pack. Its edge rises on the nape,
    # then rolls down at the front to frame the chin.
    hood_rings=[]
    for xrad,depth,center,height,rise in [(.083,.079,-.017,1.340,.006),(.162,.153,-.026,1.318,.016),
            (.183,.17,-.031,1.337,.017),(.156,.149,-.026,1.374,.016),
            (.116,.109,-.018,1.394,.013),(.079,.083,-.007,1.389,.008),
            (.061,.060,-.002,1.364,.005)]:
        ring=[]
        for i in range(48):
            t=i*math.tau/48; u=math.cos(t); v=math.sin(t)
            ring.append((xrad*u,center+depth*v,height-rise*v-.033*max(0,v)**8-.04*max(0,-v)**6+.006*math.sin(3*t)))
        hood_rings.append(ring)
    bands=[]
    for k,a in enumerate(hood_rings):
        b=hood_rings[(k+1)%len(hood_rings)]
        for i in range(len(a)):
            bands.append(([a[i-1],a[i],b[i],b[i-1]],["FleeceShadow","Fleece","Fleece","CottonIvory","CottonIvory","FleeceShadow","FleeceShadow"][k]))
    part("HoodFold","Spine",bands)
    # Inset light shirt between open lapels. The sampled path follows the
    # three-dimensional coat; a flat decal here would float on the chest.
    shirt=[(.029,.9),(.033,.956),(.032,1.02),(.028,1.145),(.036,1.26),(.063,1.325),(.067,1.364)]
    rows=[]
    for (w,z),(w2,z2) in zip(shirt,shirt[1:]):
        for i in range(5):
            t=i/5
            rows.append([coat_point(((w*(1-t)+w2*t)*k/4,.158,z*(1-t)+z2*t),.004) for k in range(-4,5)])
    part("IvoryInset","Spine",[([a[i-1],a[i],b[i],b[i-1]],"CottonIvory") for a,b in zip(rows,rows[1:]) for i in range(1,len(a))])
    for s in (-1,1):
        sewn_band("Placket%d"%s,[(s*w,.158,z) for w,z in shirt],.006,"JacketShade",.007)
        sewn_band("Welt%d"%s,[(s*.099,.12,.973),(s*.155,.092,1.055)],.011,"JacketLight",.005)
        y=1.181+.023*s
        pipe("HoodCord%d"%s,"Spine",[(s*.052,.109,1.339),(s*.048,.142,1.293),
            (s*.050,.148,1.246),(s*.057,.143,y)],.0047,"CottonIvory")
        pipe("CordStop%d"%s,"Spine",[(s*.057,.143,y+.004),(s*.058,.144,y-.015)],.0054,"Buckle")
    meshes.extend(anatomy.head(nodes["Neck"],origins["Neck"]))

    # Square canvas satchel with contrasting pleated lid, bound seams,
    # raised pocket and enamel star pin visible in the follow camera.
    shell("Bookbag","Spine",[(0,-.164,.902,.118,.052),(0,-.171,.916,.145,.079),
        (0,-.174,.96,.153,.082),(0,-.173,1.18,.153,.082),
        (0,-.166,1.243,.146,.076),(0,-.158,1.291,.123,.065),
        (0,-.155,1.305,.089,.057)],"Canvas",32,.50)
    shell("SuedeBase","Spine",[(0,-.169,.896,.113,.061),(0,-.17,.908,.147,.077),
        (0,-.17,.928,.152,.085),(0,-.17,.951,.154,.086)],"Leather",28,.54)
    shell("FoldoverFlap","Spine",[(0,-.196,1.134,.129,.08),(0,-.198,1.143,.157,.082),
        (0,-.20,1.19,.161,.083),(0,-.186,1.251,.157,.081),
        (0,-.17,1.299,.135,.067),(0,-.153,1.309,.115,.058)],"Flap",32,.50)
    shell("CanvasFrontPocket","Spine",[(0,-.24,.963,.104,.038),(0,-.245,.976,.125,.043),
        (0,-.246,1.059,.125,.045),(0,-.244,1.083,.118,.043),(0,-.238,1.092,.109,.038)],
          ["Binding","Canvas","Flap","Binding"],24,.50)
    for s in (-1,1):
        belt=[(.10,-.16,1.245),(.131,-.108,1.30),(.14,-.065,1.345),(.149,-.014,1.360),
            (.142,.044,1.344),(.134,.091,1.312),(.126,.122,1.245),(.129,.114,1.169),
            (.141,.093,1.108),(.174,.049,1.056),(.19,-.003,1.018),(.159,-.081,.985),(.12,-.15,.965)]
        sewn_band("WovenShoulderStrap%d"%s,[(s*x,f,z) for x,f,z in belt],.021,"Leather",.009)
        x,y,_=coat_point((s*.128,.123,1.172),.012)
        shell("Buckle%d"%s,"Spine",[(x,y,1.161,.020,.008),(x,y,1.179,.020,.008)],"Buckle",12,.48)
        x=.087*s
        patch("SatchelTab%d"%s,"Spine",[(x-.014,-.280,1.208),(x+.014,-.280,1.208),
             (x+.014,-.282,1.128),(x,-.281,1.112),(x-.014,-.282,1.128)],-.029,"Leather")
        patch("BrassClasp%d"%s,"Spine",[(x-.017,-.286,1.168),(x+.017,-.286,1.168),
             (x+.017,-.286,1.146),(x-.017,-.286,1.146)],-.008,"Buckle")
    patch("WovenLabel","Spine",[(-.049,-.284,1.242),(.049,-.284,1.242),
        (.049,-.286,1.191),(-.049,-.286,1.191)],-.022,"CottonIvory")
    patch("Summit","Spine",[(-.033,-.287,1.201),(-.01,-.287,1.232),(.001,-.287,1.218),
        (.014,-.287,1.226),(.033,-.287,1.201)],-.004,"JacketCloth")
    patch("EnamelStar","Spine",[(.066+r*math.sin(i*math.pi/5),-.294,1.018+r*math.cos(i*math.pi/5))
          for i in range(10) for r in [.029 if i%2==0 else .014]],-.009,"CottonIvory")
    pipe("ZipPull","Spine",[(-.076,-.285,1.087),(-.079,-.3,1.07),(-.073,-.301,1.038)],.007,"Tab")

    seams=[]
    for suffix,s in [("L",-1),("R",1)]:
        hip=.10*s; knee=.111*s; ankle=.12*s
        up="Hip"+suffix; lo="Knee"+suffix; foot="Ankle"+suffix
        joint(up,(hip,0,.852),"Pelvis");joint(lo,(knee,.016,.476),up);joint(foot,(ankle,-.007,.109),lo)
        leg=shell("DenimTrouser"+suffix,"StudentRig",[
            (ankle,-.012,.164,.066,.072),(ankle,-.012,.189,.075,.080),
            (ankle,-.012,.208,.085,.083),(ankle,-.016,.238,.079,.084),
            (s*.115,-.011,.33,.083,.088),(knee,-.004,.413,.079,.080),
            (knee,.010,.447,.082,.084),(knee,.016,.481,.084,.091),
            (knee,.013,.526,.082,.085),(s*.108,-.004,.667,.093,.105),
            (hip,-.011,.796,.102,.115),(hip,0,.865,.091,.104)],"Jeans",20,.87,.0033)
        seams.append((leg,up,lo,.476,.093))
        shell("FoldedDenim"+suffix,lo,[(ankle,-.005,.154,.073,.077),
            (ankle,-.007,.165,.076,.078),(ankle,-.009,.196,.077,.080)],
            ["JeansLight","JeanCuff"],20,.83)
        shell("Sock"+suffix,lo,[(ankle,0,.087,.047,.051),(ankle,-.004,.182,.052,.056)],"CottonIvory")
        shell("Sole"+suffix,foot,[(ankle,.045,.003,.064,.141),(ankle,.047,.012,.071,.147),
            (ankle,.047,.034,.071,.148),(ankle,.048,.04,.07,.147)],
            ["ShoeDark","Rubber","Shoelace"],24,.72)
        shell("Sneaker"+suffix,foot,[(ankle,.045,.031,.069,.146),(ankle,.044,.057,.071,.141),
            (ankle,.038,.083,.069,.132),(ankle,.007,.11,.064,.092),
            (ankle,-.01,.140,.061,.074)],"CottonIvory",20,.74)
        shell("SuedeHeel"+suffix,foot,[(ankle,-.045,.036,.068,.059),
            (ankle,-.046,.077,.065,.056),(ankle,-.042,.113,.058,.054)],
            ["JacketCloth","JacketShade"],20,.64)
        shell("HeelPull"+suffix,foot,[(ankle,-.087,.080,.017,.015),
            (ankle,-.082,.138,.017,.008)],"Tab",10,.6)
        for i in range(3):
            f=.133-.018*i; z=.082+.009*i
            pipe("Lace%d"%i+suffix,foot,[(ankle-.035,f,z-.005),(ankle,f+.004,z),(ankle+.035,f,z-.005)],.004,"JacketLight")
        upper="Shoulder"+suffix; fore="Elbow"+suffix; hand="Wrist"+suffix
        joint(upper,(s*.206,.001,1.290),"Spine")
        joint(fore,(s*.251,-.029,1.066),upper)
        joint(hand,(s*.255,.012,.861),fore)
        sleeve=shell("RaglanOnePiece"+suffix,"StudentRig",[
            (s*.255,.008,.885,.046,.053),(s*.257,.005,.902,.072,.074),
            (s*.258,.002,.941,.078,.079),(s*.258,-.004,.962,.068,.068),
            (s*.258,-.011,.989,.073,.071),(s*.254,-.021,1.035,.070,.069),
            (s*.25,-.026,1.070,.070,.070),(s*.249,-.019,1.096,.071,.075),
            (s*.246,-.016,1.159,.075,.081),(s*.233,-.007,1.216,.083,.088),
            (s*.226,-.006,1.238,.084,.089),(s*.217,-.005,1.254,.086,.093),
            (s*.209,-.003,1.289,.087,.095),(s*.194,-.004,1.32,.075,.083),
            (s*.180,-.004,1.336,.051,.064),(s*.166,-.003,1.342,.032,.041)],
            ["FleeceShadow"]+["Fleece"]*8+["JacketLight","JacketCloth"]+["Fleece"]*4,
            24,.94,.0035)
        seams.append((sleeve,upper,fore,1.066,.071))
        shell("KnitCuff"+suffix,fore,[(s*.255,f,z,w,w*1.01) for f,z,w in [
            (.013,.853,.044),(.012,.865,.046),(.010,.870,.047),
            (.009,.876,.048),(.008,.881,.049),(.006,.905,.053)]],stripe)
        meshes.append(anatomy.hand(suffix,s,nodes[hand],origins[hand]))

    # A single fabric surface crosses each bend; duplicate rigid body pieces
    # cannot maintain the elbow/knee silhouette when the player runs.
    arm=bpy.data.armatures.new("CampusFabricBones")
    rig=bpy.data.objects.new("TailoringRig",arm); col.objects.link(rig); rig.parent=nodes["StudentRig"]
    bpy.context.view_layer.objects.active=rig; rig.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    for _,a,b,_,_ in seams:
        for id in (a,b):
            bone=arm.edit_bones.new("Cloth"+id)
            bone.head=origins[id]; bone.tail=bone.head+Vector((0,0,.071))
    bpy.ops.object.mode_set(mode="OBJECT")
    for obj,a,b,center,half in seams:
        obj.parent=rig
        groups=[obj.vertex_groups.new(name="Cloth"+id) for id in (a,b)]
        for v in obj.data.vertices:
            t=max(0,min(1,(v.co.z-center+half)/(2*half))); t=t*t*(3-2*t)
            for g,w in zip(groups,(t,1-t)):
                if w>0:g.add([v.index],w,"REPLACE")
        mod=obj.modifiers.new("Elbow and knee weights","ARMATURE"); mod.object=rig
    bpy.context.scene["note"]="1.70 m campus student; editable CC0 HM08-derived head and hands. +Z up, front -Y."
    bpy.context.view_layer.update()
    bounds=[(m.matrix_world @ v.co).z for m in meshes for v in m.data.vertices]
    assert abs(max(bounds)-1.70)<.002 and abs(min(bounds))<.005, (min(bounds),max(bounds))
    for area in bpy.context.screen.areas:
        if area.type=="VIEW_3D":
            space=area.spaces.active; region=space.region_3d
            region.view_perspective="ORTHO"; region.view_distance=2.8; region.view_location=(0,0,.86)
            region.view_rotation=Vector((-.5,.94,-.34)).to_track_quat("-Z","Y")
            space.shading.color_type="MATERIAL"
    bpy.context.preferences.filepaths.save_version=0
    lib.export([*nodes.values(),rig,*meshes],GLB)
    bpy.ops.object.select_all(action="DESELECT"); bpy.context.view_layer.objects.active=nodes["StudentRig"]
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
    REPORT.write_text(json.dumps({"source_height_m":round(max(bounds)-min(bounds),4),
        "floor_to_crown_m":round(max(bounds),4),"meshes":len(meshes),"joints":list(nodes),
        "anatomy":"HM08, CC0; head and hands only","reference_sha256":__import__("human_student_anatomy").SHA,
        "generated_sources":lib.source_hashes([BLEND,GLB])},indent=2),encoding="utf-8")
    print("CAMPUS_STUDENT",len(meshes),"meshes",len(nodes),"pivots",min(bounds),max(bounds))
if __name__=="__main__": run()
