"""Blender 5.3: puts the car together and lays out its paint. blender -b -P asm.py -- <lite|hi> <out.glb> [<preview.blend>]
Game form: metres, +x forward, +y up, the centre of mass at 0 (CarSetup.CARS.f1)."""
import bpy,bmesh,sys,os,numpy as np
from math import *
from mathutils import Matrix,Vector
from mathutils.kdtree import KDTree
HERE=os.path.dirname(os.path.abspath(__file__));sys.path.insert(0,HERE);import parts as PT,layout as LY
a=sys.argv[sys.argv.index('--')+1:];HI=a[0]=='hi';OUT=a[1];WORK=os.path.join(HERE,'..','work')
LENGTH,NOSE=260.,-7.;SHIFT=-LENGTH*NOSE/100
HUB_F,HUB_R=30.5,32.3;KING_F,KING_R=66.,62.                       # wheel heights; where the hubs turn, each side
MID_F,MID_R=79.,75.6                                              # the middles of the tyres
bpy.ops.wm.read_factory_settings(use_empty=True);S=bpy.context.scene
M={}
def mat(n,c,rough,metal=0.):
    m=bpy.data.materials.new(n);b=m.node_tree.nodes['Principled BSDF'];b.inputs['Base Color'].default_value=(*c,1);b.inputs['Roughness'].default_value=rough;b.inputs['Metallic'].default_value=metal;m.diffuse_color=(*c,1);m.use_backface_culling=True;M[n]=m
mat('Paint',(1,1,1),.3);M['Paint'].name='F1Livery';mat('Underside',(.014,.014,.0155),.62);mat('Clip',(.16,.05,.3),.32,.85);mat('Bolt',(.55,.56,.58),.28,1.)
mat('Foam',(.028,.028,.03),.96);mat('Rim',(.34,.35,.37),.45,.25);mat('Barrel',(.12,.122,.13),.55,.3);mat('Dark',(.012,.012,.013),.8)
if len(a)>3: # a livery to look at
    im=bpy.data.images.load(os.path.abspath(a[3]));t=M['Paint'].node_tree;q=t.nodes.new('ShaderNodeTexImage');q.image=im;t.links.new(q.outputs[0],t.nodes['Principled BSDF'].inputs['Base Color'])
def mesh(name,v,f,m):
    me=bpy.data.meshes.new(name);me.from_pydata([tuple(map(float,p)) for p in v],[],[tuple(int(i) for i in q) for q in f]);me.materials.append(M[m]);o=bpy.data.objects.new(name,me);S.collection.objects.link(o);return o
def active(o):
    for x in S.collection.objects: x.select_set(False)
    o.select_set(True);bpy.context.view_layer.objects.active=o
def modify(o,kind,**k):
    active(o);d=o.modifiers.new('m',kind)
    for n,v in k.items(): setattr(d,n,v)
    bpy.ops.object.modifier_apply(modifier=d.name)
# ---------------------------------------------------------------- the shell
D=np.load(os.path.join(WORK,'shell.npz'));V,T,N,I=D['v'],D['t'],D['n'],D['i'];kd=KDTree(len(V))
for i,p in enumerate(V): kd.insert(p,i)
kd.balance()
def halve(o,tris):
    """half of it made simpler, then mirrored"""
    modify(o,'DECIMATE',ratio=tris/len(o.data.polygons),use_collapse_triangulate=True);b=bmesh.new();b.from_mesh(o.data)
    for v in b.verts:
        if abs(v.co.y)<.6 and v.is_boundary: v.co.y=0
    g=bmesh.ops.duplicate(b,geom=[*b.verts,*b.edges,*b.faces])['geom'];fs=[q for q in g if isinstance(q,bmesh.types.BMFace)]
    for v in g:
        if isinstance(v,bmesh.types.BMVert): v.co.y=-v.co.y
    bmesh.ops.reverse_faces(b,faces=fs);bmesh.ops.remove_doubles(b,verts=[v for v in b.verts if v.co.y==0],dist=.001);b.to_mesh(o.data);b.free();return o
