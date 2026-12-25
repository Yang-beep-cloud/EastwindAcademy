"""Retarget selected pieces of the CC0 HM08 surface, in native Blender metres."""
from collections import defaultdict
from hashlib import sha256
from math import cos, sin, pi, exp
from mathutils import Vector
from mathutils.bvhtree import BVHTree
import bpy
import numpy as np

SHA = "8e761e6624b8f54536409135d1636da63b32486a90d4897f84e121d144f6fb4c"
def saturate(t):
    return min(1,max(0,t))


def ease(t):
    t=saturate(t)
    return t*t*(3-2*t)


class Anatomy:
    def __init__(self, path, col, materials):
        data = path.read_bytes()
        if sha256(data).hexdigest() != SHA:
            raise ValueError("Unexpected HM08 anatomy reference: " + str(path))
        self.src=path.parent
        self.v,self.groups,self.col,self.mats=[],defaultdict(list),col,materials
        self.uv=[]; self.face_uv={}
        group=None
        for line in data.decode("utf8").splitlines():
            p=line.split()
            if not p: continue
            if p[0]=="v": self.v.append(Vector(tuple(map(float,p[1:4]))))
            elif p[0]=="vt": self.uv.append(tuple(map(float,p[1:3])))
            elif p[0]=="g": group=p[1]
            elif p[0]=="f":
                f=tuple(int(w.split("/")[0])-1 for w in p[1:])
                self.groups[group].append(f)
                if group=="body": self.face_uv[f]=[self.uv[int(w.split("/")[1])-1] for w in p[1:]]
        self.head_faces = [f for f in self.groups["body"] if all(
            self.v[i].y > 5.02 and abs(self.v[i].x) < 2.2 for i in f)]
        self.bvh = BVHTree.FromPolygons(self.v, self.head_faces)

    def joint(self, name):
        ids = {i for f in self.groups["joint-"+name] for i in f}
        return sum((self.v[i] for i in ids), Vector()) / len(ids)

    @staticmethod
    def pos(p):
        # Head in metres. Keep the original eyelid rim, philtrum and nose;
        # only ease the jaw and temple width and raise both mouth corners.
        x,y,z=p
        cheek=exp(-((y-6.62)/.43)**2)*ease((z-.6)/.55)
        x*=1-.033*cheek
        y+=.019*cheek*exp(-((abs(x)-.21)/.092)**2-((y-6.597)/.1)**2)
        return Vector((x*.100,-(z-.397)*.097,1.675+(y-8.491)*.098))

    def uv_surface(self,obj,uvs,material,source,name,alpha=False):
        layer=obj.data.uv_layers.new(name="HM08UV")
        for poly,coords in zip(obj.data.polygons,uvs):
            for loop,coord in zip(poly.loop_indices,coords):
                layer.data[loop].uv=coord
        im=bpy.data.images.load(str(self.src/source))
        im.name=name; im.pack()
        mat=self.mats[material]
        nodes=mat.node_tree
        bsdf=nodes.nodes["Principled BSDF"]
        tex=nodes.nodes.new("ShaderNodeTexImage"); tex.image=im
        nodes.links.new(tex.outputs["Color"],bsdf.inputs["Base Color"])
        bsdf.inputs["Roughness"].default_value=.58 if not alpha else .67
        bsdf.inputs["Specular IOR Level"].default_value=.26
        if alpha:
            nodes.links.new(tex.outputs["Alpha"],bsdf.inputs["Alpha"])
            mat.surface_render_method='DITHERED'
            mat.alpha_threshold=.37
    def mesh(self, name, parent, origin, vertices, faces, materials, indices=None):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata([p-origin for p in vertices], [], faces)
        mesh.update()
        for m in materials:
            mesh.materials.append(self.mats[m])
        for n, face in enumerate(mesh.polygons):
            face.use_smooth = True
            if indices is not None:
                face.material_index = indices[n]
        obj = bpy.data.objects.new(name, mesh)
        self.col.objects.link(obj)
        obj.parent = parent
        return obj

    def extract(self, name, parent, origin, faces, transform, mat, flip=False):
        ids = sorted({i for face in faces for i in face})
        index = {i:n for n,i in enumerate(ids)}
        loops = [tuple(index[i] for i in (reversed(f) if flip else f)) for f in faces]
        return self.mesh(name, parent, origin, [transform(self.v[i]) for i in ids],loops,[mat])

    def front_depth(self, x, y):
        hit = self.bvh.ray_cast(Vector((x,y,3)), Vector((0,0,-1)), 4)[0]
        return hit.z if hit is not None else 1.35

    def head(self, parent, origin):
        def neck_fit(p):
            q=self.pos(p)
            if p.y<6.49:
                center=.011
                radius=((q.x/.041)**2+((q.y-center)/.040)**2)**.5
                t=1-ease((p.y-6.055)/.43)
                t*=1-ease((p.z-.69)/.11)*ease((p.y-5.97)/.17)
                scale=1-t+t/max(1,radius)
                q.x*=scale; q.y=center+(q.y-center)*scale
            return q
        head=self.extract("HM08HeadNeck",parent,origin,self.head_faces,neck_fit,"Complexion")
        self.uv_surface(head,[self.face_uv[f] for f in self.head_faces],"Complexion",
                        "young_lightskinned_male_diffuse3.png","CampusStudentSkin")
        head.shape_key_add(name="Basis")
        blink=head.shape_key_add(name="Blink")
        ids=sorted({i for f in self.head_faces for i in f})
        for out,i in enumerate(ids):
            p=self.v[i]; dx=abs(p.x)-.308; dy=p.y-7.284
            if abs(dx)>.221 or abs(dy)>.23 or p.z<1.27: continue
            # Slide the existing lids over the eyeball, following the spherical
            # surface. The ends at the inner and outer corner remain attached.
            w=max(0,1-(dx/.172)**2)**.65
            h=max(0,1-(abs(dy)/.228)**1.45)
            d=(-.085 if dy>=0 else .027)*w*h
            depth=(max(0,1-(dx/.15)**2-((dy+d)/.145)**2))**.5*.153+1.245
            q=p.copy(); q.y+=d; q.z=max(p.z,depth+.009*w)
            blink.data[out].co+=self.pos(q)-self.pos(p)
        objs=[head]
        self.iris_atlas()
        for side,s in (("L",-1),("R",1)):
            c=self.joint(("r" if s<0 else "l")+"-eye")
            pv,faces,uv=[],[],[]
            steps=36
            for r in range(22):
                theta=.001+(pi-.002)*(r/21)**1.32
                for n in range(steps):
                    a=2*pi*n/steps
                    p=c+Vector((.15*sin(theta)*cos(a),.145*sin(theta)*sin(a),.153*cos(theta)))
                    uv.append((.5+(p.x-c.x+s*.008)/.32,.5+(p.y-c.y-.006)/.32))
                    pv.append(self.pos(p))
                    if r:
                        last=(r-1)*steps+n
                        nxt=(r-1)*steps+(n+1)%steps
                        faces.append((last,last+steps,nxt+steps,nxt))
            eyeball=self.mesh("CorneaIris"+side,parent,origin,pv,faces,["Sclera"])
            layer=eyeball.data.uv_layers.new(name="IrisUV")
            for lp in eyeball.data.loops:
                layer.data[lp.index].uv=uv[lp.vertex_index]
            objs.append(eyeball)
            pv,faces=[],[]
            for n in range(19):
                t=n/18
                x=s*(.128+.394*t)
                y=7.432+.029*sin(pi*t)+.012*t
                half=.003+.031*max(0,sin(pi*t))**.52*(1-.43*t)
                for dy in (-half,half):
                    pv.append(self.pos((x,y+dy,self.front_depth(x,y+dy)+.014)))
                if n:
                    f=(2*n-2,2*n,2*n+1,2*n-1)
                    faces.append(f if s>0 else f[::-1])
            objs.append(self.mesh("TaperedBrow"+side,parent,origin,pv,faces,["Eyebrow"]))
        objs.append(self.hair(parent, origin))
        return objs

    def paint(self, material, name, rgb):
        image=bpy.data.images.new(name,width=rgb.shape[1],height=rgb.shape[0],alpha=False)
        rgba=np.ones((*rgb.shape[:2],4),np.float32)
        rgba[:,:,:3]=np.clip(rgb/255,0,1)
        image.pixels.foreach_set(rgba.ravel())
        image.update()
        image.pack()
        nt=self.mats[material].node_tree
        sampler=nt.nodes.new("ShaderNodeTexImage")
        sampler.image=image
        nt.links.new(sampler.outputs["Color"],nt.nodes["Principled BSDF"].inputs["Base Color"])

    def iris_atlas(self):
        u=(np.arange(256)+.5)/256-.5
        x,y=np.meshgrid(u*.32/.059,u*.32/.059)
        r=np.hypot(x,y)
        rng=np.random.default_rng(263)
        a=np.arctan2(y,x)
        fibres=np.sin(a*75.+r*4.)*5.+np.cos(a*147.+.38*np.cos(r*12.))*4.
        fleck=fibres+rng.normal(0,2.1,r.shape)+np.sin(12.*r)*3.-10.*y
        iris=np.array([87,58,38])+fleck[:,:,None]*[1.,.82,.62]
        iris[r>.87]=[43,34,28]
        iris[r<.43]=[18,14,12]
        iris[r>1]=[217,211,196]
        iris[np.hypot(x+.3,y-.41)<.105]=[244,248,252]
        self.paint("Sclera","HoneyIris",iris)

    def hair(self,parent,origin):
        # Bind each hair vertex to its three HM08 guide vertices, as recorded
        # in the CC0 MakeHuman fitting table, before converting axes.
        path=self.src/"short01"
        uv=[]; faces=[]; uvfaces=[]
        for line in path.with_suffix(".obj").read_text(encoding="utf8").splitlines():
            a=line.split()
            if not a: continue
            if a[0]=="vt": uv.append(tuple(map(float,a[1:3])))
            if a[0]=="f":
                faces.append(tuple(int(s.split("/")[0])-1 for s in a[1:]))
                uvfaces.append([uv[int(s.split("/")[1])-1] for s in a[1:]])
        verts=[]
        rows=path.with_suffix(".mhclo").read_text(encoding="utf8").split("verts 0\n")[-1]
        for row in rows.splitlines():
            a=row.split()
            if len(a)!=9 or not a[0].isdigit(): continue
            anchor=sum((self.v[int(a[k])]*float(a[k+3]) for k in range(3)),Vector())
            verts.append(self.pos(anchor+Vector(tuple(map(float,a[6:])))))
        assert len(verts)>max(max(f) for f in faces)
        crown=max(v.z for v in verts)
        for v in verts:
            v.z+=(1.7-crown)*ease((v.z-1.578)/(crown-1.578))
        crop=self.mesh("CombedCampusCrop",parent,origin,verts,faces,["Hair"])
        self.uv_surface(crop,uvfaces,"Hair","short01_diffuse.png","ShortBlackHair",True)
        return crop

    def hand(self,suffix,sign,parent,origin):
        side="l" if sign>0 else "r"
        w=self.joint(side+"-hand")
        distal=(self.joint(side+"-finger-3-4")-w).normalized()
        raw=self.joint(side+"-finger-2-1")-self.joint(side+"-finger-5-1")
        across=(raw-distal*raw.dot(distal)).normalized()
        normal=distal.cross(across)
        # The thumb points forward; palms rest towards the thighs. Matching
        # handedness preserves the two distinct hands and finger normals.
        def take(p):
            rel=p-w
            return rel.dot(distal)>-.19 and rel.length<2.34 and sign*p.x>3.65
        faces=[f for f in self.groups["body"] if all(take(self.v[i]) for i in f)]
        def transform(p):
            r=p-w
            length=r.dot(distal)*.094
            bend=max(0,min(1,(length-.071)/.09))**1.55
            return origin+Vector((r.dot(normal)*.092-sign*.022*bend,
                                  -r.dot(across)*.093*(1-.16*bend),-length+.009*bend))
        return self.extract("HM08RelaxedHand"+suffix,parent,origin,faces,transform,"Skin",flip=True)
