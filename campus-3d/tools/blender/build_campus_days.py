"""Editable indoor sets and sports props. Coordinates: right, height, Godot +Z."""
import sys, json
from pathlib import Path
from math import sin, cos, tau, pi
import bpy
sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_d201 as lib
from build_middle_sports import beam

OUT=lib.ROOT/"assets/campus_days"
ART=lib.ROOT/"art/blender/campus_days"
SRC=ART/"campus_days.blend"
GLB=OUT/"campus_days.glb"
REPORT=OUT/"build_report.json"
OUT.mkdir(exist_ok=True,parents=True)
ART.mkdir(exist_ok=True,parents=True)
lib.protect_hand_edits(REPORT,[SRC,GLB])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
COL=lib.collection("Campus afternoons")
for name,rgb in dict(Ink="183449",Steel="426173",Gold="efa343",Maple="d99b5c",Honey="e8b779",
    Wood="995235",Cream="fff0ca",Paper="fffdf1",Sky="a2e1f2",Pine="22695c",Leaf="7cba62",
    Mint="77caaa",Green="16635e",Aqua="258694",Blue="26558a",Red="c64030",Orange="f87523",
    Plum="843d4d",Wall="f4deb0",Shadow="ad815c",Light="f5c987",Net="fcf5d7",Brick="cd714b").items():
    lib.material(name,rgb)

def box(c,x,y,z,w,h,d):
    mesh.box((x,-z,y),(w,d,h),c)
def line(c,a,b,t=.04):
    beam(mesh,(a[0],-a[2],a[1]),(b[0],-b[2],b[1]),t,c)
def circle(c,x,y,z,r,t=.04,start=0,end=tau):
    def point(angle):return (x+r*cos(angle),y,z+r*sin(angle))
    for i in range(32):
        line(c,point(start+(end-start)*i/32),point(start+(end-start)*(i+1)/32),t)

mesh=lib.Mesh("Classroom",COL)
box("Shadow",0,-.085,0,11.2,.15,10.5)
for i in range(28):
    box(["Honey","Light","Honey","Maple"][i%4],i*.4-5.4,-.022,0,.395,.044,10.5)
box("Wall",0,2.3,-5.1,11.2,4.65,.18)
for s in [-1,1]:
    box("Wall",s*5.57,2.3,0,.15,4.6,10.2)
    box("Aqua",s*5.47,.5,0,.07,1,10.2)
    box("Green",s*5.42,.075,0,.09,.15,10.2)
    for j in range(4):
        z=-3.7+2.47*j
        box("Sky",s*5.465,2.4,z,.08,2.49,2.14)
        for k in range(9):
            h=.22+.78*(.5+.5*sin(j*5+k*.65))
            box("Leaf" if k%3 else "Mint",s*5.405,1.15+h/2,z-.94+k*.231,.05,h,.24)
        for k in [-1,0,1]:
            box("Cream",s*5.35,2.38,z+1.075*k,.14,2.6,.07)
        for y in [1.1,2.98,3.68]:
            box("Paper",s*5.34,y,z,.18,.08,2.23)
        box("Pine",s*5.23,3.77,z,.19,.19,2.48)
        for k in range(3):
            box("Aqua" if k%2 else "Green",s*(5.29-k*.043),2.49,z-.96+k*.10,.115,2.48,.106)
box("Aqua",0,.51,-4.97,11.1,1.02,.08)
box("Ink",0,2.04,-4.88,6.55,2.11,.18)
box("Pine",0,2.04,-4.777,6.41,1.965,.04)
box("Wood",0,1.05,-4.68,6.69,.095,.26)
for x in [-2.25,-.93,1.35]:
    box("Cream",x,1.116,-4.64,.14,.026,.026)
