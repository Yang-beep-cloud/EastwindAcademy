"""Blender 4.5. Original modular facade reliefs and NPC wardrobe in metres."""
import sys
import json
from pathlib import Path
import bpy

sys.path.insert(0,str(Path(__file__).resolve().parent))
import build_d201 as lib

OUT=lib.ROOT/"assets/campus_life"
ART=lib.ROOT/"art/blender/campus_life"
SOURCE=ART/"campus_visits.blend"
KIT=OUT/"campus_visits.glb"
REPORT=OUT/"build_report.json"

def boxes(name, rows):
    mesh=lib.Mesh(name,collection)
    for color,x,z,y,w,d,h in rows:
        mesh.box((x,-z,y),(w,d,h),color)
    mesh.finish()


def porch(name,accent,icon):
    rows=[
        ("Indigo",0,-.216,1.28,2.63,.493,2.56),
        (accent,0,-.405,2.684,3.09,.397,.14),
        ("Indigo",0,.058,1.28,2.64,.205,2.56),
        ("Enamel",0,.175,1.14,2.36,.085,2.22),
        ("Parchment",0,.09,.056,2.88,.381,.112),
        ("Indigo",0,.334,2.57,3.02,1.11,.12),
        (accent,0,.33,2.684,3.1,1.16,.14),
        ("Brass",0,.912,2.636,3.12,.035,.05),
        ("Indigo",0,.966,2.67,.79,.142,.77),
        (accent,0,1.047,2.67,.68,.038,.66),
        ("Indigo",0,.239,1.21,.049,.052,2.1)]
    for s in (-1,1):
        rows += [("Glass",s*.56,.221,1.47,1.02,.048,1.39),
                 ("Glint",s*.56,.25,1.986,1.018,.018,.17),
                 ("Deep",s*.56,.22,.412,1.01,.042,.45),
                 ("Brass",s*.098,.281,1.067,.035,.069,.342),
                 ("Parchment",s*1.241,.106,1.25,.161,.308,2.5),
                 ("Indigo",s*1.24,.168,.25,.24,.299,.49),
                 ("Brass",s*1.245,.259,1.96,.188,.11,.32),
                 ("Ivory",s*1.245,.334,1.964,.117,.092,.26),
                 (accent,s*1.23,.43,2.448,.16,.786,.145)]
        for row in range(4):
            rows.append(("Glint",s*.56+(row-2)*.115,.251,1.29+row*.114,.116,.018,.115))
    for row,bits in enumerate(icon.split("/")):
        for i,c in enumerate(bits):
            if c=="1":rows.append(("Ivory",(i-3)*.081,1.077,2.67+(3-row)*.081,.081,.03,.081))
    if name=="Kitchen":
        for i in range(11):
            rows.append(("Parchment" if i%2 else "Tomato",(i-5)*.266,.924,2.49,.266,.122,.29 if i%2 else .38))
    if name in ("Stacks","Gallery"):
        for side in (-1,1):
            for i in range(3):
                rows.append(("Parchment",side*1.26,.197,2.24+.088*i,.264+.069*i,.19,.079))
    if name=="Residence":
        for side in (-1,1):
            rows.append(("Copper",side*1.23,.26,1.06,.295,.166,.314))
            rows.append(("Indigo",side*1.23,.35,1.116,.197,.01,.049))
    if name=="Lab":
        for side in (-1,1):
            for j in range(3):
                rows.append(("Jade",side*.94,.909,2.541+j*.05,.61,.08,.016))
    boxes(name,rows)


