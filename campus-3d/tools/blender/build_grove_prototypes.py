"""Editable metre-high canopy prototypes for the runtime campus tree inventory.

Blender coordinates are Z-up. Each exported tree has an identity transform with
its trunk on (0,0,0). The source file arranges the models in a contact sheet
after export. In-game transforms come exclusively from the campus inventory.
"""
from pathlib import Path
from math import sin, cos, tau, pi, sqrt
import json
import random
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).parent))
import build_d201 as lib

SRC = lib.ROOT / "art/blender/grove_prototypes/grove.blend"
DST = lib.ROOT / "assets/grove_prototypes/grove.glb"
REPORT = DST.with_name("build_report.json")
UP = Vector((0, 0, 1))
O = Vector((0, 0, 0))
GOLDEN = 2.39996323

# Shadow, underside, lower foliage, middle, sun, pale edge, highlights.
# In particular, the blue-green understorey and coral blossoms hold their
# colours when the player looks up through an avenue from below.
PALETTE = {
    "cherry":       "93455f b96378 d88592 ed9ea7 f9b7bc ffdbd6 fff0df",
    "cherry_green": "476554 618155 849b52 a5b659 b8cc6a d6dc85 f8e8a8",
    "plane":        "284e4c 386c59 548351 759d4f 97b94a b9d064 d6e78b",
    "broadleaf":    "284f4d 386752 4b8156 61974f 86ac53 afc95c d4de8e",
    "conifer":      "214442 315f59 3b765f 558c68 6fa26b 8db272 c3d783",
    "columnar":     "335a4e 44724e 5a8850 769b50 9bb75c b7ce6a dadf88",
    "flowering":    "80536e ab6b85 c987a0 dca1b2 efb9c5 f3d0cb ffead3",
    "palm":         "30574b 48764a 64884c 84a155 9db65b becd73 dae591",
    "golden":       "906147 ac7842 c68f42 e2a746 f6c65c f8d87a ffe6a0",
}
BARK = {
    "cherry":"4d3d46 694b4a 87625a a57968 cca180",
    "plane":"655846 897959 a59977 beb58d e2d7a4",
    "palm":"59463d 806047 a0835e b59c73 d8b77a",
    "broadleaf":"4e413f 675144 826752 998363 ba9a73",
}
LEVELS = ("near", "mid", "far")


def radial(angle, length=1, z=0):
    return Vector((cos(angle)*length, sin(angle)*length, z))


def palette(text):
    return [Vector(tuple(lib.linear(int(word[i:i+2], 16)/255) for i in (0,2,4)))
            for word in text.split()]


def color(colors, value):
    v = max(0, min(len(colors)-1.000001, value))
    return colors[int(v)].lerp(colors[int(v)+1], v-int(v))