for s in [-1,1]:
    box("Wood",4.17*s,1.67,-4.94,.95,1.38,.14)
    box("Cream",4.17*s,1.67,-4.852,.82,1.27,.04)
    for i in range(6):
        box("Red" if not i else "Aqua",4.17*s,2.15-i*.18,-4.822,.55-.11*(i%2),.065,.018)
for z in [-3,-.35,2.3]:
    for x in [-2.3,2.3]:
        box("Steel",x,4.02,z,2,.07,.26)
        box("Paper",x,3.955,z,1.93,.07,.225)
box("Wood",-.25,.47,-3.52,1.96,.94,.66)
box("Maple",-.25,.96,-3.52,2.12,.09,.74)
box("Honey",-.25,.49,-3.17,1.66,.55,.04)
box("Blue",.3,1.041,-3.49,.39,.08,.29)
box("Paper",.3,1.059,-3.48,.36,.049,.285)
mesh.finish()
mesh=lib.Mesh("Desk",COL)
box("Maple",0,.728,-.46,1.18,.075,.58)
box("Honey",0,.77,-.46,1.19,.024,.59)
box("Wood",0,.574,-.715,1.11,.215,.055)
box("Steel",0,.49,-.46,1.13,.028,.51)
box("Maple",0,.44,.047,.5,.066,.436)
box("Honey",0,.774,.237,.505,.267,.05)
for s in [-1,1]:
    for z in [-.67,-.24]: box("Ink",s*.52,.36,z,.044,.72,.044)
    for z in [-.12,.21]: box("Steel",s*.19,.225,z,.035,.45,.035)
    box("Steel",s*.19,.603,.216,.036,.36,.034)
    box("Paper",s*.116,.797,-.399,.223,.024,.292)
    for i in range(5):
        box("Shadow",s*.116,.811,-.303-.038*i,.168-.017*(i%3),.003,.007)
for i,c in enumerate(["Blue","Cream","Red"]):
    box(c,.417,.801+i*.035,-.53,.208,.035,.281)
mesh.finish()
mesh=lib.Mesh("Pencil",COL)
line("Gold",(0,0,0),(.045,.16,.045),.018)
line("Ink",(0,0,0),(-.006,-.02,-.006),.013)
mesh.finish()

mesh=lib.Mesh("Ball",COL)
def ball(a,b,r=.122):
    return (r*cos(a)*cos(b),r*cos(a)*sin(b),r*sin(a))
for i in range(12):
    a=-pi/2+i*pi/12
    for j in range(20):
        b=tau*j/20
        da,db=pi/12,tau/20
        vertices=[ball(a,b),ball(a,b+db),ball(a+da,b+db),ball(a+da,b)]
        if i==0: vertices.pop(0)
        if i==11: vertices.pop(-1)
        mesh.face(vertices,"Orange" if i>3 else "Brick")
for direction in range(4):
    def seam(t):
        x,y,z=.123*cos(t),.123*sin(t),0
        if direction==1:return (x,0,y)
        if direction==2:return (0,x,y)
        return (x,y,0)
    if direction<3:
        for j in range(24):line("Ink",seam(j*tau/24),seam((j+1)*tau/24),.009)
mesh.finish()
mesh=lib.Mesh("Goal",COL)
box("Ink",0,1.55,-1.31,.143,3.1,.143)
box("Blue",0,.73,-1.31,.39,1.46,.38)
line("Ink",(0,2.1,-1.31),(0,3.19,-.41),.122)
box("Ink",0,3.345,-.42,1.83,1.07,.106)
box("Paper",0,3.345,-.355,1.735,.976,.042)
for s in [-1,1]:
    box("Orange",s*.32,3.251,-.323,.052,.454,.023)
    box("Orange",0,3.251+s*.204,-.323,.68,.052,.023)
mesh.finish()
mesh=lib.Mesh("Rim",COL)
circle("Red",0,0,0,.229,.036)
box("Red",0,0,-.283,.124,.058,.141)
mesh.finish()
mesh=lib.Mesh("Net",COL)
for j in range(12):
    a=j*tau/12
    for b in [a+.51,a-.51]:
        line("Net",(.216*cos(a),-.014,.216*sin(a)),(.14*cos(b),-.356,.14*sin(b)),.012)