def shell(tris,name,paint=True):
    o=mesh(name,V,T,'Paint');o.data.materials.append(M['Underside']);o.data.polygons.foreach_set('material_index',(I[T].mean(1)>.5).astype('i4'))
    b=bmesh.new();b.from_mesh(o.data);bmesh.ops.remove_doubles(b,verts=b.verts,dist=.02);bmesh.ops.dissolve_degenerate(b,edges=b.edges,dist=.02)
    g=b.verts.layers.deform.verify()
    bmesh.ops.bisect_plane(b,geom=[*b.verts,*b.edges,*b.faces],dist=.01,plane_co=(0,0,0),plane_no=(0,1,0),clear_inner=True);b.to_mesh(o.data);b.free();return halve(o,tris/2)
body=shell(34000 if HI else 8000,'shell')
def smooth_from(o,sign=1):
    me=o.data;me.shade_smooth();ns=[]
    for l in me.loops:
        p=me.vertices[l.vertex_index].co;f=None;c=[kd.find(p)];n=Vector(N[c[0][1]]);ns.append(tuple((n*sign).normalized()))
    return ns
def lining():
    """the same skin again, a little inside and facing in: it can't poke through"""
    me=body.data.copy();o=bpy.data.objects.new('inner',me);S.collection.objects.link(o)
    if not HI:
        b=bmesh.new();b.from_mesh(me);bmesh.ops.bisect_plane(b,geom=[*b.verts,*b.edges,*b.faces],dist=.001,plane_co=(0,0,0),plane_no=(0,1,0),clear_inner=True);b.to_mesh(me);b.free();halve(o,1500)
    for v in me.vertices: v.co=v.co-Vector(N[kd.find(v.co)[1]])*(.9 if HI else 1.4)
    b=bmesh.new();b.from_mesh(me);bmesh.ops.reverse_faces(b,faces=b.faces);bmesh.ops.delete(b,geom=[f for f in b.faces if f.material_index==1],context='FACES')
    b.to_mesh(me);b.free();me.polygons.foreach_set('material_index',np.ones(len(me.polygons),'i4'));return o
inner=lining()
def panels(o,labels):
    """each face on to its panel"""
    me=o.data;uv=me.uv_layers.get('UVMap') or me.uv_layers.new(name='UVMap')
    for p,l in zip(me.polygons,labels):
        for k in p.loop_indices: q=me.vertices[me.loops[k].vertex_index].co;u,v=LY.uv(l,*q);uv.data[k].uv=(u,1-v)
me=body.data;nb=[[] for _ in me.polygons];ed={}
for p in me.polygons:
    for e in p.edge_keys: ed.setdefault(e,[]).append(p.index)
for q in ed.values():
    if len(q)==2: nb[q[0]].append(q[1]);nb[q[1]].append(q[0])
def lab(n,c,front=.7): s={'top':abs(n.z)*1.04,'left' if c.y>0 else 'right':n.y*(1 if c.y>0 else -1),'front':n.x*front};return max(s,key=s.get)
L=[lab(sum((Vector(N[kd.find(me.vertices[v].co)[1]]) for v in p.vertices),Vector()).normalized(),p.center) for p in me.polygons]
def vote(): return [max(set(w:=[L[i],*[L[k] for k in nb[i]]]),key=lambda t:(w.count(t),t==L[i])) for i in range(len(L))]
for _ in range(8): L=vote()
for _ in range(4):                                                # small islands join what's round them
    seen=[0]*len(L)
    for i in range(len(L)):
        if seen[i]: continue
        q=[i];seen[i]=1;rim=[]
        for j in q:
            for k in nb[j]:
                if L[k]==L[i]:
                    if not seen[k]: seen[k]=1;q.append(k)
                else: rim.append(L[k])
        if rim and sum(me.polygons[j].area for j in q)<90:
            t=max(set(rim),key=rim.count)
            for j in q: L[j]=t