if __name__=="__main__":
    OUT.mkdir(exist_ok=True,parents=True)
    ART.mkdir(exist_ok=True,parents=True)
    lib.protect_hand_edits(REPORT,[SOURCE,KIT])
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0
    collection=lib.collection("Walk-up campus | signs, entryways and wearables")
    for key,tint in dict(Indigo="1d3049",Deep="203c4d",Glass="417b95",Glint="80b6bc",Enamel="296469",
                         Brass="ecad4b",Parchment="f1dfb9",Ivory="fff5ce",Tomato="cf5237",Jade="218c74",
                         Copper="a04f34",Plum="80456c",Marine="33649b",Mint="b2e4ba",Violet="65548c").items():
        lib.material(key,tint)
    lib.material("Hair","30263c")
    lib.material("Lock","443248")
    lib.material("BasketOrange","eb7224")
    porch("Stacks","Jade","0000000/1100011/1010101/1010101/1010101/1100011/0011100")
    porch("Kitchen","Tomato","0010100/0101000/0010100/0000000/1111111/0111110/0011100")
    porch("Lab","Marine","0011100/0010100/0010100/0100010/0111110/1001001/1111111")
    porch("Court","Tomato","0011100/0101010/1010101/1111111/1010101/0101010/0011100")
    porch("Residence","Copper","0001000/0011100/0111110/1100011/0101010/0101010/0110110")
    porch("Gallery","Plum","0001000/0111110/1111111/0000000/0101010/0101010/1111111")
    porch("Studio","Violet","0000011/0001111/0001001/0001001/0111011/1110011/1100000")
    porch("Service","Jade","0001000/0000000/0011000/0001000/0001000/0001000/0011100")
    porch("Infirmary","Jade","0000000/0011100/0011100/1111111/0011100/0011100/0000000")
    porch("School","Marine","0001000/0011100/1111111/0111110/0011101/0111110/0000000")
    # Face accessories are relative to the moving Neck rather than the head centre.
    boxes("BookSpecs",[("Indigo",0,.239,.172,.056,.012,.014)]+[
        ("Indigo",s*.106+dx,.239,.159+dy,w,.013,h) for s in (-1,1)
        for dx,dy,w,h in [(0,.062,.157,.017),(0,-.06,.157,.016),(-.074,0,.015,.115),(.074,0,.015,.115)]])
    boxes("RunnerCap",[("Tomato",0,0,.436,.495,.48,.108),("Ivory",0,.22,.404,.51,.284,.029),
                       ("Brass",0,.246,.45,.069,.018,.048),("Tomato",0,.21,.426,.514,.30,.029)])
    boxes("CookHat",[("Parchment",0,0,.421,.50,.48,.068),("Ivory",0,.012,.502,.528,.496,.125),
                     ("Ivory",0,.01,.571,.354,.361,.051),("Tomato",0,.25,.422,.133,.025,.057)])
    boxes("Earphones",[("Indigo",0,0,.45,.516,.107,.052)]+[
        (k,s*x,0,z,w,d,h) for s in (-1,1) for k,x,z,w,d,h in
        [("Indigo",.255,.316,.041,.094,.269),("Brass",.265,.177,.089,.169,.182),("Deep",.301,.175,.04,.088,.109)]])
    boxes("PlumBow",[("Plum",-.20,.199,.392,.092,.122,.131),("Tomato",-.114,.232,.399,.079,.086,.098),
                     ("Brass",-.158,.262,.389,.044,.053,.043)])
    boxes("SatchelBook",[("Marine",0,.059,-.117,.191,.085,.235),("Parchment",0,.075,-.114,.171,.085,.215),
                         ("Jade",0,.121,-.114,.19,.022,.242),("Brass",0,.138,-.056,.133,.025,.023)])
    # A short wall at the end of a wing cannot fit a full-size canopy.
    boxes("WallPlaque",[("Indigo",0,-.086,1.62,1.18,.59,.61),
                        ("Jade",0,.216,1.62,1.076,.028,.517),
                        ("Brass",0,.13,1.98,1.29,.39,.104),
                        ("Ivory",0,.247,1.956,.77,.17,.054)])
    boxes("DoorName",[("Indigo",0,.26,2.235,2.15,.117,.272),
                      ("Brass",0,.322,2.108,2.16,.012,.019)])
    boxes("KitchenApron",[("Ivory",0,.166,.106,.297,.022,.356),
                          ("Parchment",0,.161,-.128,.439,.04,.263),
                          ("Tomato",0,.187,.019,.445,.02,.053),
                          ("Tomato",0,.191,.16,.091,.033,.05),
                          ("Ivory",0,.201,-.092,.21,.016,.127)])
    boxes("RibbonHair",[("Hair",0,-.249,.158,.327,.091,.424),
                        ("Lock",0,-.282,.233,.209,.091,.276),
                        ("Hair",-.232,.068,.138,.063,.224,.342),
                        ("Hair",.232,.068,.12,.063,.23,.377),
                        ("Lock",.234,.187,.18,.061,.053,.276)])
    boxes("TopKnot",[("Hair",0,-.211,.421,.237,.218,.145),
                     ("Lock",0,-.212,.507,.167,.152,.039),
                     ("Tomato",0,-.242,.362,.224,.188,.042)])
    boxes("SidePart",[("Lock",-.122,.207,.321,.209,.13,.145),
                      ("Hair",-.178,.222,.249,.093,.112,.061),
                      ("Lock",-.191,.095,.383,.125,.293,.097)])
    # Ball origin at its centre. Separate bands stay visible during dribbles.
    ball=[("Copper",0,0,0,.226,.226,.222)]
    for axis in range(3):
        dims=[.17,.17,.17]
        dims[axis]=.278
        ball.append(("BasketOrange",0,0,0,*dims))
        for side in (-1,1):
            band=[.018,.018,.018]
            band[(axis+1)%3]=.176
            center=[0,0,0]
            center[axis]=side*.139
            ball.append(("Indigo",*center,*band))
    boxes("Basketball",ball)
    lib.export(lib.ASSET_OBJECTS,KIT)
    for i,obj in enumerate(lib.ASSET_OBJECTS):
        obj.location=((i%5)*3.9,(i//5)*3.4,0)
    bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE),compress=True)
    REPORT.write_text(json.dumps({"generated_sources":lib.source_hashes([SOURCE,KIT])},indent=2),encoding="utf8")
    print("Campus visits: exported",len(lib.ASSET_OBJECTS),"editable meshes")