class Tree:
    def __init__(self, kind, lod, seed):
        self.kind, self.lod = kind, lod
        self.leaf = palette(PALETTE[kind])
        self.bloom = kind in ("cherry", "flowering")
        self.plane = kind == "plane"
        self.bark = palette(BARK.get("cherry" if kind.startswith("cherry") else kind,
                                     BARK["broadleaf"]))
        # Structural random numbers must not depend on leaf detail or LOD.
        self.form = random.Random(seed)
        self.paint = random.Random(seed+90)
        self.brush = random.Random(seed+211)
        self.verts, self.colors, self.faces = [], [], []

    def vertex(self, point, rgb):
        self.verts.append(point.copy())
        self.colors.append(rgb)
        return len(self.verts)-1

    def loop(self, low, high):
        for i in range(len(low)):
            self.faces.append((low[i-1], low[i], high[i], high[i-1]))

    def wood(self, line, widths, stem=False):
        """Continuous taper and twisted wood grain; curved collars at forks."""
        rng=self.paint
        n=((12,7,5) if stem else (6,4,3))[self.lod]
        basis=Vector((1,.21,0))
        rings=[]
        streaks=[rng.uniform(-.31,.29) for _ in range(n)]
        for j,(p,w) in enumerate(zip(line,widths)):
            axis=(line[min(j+1,len(line)-1)]-line[max(0,j-1)]).normalized()
            if stem and not j:
                axis=UP
            if abs(basis.dot(axis))>.96:
                basis=axis.orthogonal().normalized()
            normal=axis.cross(basis).normalized()
            basis=normal.cross(axis).normalized()
            ring=[]
            for i in range(n):
                a=tau*i/n+.04*sin(j*.91)
                side=cos(a)*basis+sin(a)*normal
                pos=p+side*w*(1+streaks[i]*.17)
                light=1.21+side.x*.54-side.y*.43+streaks[i]+.26*sin(j*.94+i)
                if self.plane:
                    light+=.43
                if stem and j==0:
                    light-=.47
                ring.append(self.vertex(pos,color(self.bark,light)))
            if j:
                self.loop(rings[-1],ring)
            rings.append(ring)
        self.faces.append(tuple(rings[-1]))
        if not stem or self.lod:
            return
        # Small split strips on one trunk segment, always conforming to the bark.
        for k in range(67 if self.plane else 42):
            j=rng.randrange(1,len(rings)-1)
            i=rng.randrange(n)
            lo,hi=rings[j-1],rings[j]
            a,b,c,d=[self.verts[ix] for ix in (lo[i-1],lo[i],hi[i],hi[i-1])]
            normal=(b-a).cross(d-a).normalized()
            plane=self.plane
            shade=rng.choice([.44,2.5,3.25,3.9] if plane else [.25,2.42])
            y=rng.uniform(.18,.82)
            w=rng.uniform(.15,.47)
            h=rng.uniform(.11,.28) if plane else rng.uniform(.008,.038)
            if self.kind=="palm":
                h=.09
            facet=[]
            for x,dy in [(-1,-.06),(-.52,-.83),(.16,-1),(.84,-.46),
                         (1,.45),(.21,.9),(-.65,.58)]:
                point=a.lerp(b,.5+x*w).lerp(d.lerp(c,.5+x*w),max(0,min(1,y+h*dy)))
                facet.append(self.vertex(point+normal*.00066,color(self.bark,shade+dy*.24)))
            self.faces.append(tuple(facet))

    def trunk(self, line, w):
        self.wood(line,[w*(1.35 if not j else 1-j*.56/(len(line)-1))
                        for j in range(len(line))],True)
        if self.lod:
            return
        for i in range(6):
            a=i*GOLDEN+.33
            # Root flares lie entirely above the registered ground plane.
            p1=line[0].lerp(line[1],.88)+radial(a,.42*w)
            p2=radial(a,1.18*w,.58*w)
            p3=radial(a,self.paint.uniform(1.83,2.82)*w,.09*w)
            self.wood([p1,p2,p3],[.36*w,.45*w,.086*w])

    def cluster(self, center, radius, azimuth, brightness, satellite=False):
        """Irregular scalloped cushion with gradient-painted folds and shaded pockets."""
        rng=self.paint
        rx,ry,rz=radius
        n=(8 if satellite else 11,6,5)[self.lod]
        rows=([(-.71,.54),(-.34,.85),(.06,.96),(.56,.74),(.84,.44)],
              [(-.51,.70),(.09,1),(.63,.68)],[(.02,1)])[self.lod]
        if satellite and not self.lod:
            rows=[(-.57,.68),(.09,1),(.68,.65)]
        if satellite and self.lod==1:
            rows=[(-.32,.84),(.43,.80)]
        rows_out=[]
        vals=[rng.uniform(.74,1.14) for _ in range(n)]
        for j,(high,width) in enumerate(rows):
            row=[]
            for i in range(n):
                a=azimuth+(i+(j%2)*.33)*tau/n
                h=high+rng.uniform(-.174,.174)
                span=width*vals[i]*rng.uniform(.9,1.07)
                q=center+Vector((cos(a)*rx*span,sin(a)*ry*span,h*rz))
                tone=brightness+h*1.32+.36*cos(a+.95)+rng.uniform(-.95,.75)
                row.append(self.vertex(q,color(self.leaf,tone)))
            if j:
                self.loop(rows_out[-1],row)
            rows_out.append(row)
        bottom=self.vertex(center-UP*rz,color(self.leaf,brightness-1.6))
        top=self.vertex(center+UP*rz,color(self.leaf,brightness+1.45))
        for i in range(n):
            self.faces.append((bottom,rows_out[0][i],rows_out[0][i-1]))
            self.faces.append((top,rows_out[-1][i-1],rows_out[-1][i]))
        if self.lod==2 or (self.lod and satellite):
            return
        # Tiny overlapping leaf fans catch light along the crown and its underside.
        count=(10 if satellite else 32) if not self.lod else 6
        for k in range(count):
            a=azimuth+k*GOLDEN+rng.uniform(-.31,.31)
            h=rng.uniform(-.99,.93)
            span=sqrt(1-h*h)
            d=Vector((rx*cos(a)*span,ry*sin(a)*span,rz*h))
            p=center+d*.85
            size=(rx+ry)*rng.uniform(.084,.143)
            tone=brightness+.98*h+.42*cos(a+.95)+rng.uniform(-.43,1.57)
            self.spray(p,a,size,tone,h)
        if self.lod:
            return
        # Layer smaller painted silhouettes over the larger interior folds.
        # Include downward-facing sprays for paths under high crossing boughs.
        samples=14 if satellite else 38
        for k in range(samples):
            h=(k+.35)/samples*2-1
            a=azimuth+k*GOLDEN+self.brush.uniform(-.21,.21)
            d=radial(a,sqrt(1-h*h),h)
            p=center+Vector((d.x*rx,d.y*ry,d.z*rz))*.915
            tone=brightness+.78*h+.48*cos(a+.95)+self.brush.uniform(-.73,1.44)
            self.dapple(p,d,rx*self.brush.uniform(.125,.224),tone,k)

    def dapple(self, p, normal, size, tone, index):
        rng=self.brush
        right=normal.orthogonal().normalized()
        up=normal.cross(right)
        angle=rng.uniform(0,tau)
        if self.bloom and index%3==0:
            # Five scallops, with a deeper heart and ivory brush marks on
            # the edges of the most exposed blossoms.
            center=self.vertex(p-normal*size*.51,color(self.leaf,tone-.68))
            ring=[]
            for j in range(15):
                a=angle+j*tau/15
                q=p+(right*cos(a)+up*sin(a))*size*(.55 if j%3==0 else .86)
                ring.append(self.vertex(q,color(self.leaf,tone+(.52 if j%3==0 else 1.82))))
            for j in range(15):
                self.faces.append((center,ring[j-1],ring[j]))
            return
        # Two or three sharp leaf tips growing out of a single painted shadow.
        origin=p-normal*size*.49
        for j in range(2 if self.bloom else 3):
            a=angle+(j-1)*1.24
            long=right*cos(a)+up*sin(a)
            side=normal.cross(long)
            leaf=long*size*rng.uniform(1.10,1.69)+normal*size*rng.uniform(.14,.72)
            half=side*size*(.63 if self.bloom else .38)
            shade=tone+(.66 if j==1 else -.09)
            shape=[(origin,shade-.79),(p+leaf*.46-half,shade-.26),
                   (p+leaf,shade+.77),(p+leaf*.6+half,shade+.21)]
            self.faces.append(tuple(self.vertex(q,color(self.leaf,c)) for q,c in shape))

    def spray(self,p,a,size,tone,h=0):
        rng=self.paint
        for k in range(2 if self.lod else 4):
            angle=a+(k-1)*.85+rng.uniform(-.21,.21)
            length=size*rng.uniform(.72,1.37)
            d=radial(angle,length,length*(h*.82+rng.uniform(-.62,.41)))
            side=radial(angle+pi/2,length*(.46 if self.bloom else .35))
            if k%2:
                side.z+=.22*length
            light=tone+rng.uniform(-.36,.64)
            if self.lod:
                shape=[(p,light-.52),(p+d*.64-side,light),(p+d*1.21,light+.74),(p+d*.66+side,light)]
            elif self.bloom:
                # Stylized rosette with a pale rim, shaded centre and a nick.
                shape=[(p,light-.84),(p+d*.48-side,light+.09),(p+d*.92-side*.73,light+.92),
                       (p+d*.83,light+.44),(p+d*.98+side*.57,light+1.08),(p+d*.45+side,light+.17)]
            else:
                shape=[(p,light-.64),(p+d*.42-side,light),(p+d*.83-side*.53,light+.44),
                       (p+d*1.27-UP*length*.11,light+.9),(p+d*.53+side*.83,light+.34)]
            self.faces.append(tuple(self.vertex(q,color(self.leaf,c)) for q,c in shape))

    def deciduous(self):
        rng=self.form
        cherry=self.kind.startswith("cherry") or self.kind=="flowering"
        narrow=self.kind=="columnar"
        wide=self.kind.startswith("cherry")
        r0=.027 if wide else .024 if self.plane or narrow else .031
        base=.307 if wide else .341 if self.plane else .285 if narrow else .328
        drift=.021 if cherry else .013
        line=[O,Vector((-.003,.003,.068)),Vector((drift*.45,.009,base*.61)),
              Vector((drift,.003,base)),Vector((drift*.31,-.014,base+.118)),
              Vector((-.016,-.012,base+.206)),Vector((.003,-.015,.663)),
              Vector((.03,.006,.802))]
        self.trunk(line if self.lod!=2 else [O,line[3],line[5]],r0)
        spin=rng.random()*tau
        crowns=[]
        for j in range(10 if narrow else 8):
            arm=spin+j*GOLDEN+rng.uniform(-.24,.24)
            low=j<4
            u=j/(9 if narrow else 7)
            at=line[3+j//3].lerp(line[4+j//3],(j%3)*.30)
            length=(.104 if narrow else .405 if wide else .31 if self.plane else .227)
            length*=rng.uniform(.83,1.12)*(1-.40*u**2)
            height=(.425+.43*u if narrow else .527+.307*u if cherry else .574+.252*u)
            height+=rng.uniform(-.031,.036)
            p=radial(arm,length,height)
            control=at.lerp(p,.32)+radial(arm+pi/2,rng.uniform(-.04,.04),.024 if self.plane else -.012)
            elbow=at.lerp(p,.67)+radial(arm+pi/2,rng.uniform(-.036,.036),-.031)
            if self.lod==0:
                self.wood([at,at.lerp(control,.48)+UP*.009,control,
                           control.lerp(elbow,.38)-UP*.006,elbow,p],
                          [r0*.54,r0*.45,r0*.39,r0*.29,r0*.22,r0*.073])
            elif self.lod==1 or low:
                self.wood([at,elbow,p] if self.lod==1 else [at,p],
                          [r0*.53,r0*.26,r0*.09] if self.lod==1 else [r0*.52,r0*.13])
            radius=(.095 if narrow else .178 if wide else .166 if self.plane else .143)
            radius*=rng.uniform(.88,1.10)
            depth=radius*(.635 if cherry else 1.4 if narrow else .94)
            brightness=(2.00 if not self.bloom else 2.39)+u*1.12+rng.uniform(-.29,.34)
            crowns.append((p,(radius,radius*.94,depth),arm,brightness))
            if self.lod==2:
                continue
            for k in range(3 if not self.lod else 2):
                side=1 if j%2 else -1
                tilt=(1.58 if k==0 else -1.58 if k==1 else 3.39)*side
                tip=p+radial(arm+tilt,radius*(1.02 if k!=2 else .90),
                             depth*(.32 if k==1 else -.298 if k==0 else -.58))
                sprout=elbow.lerp(tip,.63)+radial(arm-.6,.023,-.016)
                if not self.lod:
                    self.wood([elbow,sprout,tip],[r0*.236,r0*.13,r0*.044])
                r=radius*(.65 if k!=2 else .52)
                self.cluster(tip,(r,r*.91,r*.73),arm+tilt,brightness+.23*(k-1),True)
                if not self.lod:
                    # Fine outer twigs with small downward sprays visible from the street.
                    for sign in (-1,1):
                        end=tip+radial(arm+sign*.73,r*.75,-r*(.86 if sign<0 else 1.08))
                        fork=sprout.lerp(end,.61)+radial(arm+1.34*sign,r*.11,r*.20)
                        self.wood([sprout,fork,end],[r0*.089,r0*.053,r0*.013])
                        self.spray(fork,arm+tilt,r*.20,brightness+.34,-.33)
                        self.spray(end,arm+tilt,r*.224,brightness+.69,-.53)
                        if cherry:
                            for n in range(3):
                                d=radial(arm+tilt+n*GOLDEN,.83,-.56)
                                self.dapple(end+d*r*.132,d,r*.118,brightness+.84,n)
        top_rad=.113 if narrow else .167 if wide else .161
        crowns.append((Vector((.026,.013,.866)),(top_rad,top_rad*.91,.136),spin,3.70))
        if not narrow:
            crowns.append((Vector((.0,-.018,.728)),(.192,.18,.176),spin,2.64))
        for p,radius,arm,brightness in crowns:
            self.cluster(p,radius,arm,brightness)

    def conifer(self):
        self.trunk([O,UP*.11,UP*.29,UP*.46,UP*.68,UP*.91],.023)
        for j in range(7):
            base=.255+.103*j
            radius=.218-.024*j
            spin=GOLDEN*j
            for i in range(7 if self.lod==0 else 5):
                a=spin+i*tau/(7 if not self.lod else 5)
                p=radial(a,radius*(1+.12*sin(i*2.3+j)),base-.059)
                origin=UP*(base+.041)
                if self.lod==2:
                    break
                elbow=origin.lerp(p,.56)-UP*.013
                if not self.lod:
                    self.wood([origin,elbow,p],[.009,.005,.001])
                for k in range(6 if not self.lod else 2):
                    pos=origin.lerp(p,k/(7 if not self.lod else 2))
                    self.spray(pos,a,radius*(.36 if not self.lod else .58),1.34+j*.33+k*.17,-.68)
            self.cluster(UP*(base+.028),(radius*.87,radius*.87,.115),spin,1.9+.24*j)

    def palm(self):
        line=[radial(.6,.041*(i/10)**2,.769*i/10) for i in range(11)]
        self.trunk(line if not self.lod else line[::2],.019)
        for j in range(14):
            a=j*GOLDEN
            radius=.184+.149*j/13
            tip=.158-.283*j/13
            def path(t):
                return line[-1]+radial(a,radius*t,(.174+.048*cos(j))*(4*t-4*t*t)+t*tip)
            n=(11,6,3)[self.lod]
            if not self.lod:
                self.wood([path(k/5) for k in range(6)],[.007,.006,.005,.004,.003,.001])
            for sign in (-1,1):
                for i in range(n):
                    t=i/n; s=(i+1)/n
                    width=.048*sin(pi*(.085+.895*t))**.65
                    side=radial(a+sign*pi/2,width,-width*.79)+radial(a,.024)
                    tone=3.64-1.86*j/13+.67*sin(i*1.7)
                    self.faces.append(tuple(self.vertex(p,color(self.leaf,l)) for p,l in
                        [(path(t),tone+.1),(path(s),tone+.7),(path(s)+side*.82,tone+.6),
                         (path(t)+side,tone-.55)]))

    def finish(self, mat, collection):
        name=self.kind+"_"+LEVELS[self.lod]
        if self.kind in ("conifer","palm"):
            getattr(self,self.kind)()
        else:
            self.deciduous()
        scale=1/max(p.z for p in self.verts)
        for p in self.verts:
            p.z=max(0,p.z)*scale
        mesh=bpy.data.meshes.new(name)
        mesh.from_pydata(self.verts,[],self.faces)
        mesh.validate(verbose=False)
        mesh.update()
        mesh.materials.append(mat)
        for poly in mesh.polygons:
            poly.use_smooth=True
        layer=mesh.color_attributes.new(name="Paint",type="FLOAT_COLOR",domain="POINT")
        for v,tint in zip(layer.data,self.colors):
            v.color=(*tint,1)
        mesh.color_attributes.active_color=layer
        obj=bpy.data.objects.new(name,mesh)
        obj["species"]=self.kind
        obj["detail"]=LEVELS[self.lod]
        collection.objects.link(obj)
        return obj


def main():
    lib.protect_hand_edits(REPORT,[SRC,DST])
    SRC.parent.mkdir(parents=True,exist_ok=True)
    DST.parent.mkdir(parents=True,exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene=bpy.context.scene
    scene.unit_settings.system="METRIC"
    mat=lib.material("GrovePaint","#ffffff")
    mat.use_backface_culling=False
    nodes=mat.node_tree.nodes
    tint=nodes.new("ShaderNodeVertexColor")
    tint.layer_name="Paint"
    mat.node_tree.links.new(tint.outputs["Color"],nodes["Principled BSDF"].inputs["Base Color"])
    objs=[]
    record={}
    collections=[lib.collection("Trees_"+lod) for lod in LEVELS]
    for idx,kind in enumerate(PALETTE):
        for level,col in enumerate(collections):
            tree=Tree(kind,level,2881+idx*79)
            ob=tree.finish(mat,col)
            objs.append(ob)
            record[ob.name]={"vertices":len(ob.data.vertices),"triangles":len(ob.data.loop_triangles),
                             "height_m":round(max(v.co.z for v in ob.data.vertices),4),
                             "radius_m":round(max(v.co.xy.length for v in ob.data.vertices),4)}
            assert record[ob.name]["height_m"]==1 and min(v.co.z for v in ob.data.vertices)==0
    lib.export(objs,DST)
    # Keep all exports identity-transformed; separate rows in the artist's file.
    for i,ob in enumerate(objs):
        ob.location=((i//3-4)*1.36,(i%3)*1.66,0)
    scene["notes"]="Trees are 1 m tall. Reset object locations to zero for GLB export. The game applies canopy height and orientation."
    for area in bpy.context.screen.areas:
        if area.type=="VIEW_3D":
            viewport=area.spaces.active
            viewport.shading.color_type="VERTEX"
            viewport.shading.light="FLAT"
            viewport.region_3d.view_perspective="ORTHO"
            viewport.region_3d.view_distance=10
            viewport.region_3d.view_location=(0,1.66,.50)
            viewport.region_3d.view_rotation=Vector((0,1,-.63)).to_track_quat("-Z","Y")
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(SRC))
    REPORT.write_text(json.dumps({"generated_sources":lib.source_hashes([SRC,DST]),
                                  "levels":list(LEVELS),"species":list(PALETTE),
                                  "meshes":record},indent=2),encoding="utf-8")
    print("GROVE",len(objs),"prototypes",[(key,val["triangles"]) for key,val in record.items()])


if __name__=="__main__":
    main()
