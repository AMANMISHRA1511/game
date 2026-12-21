"""Offline Blender generator for Stormbound Arena. Uses the CC0 MakeHuman base.
blender -b -t 4 -P tools/generate_fighters.py -- /path/to/base.obj assets/characters [count]
"""
import bpy, sys, math, random, os
from mathutils import Vector
from collections import defaultdict
from math import sin, cos, pi
args=sys.argv[sys.argv.index('--')+1:]
source,out=args[:2]; count=int(args[2]) if len(args)>2 else 6
os.makedirs(out,exist_ok=True)
verts=[]; groups=defaultdict(list); group=''
for line in open(source):
    p=line.split()
    if not p: continue
    if p[0]=='v': verts.append(Vector(tuple(map(float,p[1:4]))))
    elif p[0]=='g': group=p[1]
    elif p[0]=='f': groups[group].append([int(v.split('/')[0])-1 for v in p[1:]])
def center(g):
    ids=set(sum(groups[g],[])); return sum((verts[i] for i in ids),Vector())/len(ids)
def joint(g): return center('joint-'+g)
def srgb(h): return tuple((int(h[i:i+2],16)/255)**2.2 for i in (0,2,4))
PALETTES=[
('9ec7eb','316caa','344252','c8987e','d3e8f1'),
('e36a37','762c23','382b29','ad785f','221c1b'),
('81e7d4','316b78','374752','e2b8a4','cbd7e9'),
('b77df3','3e265d','333240','b99586','332639'),
('ffd264','8b4828','594837','a77a51','d2a252'),
('9fd467','36513a','51483c','936843','392b24')]
for idx in range(count):
    bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete(use_global=False)
    for db in list(bpy.data.meshes):
        if not db.users:bpy.data.meshes.remove(db)
    for db in list(bpy.data.materials):
        if not db.users:bpy.data.materials.remove(db)
    rng=random.Random(941+idx*173)
    accent,cloth,armor,skin,hair=PALETTES[idx%len(PALETTES)]
    bulk=[1.13,1.24,.98,1.02,1.11,1.29][idx%6]
    def prep(p):
        x,y,z=p
        # Broad shoulders, tapered waist, distinct physiques. Keep face and joints anatomical.
        scale=1+(bulk-1)*max(0,min(1,(6.1-y)*1.7))*(.7 if y<.65 else 1)
        return Vector((x*scale*.1,-z*.1*(1+(bulk-1)*.45), (y+8.183)*.1))
    mats=[]
    def mat(name,col,rough=.65,metal=0,emission=0):
        m=bpy.data.materials.new(name); m.diffuse_color=(*srgb(col),1);m.use_nodes=True
        n=m.node_tree.nodes.get('Principled BSDF')
        n.inputs['Base Color'].default_value=m.diffuse_color
        n.inputs['Roughness'].default_value=rough;n.inputs['Metallic'].default_value=metal
        if emission:n.inputs['Emission Color'].default_value=m.diffuse_color;n.inputs['Emission Strength'].default_value=emission
        mats.append(m);return m
    mat('Skin',skin,.66);mat('Armor',armor,.41,.65);mat('Fabric',cloth,.82);mat('Leather','281f20',.75)
    mat('Accent',accent,.29,.4,.13);mat('Hair',hair,.58);mat('Eye white','d7cfca',.34);mat('Iris',accent,.22,.1,.18)
    mat('Dark steel','25262a',.38,.67);mat('Trim','aa9272',.32,.73);mat('Lips','714d45',.67)
    # A 20-bone humanoid armature with standard bone names.
    bspec={}
    def b(name,a,z,parent=None):bspec[name]=(a,z,parent)
    b('Hips',joint('pelvis'),joint('spine-4'))
    b('Spine',joint('spine-4'),joint('spine-2'),'Hips')
    b('Spine1',joint('spine-2'),joint('spine-1'),'Spine')
    b('Spine2',joint('spine-1'),joint('neck'),'Spine1')
    b('Neck',joint('neck'),joint('head'),'Spine2')
    b('Head',joint('head'),Vector((0,8.45,.12)),'Neck')
    for s,side in [('l','Left'),('r','Right')]:
        j=lambda x:joint(s+'-'+x)
        b(side+'Shoulder',joint('spine-1'),j('shoulder'),'Spine2')
        b(side+'Arm',j('shoulder'),j('elbow'),side+'Shoulder')
        b(side+'ForeArm',j('elbow'),j('hand'),side+'Arm')
        b(side+'Hand',j('hand'),j('hand-3'),side+'ForeArm')
        b(side+'UpLeg',j('upper-leg'),j('knee'),'Hips')
        b(side+'Leg',j('knee'),j('ankle'),side+'UpLeg')
        b(side+'Foot',j('ankle'),j('foot-1'),side+'Leg')
    arm=bpy.data.armatures.new('Humanoid'); rig=bpy.data.objects.new('Fighter',arm);bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active=rig;rig.select_set(True);bpy.ops.object.mode_set(mode='EDIT')
    for name,(a,z,parent) in bspec.items():
        bone=arm.edit_bones.new(name);bone.head=prep(a);bone.tail=prep(z)
        if (bone.tail-bone.head).length<.014:bone.tail.z+=.05
        if parent:bone.parent=arm.edit_bones[parent]
    bpy.ops.object.mode_set(mode='OBJECT');rig.select_set(False)
    # One combined mesh: body, costume surfaces, sculpted hair, eyes, accessories.
    vs=[];fs=[];mi=[];weights=[]
    def dist(p,a,z):
        v=z-a;f=max(0,min(1,(p-a).dot(v)/max(.0001,v.length_squared)));return (p-a-v*f).length
    def weight(p):
        x,y,z=p; side='Left' if x>0 else 'Right'
        if y>6.43:return {'Head':1}
        if y>5.68 and abs(x)<1.25:return {'Head':max(0,min(1,(y-5.68)/.75)),'Neck':1-max(0,min(1,(y-5.68)/.75))}
        if y<.45:choices=[side+'UpLeg',side+'Leg',side+'Foot','Hips'] if y>-.75 else [side+'UpLeg',side+'Leg',side+'Foot']
        elif abs(x)>1.64 and (abs(x)>2.1 or y>4.0):choices=[side+'Shoulder',side+'Arm',side+'ForeArm',side+'Hand']+(['Spine2'] if abs(x)<2.05 else [])
        else:choices=['Hips','Spine','Spine1','Spine2','Neck']
        ranks=sorted((dist(p,bspec[k][0],bspec[k][1]),k) for k in choices)[:2]
        ds=[1/(.12+d)**3.7 for d,k in ranks];total=sum(ds)
        return {k:d/total for d,(_,k) in zip(ds,ranks)}
    def add(p,w):vs.append(prep(Vector(p)));weights.append(w);return len(vs)-1
    def face(f,m):fs.append(f);mi.append(m)
    ids=sorted(set(sum(groups['body'],[]))); remap={}
    for i in ids:
        p=verts[i];remap[i]=add(p,weight(p))
    for poly in groups['body']:
        p=sum((verts[i] for i in poly),Vector())/len(poly); x,y,z=p
        # Pants cover the pelvis and legs; gloves and boots blend with bracers.
        m=0
        if y<1.25:m=2 if y>-5.85 else 3
        if y>1.25 and y<5.62 and abs(x)<1.72:
            m=1 if idx%3!=0 else (0 if y>2.6 and abs(x)>.26 else 2)
        if abs(x)>2.75 and y<3.65:m=3 if abs(x)>4.02 else 1
        if y>6.75 and y<6.9 and z>1.17 and abs(x)<.42:m=10
        face([remap[i] for i in poly],m)
    def ellipsoid(c,sz,m,w,rot=0,n=14,rings=8):
        c=Vector(c); start=len(vs)
        for j in range(rings+1):
            t=pi*j/rings
            for i in range(n):
                a=2*pi*i/n; x=sz[0]*sin(t)*cos(a); y=sz[1]*cos(t);z=sz[2]*sin(t)*sin(a)
                p=(c.x+x*cos(rot)-y*sin(rot),c.y+x*sin(rot)+y*cos(rot),c.z+z)
                add(p,w)
        for j in range(rings):
            for i in range(n):face([start+j*n+i,start+j*n+(i+1)%n,start+(j+1)*n+(i+1)%n,start+(j+1)*n+i],m)
    def tube(points,rads,m,w,n=9):
        pts=[Vector(p) for p in points];start=len(vs)
        for j,p in enumerate(pts):
            d=(pts[min(j+1,len(pts)-1)]-pts[max(j-1,0)]).normalized()
            ref=Vector((0,0,1)) if abs(d.z)<.92 else Vector((0,1,0))
            u=d.cross(ref).normalized();v=d.cross(u)
            for i in range(n):
                a=2*pi*i/n;add(p+rads[j]*(cos(a)*u+sin(a)*v),w)
        for j in range(len(pts)-1):
            for i in range(n):face([start+j*n+i,start+j*n+(i+1)%n,start+(j+1)*n+(i+1)%n,start+(j+1)*n+i],m)
    # Eyeballs taken from the CC0 helper centers, with front-facing irises.
    for s in [-1,1]:
        for g in ['helper-l-eye' if s>0 else 'helper-r-eye']:
            if g not in groups:continue
            ids2=set(sum(groups[g],[])); e=sum((verts[i] for i in ids2),Vector())/len(ids2)
            ellipsoid(e,(.143,.143,.143),6,{'Head':1},n=12,rings=8)
            ellipsoid(e+Vector((0,0,.122)),(.075,.075,.027),7,{'Head':1},n=12,rings=7)
        # Sculpted brows, geometric layered shoulder pauldrons and hip plates.
        tube([(s*.19,7.54,1.33),(s*.40,7.61,1.30),(s*.64,7.53,1.16)],[.062,.068,.02],5,{'Head':1})
        side='Left' if s>0 else 'Right'
        ellipsoid((s*1.56,5.24,.12),(.91,.47,.79),1,{side+'Shoulder':.56,side+'Arm':.44},rot=-s*.37)
        ellipsoid((s*1.67,5.49,.23),(.68,.26,.65),8,{side+'Shoulder':.56,side+'Arm':.44},rot=-s*.30)
        tube([(s*.89,5.50,.77),(s*1.42,5.67,.83),(s*1.96,5.30,.71)],[.07,.09,.065],9,{side+'Shoulder':.65,side+'Arm':.35})
        ellipsoid((s*.95,4.23,.72),(.76,.63,.29),1,{'Spine2':1},rot=-s*.24)
        tube([(s*.35,4.69,.83),(s*.87,4.84,.99),(s*1.43,4.46,.77)],[.045,.055,.035],4,{'Spine2':1})
        for j in range(3):
            ellipsoid((s*(.88+.10*j),.73-.25*j,.42),(.54,.24,.24),1,{'Hips':.30,side+'UpLeg':.70},rot=s*.20)
        ellipsoid((s*1.6,-3.67,.59),(.44,.61,.30),8,{side+'Leg':.8,side+'UpLeg':.2})
        tube([(s*1.35,-3.4,.81),(s*1.65,-3.66,.89),(s*1.84,-4.01,.77)],[.045,.06,.035],4,{side+'Leg':.8,side+'UpLeg':.2})
    # Waist belt and clasp.
    ellipsoid((0,1.13,.02),(1.56,.22,.89),3,{'Hips':1},n=24,rings=7)
    ellipsoid((0,1.14,.91),(.31,.26,.12),9,{'Hips':1})
    ellipsoid((0,1.14,1.00),(.14,.16,.06),4,{'Hips':1})
    # Hair scalp + individually shaped, tapered flowing locks. Different silhouette per element.
    ellipsoid((0,7.91,.02),(.91,.64,.91),5,{'Head':1},n=28,rings=15)
    for j in range(48):
        a=2*pi*j/48+rng.uniform(-.13,.13);r=rng.uniform(.50,.83)
        x=r*cos(a);z=r*sin(a)
        y=7.90+rng.uniform(-.12,.27)
        sweep=[.52,.16,.32,-.32,.26,-.25][idx%6]
        length=[1.10,.66,.92,.63,.90,.55][idx%6]*rng.uniform(.72,1.22)
        pts=[(x,y,z), (x*.94+sweep*.25,y+.35,z*.88-.14), (x*.98+sweep*.6,y+length*.78,z*.74-.32),(x*1.20+sweep,y+length,z*.90-.66)]
        rr=rng.uniform(.15,.25)
        tube(pts,[rr,rr*.88,rr*.48,.006],5,{'Head':1},n=8)
    # A swept front fringe, hair side locks and luminous metal brow accent.
    for j in range(10):
        x=(j-4.5)*.146
        tube([(x,8.16,.61),(x+.1,8.15,.93),(x+.25,7.94,1.03),(x+.42,7.72-rng.random()*.20,1.03)],[.135,.13,.075,.006],5,{'Head':1},n=8)
    mesh=bpy.data.meshes.new('Anatomical fighter');mesh.from_pydata(vs,[],fs);mesh.update()
    obj=bpy.data.objects.new('Character',mesh);bpy.context.collection.objects.link(obj)
    for m in mats:obj.data.materials.append(m)
    for poly,m in zip(mesh.polygons,mi):poly.material_index=m;poly.use_smooth=True
    for name in bspec:obj.vertex_groups.new(name=name)
    for i,ws in enumerate(weights):
        for k,v in ws.items():
            if v>.0001:obj.vertex_groups[k].add([i],v,'REPLACE')
    obj.parent=rig;mod=obj.modifiers.new('Skeleton','ARMATURE');mod.object=rig
    # Recalculate winding for custom accessory surfaces.
    bpy.context.view_layer.objects.active=obj;obj.select_set(True);bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT');bpy.ops.mesh.normals_make_consistent(inside=False);bpy.ops.object.mode_set(mode='OBJECT')
    rig.select_set(True)
    path=os.path.join(out,'hero_%d.glb'%idx)
    bpy.ops.export_scene.gltf(filepath=path,export_format='GLB',use_selection=True,export_animations=False,export_yup=True)
    print('Generated',path,'vertices',len(vs),'faces',len(fs),flush=True)