for _ in range(3): L=vote()
panels(body,L);body_n=smooth_from(body);inner_n=smooth_from(inner,-1)
# ---------------------------------------------------------------- everything else
objs=[(body,body_n),(inner,inner_n)]
for name,p in PT.make(HI).items():
    o=mesh(name,p['v'],p['f'],p['mat']);me=o.data;b=bmesh.new();b.from_mesh(me);bmesh.ops.remove_doubles(b,verts=b.verts,dist=.001);bmesh.ops.triangulate(b,faces=b.faces)
    if name in('helmet','steerwheel') or name.startswith('post'): bmesh.ops.recalc_face_normals(b,faces=b.faces)
    b.to_mesh(me);b.free();me.shade_smooth();me.set_sharp_from_angle(angle=radians(p['smooth']))
    if p['panel']=='helmet':
        def hl(n): s={'htop':n.z*.85,'hleft':n.y,'hright':-n.y,'hfront':n.x*1.15,'hback':-n.x*1.0};return max(s,key=s.get)
        panels(o,[hl(q.normal) for q in me.polygons])
    elif p['panel']: panels(o,[p['panel']]*len(me.polygons))
    objs.append((o,None))
def tri(o): o.data.calc_loop_triangles();return len(o.data.loop_triangles)
def frame():
    """a plain floor, arms and axle, for when the full chassis isn't shown"""
    from parts import plate,rnd
    v,f=[],[]
    def put(w,g): o=len(v);v.extend(w);f.extend(tuple(i+o for i in q) for q in g)
    def slab(pts,z0,z1):
        n=len(pts);A=sum(pts[i-1][0]*pts[i][1]-pts[i][0]*pts[i-1][1] for i in range(n));pts=pts if A>0 else pts[::-1]
        put([(x,y,z1) for x,y in pts]+[(x,y,z0) for x,y in pts],[tuple(range(n)),tuple(range(2*n-1,n-1,-1))]+[(i,i+n,(i+1)%n+n,(i+1)%n) for i in range(n)])
    def bar(p,q,r,n=6):
        p,q=Vector(p),Vector(q);d=(q-p).normalized();u=d.orthogonal().normalized();w=d.cross(u);put([tuple(e+r*(u*cos(2*pi*i/n)+w*sin(2*pi*i/n))) for e in(p,q) for i in range(n)],[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)]+[tuple(range(n))[::-1],tuple(range(n,2*n))])
    half=[(206,14),(170,15),(150,13),(112,13),(84,20),(62,36),(40,54),(14,64),(-90,66),(-92,34),(-152,34)];slab(half+[(x,-y) for x,y in half[::-1]],4.2,7)
    slab([(110,11),(-20,11),(-20,-11),(110,-11)],7,30)
    slab([(-40,34),(-96,34),(-96,-34),(-40,-34)],7,40);slab([(-98,30),(-150,33),(-150,-33),(-98,-30)],14,20);slab([(-146,36),(-152,36),(-152,-36),(-146,-36)],10,42)
    bar((-130,-66,HUB_R),(-130,66,HUB_R),3.2,8);bar((-108,-24,30),(-108,22,30),16,10);bar((-130,30,HUB_R),(-130,37,HUB_R),13,14);slab([(-150,14),(-166,8),(-166,-8),(-150,-14)],38,44)
    for s in(1,-1):
        g=lambda p:[(x,s*y) for x,y in p]
        slab(g([(112,14),(150,14),(137,40),(135,68),(127,68),(124,40)]),12,15);slab(g([(92,14),(104,14),(130,60),(124,62)]),12,15)
        w=[(148,14,41),(134,66,37),(118,66,37),(100,14,41)];w=[(x,s*y,z) for x,y,z in w];o=[(x,y,z-5) for x,y,z in w];put(w+o,[(0,1,2,3) if s<0 else (3,2,1,0),(7,6,5,4) if s<0 else (4,5,6,7)]+[((i+1)%4,i,i+4,(i+1)%4+4) if s<0 else (i,(i+1)%4,(i+1)%4+4,i+4) for i in range(4)])
        bar((104,s*10,28),(112,s*64,27),1.8,5);slab(g([(137,60),(123,60),(123,70),(137,70)]),14,40)
    slab([(150,12),(112,12),(112,-12),(150,-12)],12,44)
    o=mesh('Frame',v,f,'Underside');o.data.shade_smooth();o.data.set_sharp_from_angle(angle=radians(35));return o
