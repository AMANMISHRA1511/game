"""Create high-detail original champion meshes from CC0 MakeHuman source data.
Usage: blender -b -t 4 -P tools/generate_champions.py -- base.obj quality_assets assets/characters
Requires CC0 male.target, muscle.target, weights.json from makehumancommunity/makehuman.
"""
import bpy, sys, math, random, json, os, re
from mathutils import Vector, Quaternion
from collections import defaultdict
from math import sin,cos,pi
args=sys.argv[sys.argv.index('--')+1:];source,src,out=args[:3]
os.makedirs(out,exist_ok=True)
base=[];uvs=[];groups=defaultdict(list);group=''
for line in open(source):
    p=line.split()
    if not p:continue
    if p[0]=='v':base.append(Vector(tuple(map(float,p[1:4]))))
    elif p[0]=='vt':uvs.append(tuple(map(float,p[1:3])))
    elif p[0]=='g':group=p[1]
    elif p[0]=='f':
        groups[group].append([(int(t.split('/')[0])-1,int(t.split('/')[1])-1) for t in p[1:]])
def target(path):
    d={}
    for line in open(path):
        a=line.split()
        if len(a)==4 and a[0].isdigit():d[int(a[0])]=Vector(tuple(map(float,a[1:])))
    return d
male=target(os.path.join(src,'male.target'));muscle=target(os.path.join(src,'muscle.target'))
extra_morphs=[]
for f,amp in [('torso-muscle-pectoral-incr.target',.87),('torso-muscle-dorsi-incr.target',.76),('torso-vshape-incr.target',.46),('l-upperarm-muscle-incr.target',.85),('r-upperarm-muscle-incr.target',.85),('l-lowerarm-muscle-incr.target',.64),('r-lowerarm-muscle-incr.target',.64),('l-upperarm-shoulder-muscle-incr.target',.60),('r-upperarm-shoulder-muscle-incr.target',.60)]:
    path=os.path.join(src,f)
    if os.path.isfile(path):extra_morphs.append((target(path),amp))