circle("Net",0,-.192,0,.163,.011)
circle("Net",0,-.352,0,.141,.011)
mesh.finish()
mesh=lib.Mesh("Footmark",COL)
for i in range(12):
    t=i*tau/12
    line("Cream",(.61*cos(t),0,.61*sin(t)),(.61*cos(t+.37),0,.61*sin(t+.37)),.069)
for s in [-1,1]: box("Gold",s*.138,0,0,.107,.028,.27)
mesh.finish()
mesh=lib.Mesh("Gym",COL)
box("Wood",0,-.074,12.5,23,.11,35)
for i in range(64):
    box(["Light","Honey","Maple","Honey","Light"][i%5],i*.35-11.025,-.021,12.5,.346,.042,35)
for s in [-1,1]:
    z=12.5+s*14
    box("Green",0,.006,z+s*1.62,18.19,.012,3.25)
    box("Paper",0,.02,z,15.08,.027,.07)
    box("Green",s*8.35,.006,12.5,1.67,.012,28)
    box("Paper",s*7.5,.021,12.5,.074,.025,28)
    box("Aqua",0,.011,z-s*2.89,4.91,.011,5.77)
    for sign in [-1,1]:box("Paper",sign*2.45,.028,z-s*2.89,.07,.01,5.8)
    box("Cream",0,.028,z-s*5.8,4.9,.01,.08)
    circle("Cream",0,.035,z-s*5.8,1.8,.067)
    circle("Paper",0,.039,z-s*1.5,6.7,.078,0 if s<0 else pi,pi if s<0 else tau)
    box("Wall",0,5.6,12.5+s*17.4,23,11.3,.32)
    box("Blue",0,1.22,12.5+s*17.16,23,2.48,.21)
    box("Wall",s*11.32,5.6,12.5,.24,11.3,35)
    for i in range(5):
        box("Steel",s*(8.65+.53*i),.24+i*.225,12.5,.565,.48+i*.45,30)
        box("Red" if i%3 else "Blue",s*(8.65+.53*i),.53+.45*i,12.5,.58,.083,30)
    for i in range(9):
        z=-3+i*3.87
        box("Sky",s*11.12,6.06,z, .17,3.78,3.55)
        box("Cream",s*10.95,6.06,z,.15,3.78,.14)
        box("Cream",s*10.95,6.06,z,.15,.12,3.66)
        box("Ink",s*10.96,4.82,z-1.93,.29,9.7,.24)
        box("Mint",s*11.09,3.02,z,.18,1.4,3.57)
    for i in range(8):
        box("Sky",i*2.61-9.15,6.42,12.5+s*17.19,2.35,3.83,.28)
    box("Ink",0,3.99,12.5+s*16.96,5.4,1.74,.28)
    box("Gold",0,4.81,12.5+s*16.8,5.4,.082,.074)
for i in range(9):
    z=i*3.8-2.8
    box("Ink",0,9.8,z,22.52,.25,.28)
    for x in [-6,0,6]: box("Paper",x,9.58,z,3,.14,.54)
box("Steel",0,10.18,12.5,23,.3,35)
box("Cream",0,.022,12.5,15,.027,.077)
circle("Cream",0,.025,12.5,1.8,.06)
mesh.finish()
lib.export(lib.ASSET_OBJECTS,GLB)
for i,obj in enumerate(lib.ASSET_OBJECTS):
    obj.location=(i*14,0,0)
bpy.ops.wm.save_as_mainfile(filepath=str(SRC),compress=True)
REPORT.write_text(json.dumps({"generated_sources":lib.source_hashes([SRC,GLB])},indent=2),encoding="utf8")
print("Days kit:",len(lib.ASSET_OBJECTS),"pieces")