floor=frame()
def join(name,os_):
    """one mesh; shell normals kept"""
    ns=[];
    for o,n in os_: ns+=n if n is not None else [tuple(c.vector) for c in o.data.corner_normals]
    v,f,mi,uvs,mats=[],[],[],[],[]
    for o,_ in os_:
        me=o.data;k=len(v);v+=[tuple(p.co) for p in me.vertices];uv=me.uv_layers.get('UVMap')
        for p in me.polygons:
            f.append([k+i for i in p.vertices]);mt=me.materials[p.material_index]
            if mt not in mats: mats.append(mt)
            mi.append(mats.index(mt));uvs+=[tuple(uv.data[j].uv) if uv else (0,0) for j in p.loop_indices]
    me=bpy.data.meshes.new(name);me.from_pydata(v,[],f)
    for m in mats: me.materials.append(m)
    me.polygons.foreach_set('material_index',mi);u=me.uv_layers.new(name='UVMap');u.data.foreach_set('uv',np.array(uvs,'f4').ravel());me.shade_smooth();me.normals_split_custom_set(ns);o=bpy.data.objects.new(name,me);S.collection.objects.link(o)
    for q,_ in os_: bpy.data.objects.remove(q)
    return o
car=join('Body',objs+([] if HI else [(floor,None)]))
if HI: car2=floor;floor.name='Floor'
W=[]
for nm,R,half,rim,dish,off in(('Wheel',HUB_F,16.,21.4,7.,MID_F-KING_F),('WheelRear',HUB_R,19.4,21.9,15.,MID_R-KING_R)):
    os_=[]
    for k,p in PT.wheel(R,half,rim,dish,HI).items():
        o=mesh(nm+k,p['v']+[0,0,off],p['f'],p['mat']);b=bmesh.new();b.from_mesh(o.data);bmesh.ops.remove_doubles(b,verts=b.verts,dist=.001);bmesh.ops.triangulate(b,faces=b.faces)
        b.to_mesh(o.data);b.free();o.data.transform(Matrix(((1,0,0,0),(0,0,-1,0),(0,1,0,0),(0,0,0,1))));o.data.shade_smooth();o.data.set_sharp_from_angle(angle=radians(p['smooth']));os_.append((o,None))
    W.append(join(nm,os_))
PLACES=(('WheelFR',130,-KING_F,HUB_F),('WheelFL',130,KING_F,HUB_F),('WheelRR',-130,-KING_R,HUB_R),('WheelRL',-130,KING_R,HUB_R))
print('TRIS body',tri(car),'wheels',[tri(w) for w in W],'floor',tri(floor) if HI else '')
if len(a)>2 and a[2]!='-':
    for n,x,y,z in PLACES:
        o=bpy.data.objects.new('see'+n,W[0 if x>0 else 1].data);S.collection.objects.link(o);o.location=(x,y,z);o.rotation_euler=(0,0,pi if y>0 else 0)
    keep=[(w,w.location.copy()) for w in W]
    for w in W: w.location=(0,0,-9000)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(a[2]))
    for w,l in keep: w.location=l
    for o in list(S.collection.objects):
        if o.name.startswith('see'): bpy.data.objects.remove(o)
MM=Matrix.Scale(.001,4)
for o in [car]+([floor] if HI else []): o.data.transform(MM@Matrix.Translation((SHIFT,0,0)))
for w in W: w.data.transform(MM)
for n,x,y,z in PLACES: o=bpy.data.objects.new(n,None);S.collection.objects.link(o);o.location=((x+SHIFT)/1000,y/1000,z/1000)
if len(a)>3: M['Paint'].node_tree.links.clear()
if OUT!='-': bpy.ops.export_scene.gltf(filepath=os.path.abspath(OUT),export_format='GLB',export_yup=True,export_apply=False,export_animations=False,export_image_format='NONE',export_tangents=False)