weights_data=json.load(open(os.path.join(src,'weights.json')))['weights']
body_ids=sorted(set(v for f in groups['body'] for v,uv in f))
def srgb(h):return tuple((int(h[i:i+2],16)/255)**2.2 for i in (0,2,4))
def mix(a,b,t):return a*(1-t)+b*t
palette=[('58b4ef','131e29','202629','a9734f','a8aaa8','b69a69'),('f54b31','3d2020','272729','925b3b','25201b','957247')]
for idx in range(2):
    bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
    for d in list(bpy.data.meshes):
        if not d.users:bpy.data.meshes.remove(d)
    for d in list(bpy.data.materials):
        if not d.users:bpy.data.materials.remove(d)
    rng=random.Random(9339+idx*331);acc,cloth,armor,skin,hair,trim=palette[idx]
    verts=[p.copy()+male.get(i,Vector())+muscle.get(i,Vector())*(.87+idx*.10) for i,p in enumerate(base)]
    for morph,amp in extra_morphs:
        for i,delta in morph.items():verts[i]+=delta*amp
    def center(g):
        ids=set(v for f in groups[g] for v,_ in f);return sum((verts[i] for i in ids),Vector())/len(ids)
    def joint(g):return center('joint-'+g)
    def prep(p):return Vector((p.x*.1*(1.05 if idx==1 else 1),-p.z*.1,(p.y+8.20)*.1))
    mats=[]
    def mat(name,hexcol,rough,metal=0,emit=0):
        m=bpy.data.materials.new(name);m.diffuse_color=(*srgb(hexcol),1);m.use_nodes=True
        n=m.node_tree.nodes.get('Principled BSDF');n.inputs['Base Color'].default_value=m.diffuse_color;n.inputs['Roughness'].default_value=rough;n.inputs['Metallic'].default_value=metal
        if emit:n.inputs['Emission Color'].default_value=m.diffuse_color;n.inputs['Emission Strength'].default_value=emit
        mats.append(m);return len(mats)-1
    SKIN=mat('Skin',skin,.59);CLOTH=mat('Fabric',cloth,.85);LEATHER=mat('Leather','292421',.77);ARMOR=mat('Armor',armor,.35,.78);TRIM=mat('Trim',trim,.37,.71);GLOW=mat('Element',acc,.34,.15,.24)
    DARK=mat('DarkSteel','161719',.41,.72);LIP=mat('Lip','85564a',.67);WHITE=mat('EyeWhite','dfd1c1',.28);IRIS=mat('Iris',acc,.24);PUPIL=mat('Pupil','151718',.25)
    haircols=[hair,('c0b5a2' if idx==0 else '30221c'),('ece3d1' if idx==0 else '49342b'),('8f969a' if idx==0 else '15110f')]
    HM=[mat('Hair%d'%i,c,.59) for i,c in enumerate(haircols)]
    # Standard skeleton with detailed fingers. Original skinning is derived from CC0 weights.
    bspec={}
    def b(n,a,z,parent=None):bspec[n]=(a,z,parent)
    b('Hips',joint('pelvis'),joint('spine-4'))
    b('Spine',joint('spine-4'),joint('spine-2'),'Hips')
    b('Spine1',joint('spine-2'),joint('spine-1'),'Spine')
    b('Spine2',joint('spine-1'),joint('neck'),'Spine1')
    b('Neck',joint('neck'),joint('head'),'Spine2')
    b('Head',joint('head'),Vector((0,9.34,.35)),'Neck')
    for side,s in [('Left','l'),('Right','r')]:
        j=lambda x:joint(s+'-'+x)
        b(side+'Shoulder',joint('spine-1'),j('shoulder'),'Spine2')
        b(side+'Arm',j('shoulder'),j('elbow'),side+'Shoulder')
        b(side+'ForeArm',j('elbow'),j('hand'),side+'Arm')
        b(side+'Hand',j('hand'),j('hand-3'),side+'ForeArm')
        for i in range(1,6):
            for k in range(1,4):
                n=side+'Finger%d%d'%(i,k);par=side+'Hand' if k==1 else side+'Finger%d%d'%(i,k-1)
                b(n,j('finger-%d-%d'%(i,k)),j('finger-%d-%d'%(i,k+1)),par)
        b(side+'UpLeg',j('upper-leg'),j('knee'),'Hips')
        b(side+'Leg',j('knee'),j('ankle'),side+'UpLeg')
        b(side+'Foot',j('ankle'),j('foot-1'),side+'Leg')
    arm=bpy.data.armatures.new('ChampionSkeleton');rig=bpy.data.objects.new('Champion',arm);bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active=rig;rig.select_set(True);bpy.ops.object.mode_set(mode='EDIT')
    for n,(a,z,par) in bspec.items():
        bone=arm.edit_bones.new(n);bone.head=prep(a);bone.tail=prep(z)
        if (bone.tail-bone.head).length<.008:bone.tail.z+=.025
        if par:bone.parent=arm.edit_bones[par]
    bpy.ops.object.mode_set(mode='OBJECT');rig.select_set(False)
    def mapbone(n):
        side='Left' if n.endswith('.L') else 'Right';base=n.split('.')[0]
        if base.startswith('finger'):
            v=re.match(r'finger(\d)-(\d)',base)
            if v:return side+'Finger'+v[1]+v[2]
        for prefix,dest in [('upperarm','Arm'),('lowerarm','ForeArm'),('clavicle','Shoulder'),('shoulder','Shoulder'),('wrist','Hand'),('metacarpal','Hand'),('upperleg','UpLeg'),('lowerleg','Leg'),('foot','Foot'),('toe','Foot')]:
            if base.startswith(prefix):return side+dest
        if base in ('root','pelvis'):return 'Hips'
        if base.startswith('spine'):
            return {'spine01':'Spine','spine02':'Spine1','spine03':'Spine2','spine04':'Spine2','spine05':'Spine2'}.get(base,'Spine2')
        if base.startswith('breast'):return 'Spine2'
        if base.startswith('neck'):return 'Neck'
        return 'Head'
    allweights=defaultdict(lambda:defaultdict(float))
    for n,rows in weights_data.items():
        bn=mapbone(n)
        for i,w in rows:
            if bn in bspec:allweights[i][bn]+=w
    def weights(i):
        p=verts[i]
        if p.y>7.1:return {'Head':1.0}
        d=allweights[i]
        if not d:return {'Hips':1}
        rows=sorted(d.items(),key=lambda a:-a[1])[:4];total=sum(w for _,w in rows)
        return {n:w/total for n,w in rows}
    vs=[];fs=[];mi=[];ws=[];uvfaces=[];colors=[]
    def add(p,w,color=(1,1,1,1)):
        vs.append(prep(Vector(p)));ws.append(w);colors.append(color);return len(vs)-1
    def face(ids,m,uv=None):
        fs.append(ids);mi.append(m);uvfaces.append(uv)
    def body_color(p):
        # Skin tone variation highlights realistic cheek/lip/nose/knuckle and muscle form.
        x,y,z=p;v=.93+.06*sin(x*3+y*4.2+z*2)+.033*cos(y*9.2+x*12.2)
        blush=max(0,1-abs(y-8.00)*3)*max(0,min(1,z-.8))*max(0,1-abs(abs(x)-.30)*3)
        return (max(.62,v+.055*blush),max(.56,v-.08*blush),max(.50,v-.10*blush),1)
    def legcenter(p):
        side='l' if p.x>0 else 'r'
        seq=[joint(side+'-upper-leg'),joint(side+'-knee'),joint(side+'-ankle')]
        a,b=(seq[0],seq[1]) if p.y>=seq[1].y else (seq[1],seq[2])
        return a.lerp(b, max(0,min(1,(p.y-a.y)/(b.y-a.y))))
    remap={}
    for i in body_ids:
        p=verts[i].copy()
        # Expand fitted trousers around the underlying anatomy; boots gain volume.
        if p.y<1.50:
            c=legcenter(p);fade=max(0,min(1,(1.50-p.y)*1.4));f=1+(0.24+.078*sin(p.y*6.4+abs(p.x)*8+p.z*4))*fade
            p.x=c.x+(p.x-c.x)*f;p.z=c.z+(p.z-c.z)*f
        remap[i]=add(p,weights(i),body_color(p))
    for poly in groups['body']:
        p=sum((verts[i] for i,_ in poly),Vector())/len(poly);x,y,z=p; m=SKIN
        if y<1.58:m=CLOTH if y>-5.62 else LEATHER
        if abs(x)>3.52 and y<3.85:m=LEATHER if y<3.22 else SKIN
        # Preserve exposed chest, with two asymmetric original armored costume designs.
        if idx==1 and 1.58<y<5.2 and abs(x)<1.30 and z<-.18:m=CLOTH
        if y>7.67 and y<7.79 and z>1.49 and abs(x)<.20:m=LIP
        face([remap[i] for i,_ in poly],m,[uvs[u] for _,u in poly])
    def ellipsoid(c,sz,m,w,n=20,rings=12,rot=0):
        c=Vector(c);start=len(vs)
        for j in range(rings+1):
            t=pi*j/rings
            for i in range(n):
                a=2*pi*i/n;x=sz[0]*sin(t)*cos(a);y=sz[1]*cos(t);z=sz[2]*sin(t)*sin(a)
                add((c.x+x*cos(rot)-y*sin(rot),c.y+x*sin(rot)+y*cos(rot),c.z+z),w,(.90+.09*cos(a*3),.93,.91,1))
        for j in range(rings):
            for i in range(n):
                h=(i+1)%n;face([start+j*n+i,start+j*n+h,start+(j+1)*n+h,start+(j+1)*n+i],m,[(i/n,j/rings),((i+1)/n,j/rings),((i+1)/n,(j+1)/rings),(i/n,(j+1)/rings)])
    def tube(points,rads,m,w,n=12,oval=1.0):
        pts=[Vector(p) for p in points];start=len(vs);u=None
        for j,p in enumerate(pts):
            d=(pts[min(j+1,len(pts)-1)]-pts[max(j-1,0)]).normalized()
            ref=Vector((0,0,1)) if abs(d.z)<.92 else Vector((0,1,0));u=d.cross(ref).normalized();v=d.cross(u)
            for i in range(n):
                a=2*pi*i/n;add(p+rads[j]*(cos(a)*u+sin(a)*v*oval),w,(.84+.13*(.5+.5*cos(a*3)),.89,.87,1))
        for j in range(len(pts)-1):
            for i in range(n):
                h=(i+1)%n;face([start+j*n+i,start+j*n+h,start+(j+1)*n+h,start+(j+1)*n+i],m,[(i/n,j/(len(pts)-1)),((i+1)/n,j/(len(pts)-1)),((i+1)/n,(j+1)/(len(pts)-1)),(i/n,(j+1)/(len(pts)-1))])
    def band(a,z,radius,width,m,w,n=20):
        a=Vector(a);z=Vector(z);d=(z-a).normalized();u=d.cross(Vector((0,0,1))).normalized();v=d.cross(u);start=len(vs)
        for k,(ds,s) in enumerate([(-width/2,.92),(-width*.31,1),(width*.31,1),(width/2,.93)]):
            p=a+d*ds
            for i in range(n):
                q=2*pi*i/n;add(p+radius*s*(u*cos(q)+v*sin(q)),w)
        for j in range(3):
            for i in range(n):face([start+j*n+i,start+j*n+(i+1)%n,start+(j+1)*n+(i+1)%n,start+(j+1)*n+i],m)
    # Real eyes and detailed brows using morphed anatomical joint centers.
    for s,sgn,side in [('l',1,'Left'),('r',-1,'Right')]:
        e=center('helper-'+s+'-eye');ellipsoid(e,(.151,.151,.151),WHITE,{'Head':1},n=18,rings=10)
        ellipsoid(e+Vector((0,0,.135)),(.052,.054,.015),IRIS,{'Head':1},n=14,rings=8)
        ellipsoid(e+Vector((0,0,.154)),(.026,.028,.007),PUPIL,{'Head':1},n=12,rings=6)
        tube([(sgn*.145,e.y+.19,e.z+.12),(sgn*.32,e.y+.24,e.z+.115),(sgn*.55,e.y+.16,e.z-.035)],[.044,.048,.012],HM[3],{'Head':1},n=8)
        shoulder=joint(s+'-shoulder');elbow=joint(s+'-elbow');hand=joint(s+'-hand')
        # Asymmetrical, articulated layered shoulder armor and gauntlet wraps.
        if (idx==0 and s=='r') or (idx==1 and s=='l'):
            for j in range(3):
                c=shoulder.lerp(elbow,.02+j*.135)
                ellipsoid(c+Vector((sgn*.12,.26,0)),(1.03-.12*j,.47,.85-.08*j),ARMOR,{side+'Shoulder':.24,side+'Arm':.76},rot=-sgn*.48)
                tube([(c.x-sgn*.42,c.y+.48,c.z+.42),(c.x+sgn*.04,c.y+.48,c.z+.72),(c.x+sgn*.55,c.y+.13,c.z+.45)],[.046,.057,.035],TRIM,{side+'Arm':.85,side+'Shoulder':.15})
        # Layered vambrace tapers to wrist, with rivets and color accent seams.
        for j in range(7):
            c=elbow.lerp(hand,.18+j*.108);r=.48-.024*j
            band(c,hand,r,.16,LEATHER if j%3 else ARMOR,{side+'ForeArm':1})
        for j in [1,4,6]:
            c=elbow.lerp(hand,.18+j*.108);band(c,hand,.495-.024*j,.045,TRIM,{side+'ForeArm':1})
        c=elbow.lerp(hand,.54);ellipsoid(c+Vector((sgn*.21,.14,.30)),(.21,.47,.20),DARK,{side+'ForeArm':1},rot=-sgn*.55)
        # Boots, layered shin armor and knee pads.
        knee=joint(s+'-knee');ankle=joint(s+'-ankle')
        for j in range(4):
            c=knee.lerp(ankle,.28+j*.16);ellipsoid(c+Vector((0,0,.40)),(.43-.045*j,.48,.18),ARMOR,{side+'Leg':1})
        ellipsoid(knee+Vector((0,.01,.43)),(.49,.55,.30),DARK,{side+'Leg':.72,side+'UpLeg':.28})
        tube([knee+Vector((-.34,.19,.61)),knee+Vector((0,.36,.72)),knee+Vector((.34,.19,.61))],[.045,.065,.045],TRIM,{side+'Leg':.72,side+'UpLeg':.28})
        # Reinforced boot cuff and sole edge.
        for j in [0,.18]:
            c=ankle+Vector((0,1.18+j,0));band(c,ankle,.52,.13,ARMOR,{side+'Leg':1})
    # Wrap belt with segmented portions, actual buckle, hanging cloth panels with folds and edging.
    pelvis=joint('pelvis');waist=pelvis.y+.25
    def belt_ring(y,rx,rz,h,m):
        a=len(vs);n=44
        for dy,scale in [(-h/2,.96),(-h*.34,1),(h*.34,1),(h/2,.97)]:
            for i in range(n):
                q=2*pi*i/n;add((rx*scale*cos(q),y+dy,.29+pelvis.z+rz*scale*sin(q)),{'Hips':1})
        for j in range(3):
            for i in range(n):face([a+j*n+i,a+j*n+(i+1)%n,a+(j+1)*n+(i+1)%n,a+(j+1)*n+i],m)
    belt_ring(waist,1.83,1.15,.43,LEATHER);belt_ring(waist+.20,1.84,1.17,.075,TRIM);belt_ring(waist-.20,1.84,1.17,.067,TRIM)
    ellipsoid((0,waist,1.51),(.45,.31,.14),ARMOR,{'Hips':1});ellipsoid((0,waist,1.645),(.25,.20,.05),TRIM,{'Hips':1});ellipsoid((0,waist,1.70),(.13,.13,.035),GLOW,{'Hips':1})
    for s,sgn,side in [('l',1,'Left'),('r',-1,'Right')]:
        for part in range(3):
            a=len(vs);n=8;rows=11;length=2.94+(.56 if part==1 else 0)
            for j in range(rows):
                t=j/(rows-1);width=(.77-.18*t)*(1-.5*max(0,t-.84)/.16)
                for k in range(n):
                    u=k/(n-1);x=sgn*(.61+part*.38+.48*t)+(u-.5)*width
                    y=waist-.09-length*t+.14*sin(u*pi)*t
                    z=(1.47 if part<2 else -1.0)+.15*sin(u*pi*3+t*2+part)+.14*t
                    add((x,y,z),{'Hips':1-t*.72,side+'UpLeg':t*.72},(.82+.14*sin(u*pi*2+t*7),.83,.81,1))
            for j in range(rows-1):
                for k in range(n-1):
                    face([a+j*n+k,a+j*n+k+1,a+(j+1)*n+k+1,a+(j+1)*n+k],TRIM if k==0 or k==n-2 else CLOTH,[(k/(n-1),j/(rows-1)),((k+1)/(n-1),j/(rows-1)),((k+1)/(n-1),(j+1)/(rows-1)),(k/(n-1),(j+1)/(rows-1))])
    # Hair covers the skull, with layered, sweeping locks and hundreds of sculpted strands.
    # Ornate diagonal chest harness and back harness (independent original designs).
    sign=-1 if idx==0 else 1
    for k in range(2):
        points=[(sign*1.94,5.83,.41),(sign*1.52,5.29,1.25),(sign*.76,4.53,1.57),(-sign*.12,3.76,1.48),(-sign*1.03,2.45,1.48),(-sign*1.46,waist,1.20)]
        if k:points=[(x,y,z-.08) for x,y,z in points]
        # A wide ribbon with a bevel and ornate edge.
        start=len(vs)
        for j,(x,y,z) in enumerate(points):
            w={'Spine2':1} if j<2 else {'Spine1':1} if j<4 else {'Hips':.6,'Spine':.4}
            for j2 in range(5):
                t=j2/4-.5;add((x+t*.32,y+t*.16,z+.02*sin(pi*j2/4)),w)
        for j in range(len(points)-1):
            for k2 in range(4):
                face([start+j*5+k2,start+j*5+k2+1,start+(j+1)*5+k2+1,start+(j+1)*5+k2],TRIM if k2 in [0,3] else LEATHER)
    head=joint('head');top=max(verts[i].y for i in body_ids);e=center('helper-l-eye')
    hc=Vector((0,top-.70,.44))
    ellipsoid(hc,(.93,.73,.99),HM[0],{'Head':1},n=34,rings=18)
    for j in range(100):
        angle=2*pi*j/100+rng.uniform(-.12,.12);x=cos(angle);z=sin(angle)
        r=rng.uniform(.55,.89);start=Vector((x*r,top-.43+rng.uniform(-.15,.28),.44+z*r))
        if z<-.26:start.y-=.30
        length=rng.uniform(.74,1.30) if idx==0 else rng.uniform(.44,.95)
        sweep=.70 if idx==0 else -.28
        points=[start,start+Vector((sweep*.25+x*.02,.28,-.12)),start+Vector((sweep*.72+x*.12,length*.61,-.35)),start+Vector((sweep+x*.18,length,-.63))]
        rr=rng.uniform(.12,.20)
        tube(points,[rr,rr*.87,rr*.51,.006],HM[rng.choices(range(4),[5,3,2,2])[0]],{'Head':1},n=8,oval=.72)
    # Individual forelocks swept diagonally off the forehead.
    for j in range(23):
        x=(j-11)*.068;sweep=.48 if idx==0 else -.36
        points=[(x,top-.04,.70),(x+sweep*.25,top+.03,1.0),(x+sweep*.6,top-.19,1.13),(x+sweep,top-.49-rng.random()*.22,1.16)]
        rr=rng.uniform(.06,.105);tube(points,[rr,rr*.93,rr*.55,.003],HM[j%4],{'Head':1},n=8,oval=.69)
    for sign in [-1,1]:
        for j in range(12):
            t=j/11;z=.70-.85*t;start=(sign*(.31+.35*t),top-.06-.28*t,z)
            pts=[start,(sign*(.65+.16*t),top-.09-.25*t,z+.10),(sign*(.92+.04*t),top-.40-.36*t,z+.14),(sign*(.85+.13*t),top-.87-.37*t,z+.14)]
            tube(pts,[.18,.18,.105,.006],HM[j%4],{'Head':1},n=10,oval=.73)
    # A subtle sculpted dark beard and sideburns for the ember champion.
    # A dark brow band on the storm champion, and sideburns on ember.
    if idx==0:
        a=len(vs);n=36
        for y in [e.y+.34,e.y+.57]:
            for i in range(n):
                q=2*pi*i/n;add((.86*cos(q),y,.47+1.00*sin(q)),{'Head':1})
        for i in range(n):face([a+i,a+(i+1)%n,a+n+(i+1)%n,a+n+i],LEATHER)
        ellipsoid((0,e.y+.465,1.51),(.23,.13,.055),TRIM,{'Head':1},n=14,rings=7)
    else:
        for sign in [-1,1]:
            for j in range(5):
                tube([(sign*(.71+.02*j),e.y+.13,.63-.09*j),(sign*(.73+.02*j),e.y-.21,.74-.09*j),(sign*(.60+.02*j),e.y-.49,.81-.09*j)],[.064,.058,.009],HM[0],{'Head':1},n=8)
    mesh=bpy.data.meshes.new('Anatomy and Battle Costume');mesh.from_pydata(vs,[],fs);mesh.update();obj=bpy.data.objects.new('ChampionMesh',mesh);bpy.context.collection.objects.link(obj)
    for m in mats:mesh.materials.append(m)
    uv=mesh.uv_layers.new(name='UVMap');col=mesh.color_attributes.new(name='SurfaceTint',type='FLOAT_COLOR',domain='POINT')
    for i,cl in enumerate(colors):col.data[i].color=cl
    for poly,m,uvp in zip(mesh.polygons,mi,uvfaces):
        poly.material_index=m;poly.use_smooth=True
        for k,l in enumerate(poly.loop_indices):
            p=vs[mesh.loops[l].vertex_index];uv.data[l].uv=uvp[k] if uvp else (p.x*2.5+.5,p.z*2.5)
    for n in bspec:obj.vertex_groups.new(name=n)
    for i,w in enumerate(ws):
        for n,v in w.items():
            if v>.00001:obj.vertex_groups[n].add([i],v,'REPLACE')
    obj.parent=rig;mod=obj.modifiers.new('ChampionSkin','ARMATURE');mod.object=rig
    bpy.context.view_layer.objects.active=obj;obj.select_set(True);bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT');bpy.ops.mesh.normals_make_consistent(inside=False);bpy.ops.object.mode_set(mode='OBJECT')
    # Curl fingers into neutral fight fists, with the real weighted fingers retained in the rig.
    for side,s,sign in [('Left','l',1),('Right','r',-1)]:
        w0=prep(joint(s+'-hand'));p2=prep(joint(s+'-finger-2-1'));p5=prep(joint(s+'-finger-5-1'));d=((p2+p5)*.5-w0).normalized();normal=(p2-p5).cross(d).normalized()
        if normal.x*sign>0:normal=-normal
        for i in range(2,6):
            for k in range(1,4):
                name=side+'Finger%d%d'%(i,k);pb=rig.pose.bones[name];bone=arm.bones[name];direction=(bone.tail_local-bone.head_local).normalized();axis=direction.cross(normal).normalized();local=bone.matrix_local.to_3x3().inverted()@axis;pb.rotation_mode='QUATERNION';pb.rotation_quaternion=Quaternion(local,[.96,1.22,.76][k-1])
        for k in range(1,4):
            pb=rig.pose.bones[side+'Finger1%d'%k];bone=pb.bone;direction=(bone.tail_local-bone.head_local).normalized();axis=direction.cross(normal).normalized();pb.rotation_mode='QUATERNION';pb.rotation_quaternion=Quaternion(bone.matrix_local.to_3x3().inverted()@axis,.32)
    bpy.context.view_layer.update()
    # Bake closed-hand shape and corresponding rest rig; animation then starts from a believable fist.
    bpy.context.view_layer.objects.active=obj;bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.context.view_layer.objects.active=rig;rig.select_set(True);bpy.ops.object.mode_set(mode='POSE');bpy.ops.pose.armature_apply(selected=False);bpy.ops.object.mode_set(mode='OBJECT')
    mod=obj.modifiers.new('ChampionSkin','ARMATURE');mod.object=rig
    bpy.context.view_layer.objects.active=obj;obj.select_set(True);rig.select_set(True)
    path=os.path.join(out,'hero_%d.glb'%idx)
    bpy.ops.export_scene.gltf(filepath=path,export_format='GLB',use_selection=True,export_animations=False,export_yup=True)
    print('CHAMPION',idx,'vertices',len(vs),'faces',len(fs),'bones',len(bspec),'size',os.path.getsize(path),flush=True)
