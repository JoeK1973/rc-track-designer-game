"""Blender 5.3: puts the car together and lays out its paint. BODY=<name> blender -b -P asm.py -- <lite|hi> <out.glb> [<preview.blend>]
Game form: metres, +x forward, +y up, the centre of mass at 0 (CarSetup.CARS.tour5)."""
import bpy,bmesh,sys,os,numpy as np
from math import *
from mathutils import Matrix,Vector
from mathutils.kdtree import KDTree
HERE=os.path.dirname(os.path.abspath(__file__));sys.path.insert(0,HERE);import parts as PT,layout as LY
from regions import regions,KEY,D as BD
a=sys.argv[sys.argv.index('--')+1:];HI=a[0]=='hi';OUT=a[1];WORK=os.path.join(HERE,'..','work')
LENGTH,NOSE=530.,-2.;SHIFT=-LENGTH*NOSE/100
HUB_F,HUB_R=63.5,63.5;KING_F,KING_R=134.,134.                       # wheel heights; where the hubs turn, each side
MID_F,MID_R=167.,167.                                              # the middles of the tyres
bpy.ops.wm.read_factory_settings(use_empty=True);S=bpy.context.scene
M={}
def mat(n,c,rough,metal=0.):
    m=bpy.data.materials.new(n);b=m.node_tree.nodes['Principled BSDF'];b.inputs['Base Color'].default_value=(*c,1);b.inputs['Roughness'].default_value=rough;b.inputs['Metallic'].default_value=metal;m.diffuse_color=(*c,1);m.use_backface_culling=True;M[n]=m
mat('Paint',(1,1,1),.3);M['Paint'].name='Tour5Livery';mat('Underside',(.014,.014,.0155),.62);mat('Clip',(.014,.014,.0155),.5);mat('Nut',(.5,.03,.02),.3,.85);mat('Bolt',(.55,.56,.58),.28,1.)
mat('Rubber',(.02,.02,.021),.85);mat('Rim',(.82,.8,.77),.42);mat('Glass',(.012,.014,.017),.06);mat('Dark',(.012,.012,.013),.8)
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
D=np.load(os.path.join(WORK,f'shell_{KEY}.npz'));V,T,N=D['v'],D['t'],D['n'];kd=KDTree(len(V))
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
def tidy(o):
    b=bmesh.new();b.from_mesh(o.data);bmesh.ops.remove_doubles(b,verts=b.verts,dist=.05);bmesh.ops.dissolve_degenerate(b,edges=b.edges,dist=.05);b.to_mesh(o.data);b.free()
def openings(o,fine):
    """the windows and holes, cut into the simplified skin along clean lines"""
    b=bmesh.new();b.from_mesh(o.data);bmesh.ops.bisect_plane(b,geom=[*b.verts,*b.edges,*b.faces],dist=.01,plane_co=(0,0,0),plane_no=(0,1,0),clear_inner=True);b.to_mesh(o.data)
    def values(k): P=np.array([v.co[:] for v in b.verts]).reshape(-1,3);b.verts.index_update();return regions(*P.T,D['ex'],D['ey'])[k]
    lay=b.faces.layers.int.new('kind')
    for k in(0,1):
        for _ in range(7):                                # finer where a line crosses
            bmesh.ops.triangulate(b,faces=b.faces);g=values(k);es=set()
            for f in b.faces:
                w=[g[v.index] for v in f.verts]
                if min(w)<0<max(w):
                    e=max(f.edges,key=lambda e:e.calc_length())
                    if e.calc_length()>fine: es.add(e)
            if not es: break
            bmesh.ops.subdivide_edges(b,edges=list(es),cuts=1)
        bmesh.ops.triangulate(b,faces=b.faces);g=values(k);G={v:float(g[v.index]) for v in b.verts}
        for v in b.verts:                                  # (a corner very near the line goes on it)
            if abs(G[v])<fine*.08: G[v]=0.
        cut=[e for e in b.edges if G[e.verts[0]]*G[e.verts[1]]<0]
        for e in cut:
            u,w=e.verts;t=G[u]/(G[u]-G[w]);n=bmesh.utils.edge_split(e,u,t)[1];G[n]=0.
        for f in list(b.faces):
            on=[v for v in f.verts if G[v]==0.]
            if len(on)>=2 and min(G[v] for v in f.verts)<0<max(G[v] for v in f.verts):
                try: bmesh.utils.face_split(f,on[0],on[1])
                except ValueError: pass
        for f in b.faces:
            if sum(G[v] for v in f.verts)<0: f[lay]={0:1,2:2,1:3}[k]
    bmesh.ops.triangulate(b,faces=b.faces)
    if HI: bmesh.ops.delete(b,geom=[f for f in b.faces if f[lay]==3],context='FACES')
    for f in b.faces:
        n=f.normal;f.material_index=2 if f[lay]==1 else 1 if f[lay]==3 or (n.z<-.6 and (not BD.get('measured') or f.calc_center_median().z<(20 if KEY=='sport' else 30))) else 0
    for v in b.verts:
        if abs(v.co.y)<.6 and v.is_boundary: v.co.y=0
    g=bmesh.ops.duplicate(b,geom=[*b.verts,*b.edges,*b.faces])['geom'];fs=[q for q in g if isinstance(q,bmesh.types.BMFace)]
    for v in g:
        if isinstance(v,bmesh.types.BMVert): v.co.y=-v.co.y
    bmesh.ops.reverse_faces(b,faces=fs);bmesh.ops.remove_doubles(b,verts=[v for v in b.verts if v.co.y==0],dist=.001);b.faces.layers.int.remove(lay);b.to_mesh(o.data);b.free()
def shell(tris,name,cut=True):
    o=mesh(name,V,T,'Paint');o.data.materials.append(M['Underside']);o.data.materials.append(M['Glass']);tidy(o)
    b=bmesh.new();b.from_mesh(o.data);bmesh.ops.bisect_plane(b,geom=[*b.verts,*b.edges,*b.faces],dist=.01,plane_co=(0,0,0),plane_no=(0,1,0),clear_inner=True);b.to_mesh(o.data);b.free();halve(o,tris/2);openings(o,5. if HI else 9.);return o
body=shell((44000 if BD.get('measured') else 36000) if HI else 7000,'shell')
def smooth_from(o,sign=1):
    me=o.data;me.shade_smooth();ns=[]
    for l in me.loops:
        p=me.vertices[l.vertex_index].co;f=None;c=[kd.find(p)];n=Vector(N[c[0][1]]);ns.append(tuple((n*sign).normalized()))
    return ns
def lining():
    """the same skin again, a little inside and facing in: it can't poke through"""
    me=body.data.copy();o=bpy.data.objects.new('inner',me);S.collection.objects.link(o)
    if not HI: modify(o,'DECIMATE',ratio=1800/len(me.polygons),use_collapse_triangulate=True);me=o.data
    for v in me.vertices: v.co=v.co-Vector(N[kd.find(v.co)[1]])*(1.2 if HI else 3.)
    b=bmesh.new();b.from_mesh(me);bmesh.ops.reverse_faces(b,faces=b.faces);bmesh.ops.delete(b,geom=[f for f in b.faces if f.material_index==2 or (f.material_index==1 and not HI)],context='FACES')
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
def lab(n,c,front=.78): s={'top':abs(n.z)*1.04,'left' if c.y>0 else 'right':n.y*(1 if c.y>0 else -1),'front' if c.x>0 else 'back':abs(n.x)*front if n.x*c.x>0 else 0};return max(s,key=s.get)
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
        if rim and sum(me.polygons[j].area for j in q)<500:
            t=max(set(rim),key=rim.count)
            for j in q: L[j]=t
for _ in range(3): L=vote()
if BD.get('measured'):                                              # the lamps' beds and the corner blocks fold under what's above them: they go on the front view
    BROW=[(0,150),(206,150)] if KEY=='vee' else __import__(KEY).BROW
    for i,p in enumerate(me.polygons):
        q=p.center;n=sum((Vector(N[kd.find(me.vertices[v].co)[1]]) for v in p.vertices),Vector()).normalized()
        if q.x>335 and abs(q.y)<204 and q.z<np.interp(abs(q.y),*zip(*BROW))-.3 and n.x>.12 and L[i]=='top': L[i]='front'
panels(body,L);body_n=smooth_from(body);inner_n=smooth_from(inner,-1)
# ---------------------------------------------------------------- everything else
objs=[(body,body_n),(inner,inner_n)]
for name,p in PT.make(HI).items():
    o=mesh(name,p['v'],p['f'],p['mat']);me=o.data;b=bmesh.new();b.from_mesh(me);bmesh.ops.remove_doubles(b,verts=b.verts,dist=.001);bmesh.ops.triangulate(b,faces=b.faces)
    bmesh.ops.recalc_face_normals(b,faces=b.faces)
    b.to_mesh(me);b.free();me.shade_smooth();me.set_sharp_from_angle(angle=radians(p['smooth']))
    if p['panel']: panels(o,[p['panel']]*len(me.polygons))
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
    A=LENGTH/2
    slab([(348,-60),(348,60),(200,66),(150,118),(-150,118),(-200,66),(-340,60),(-340,-60),(-200,-66),(-150,-118),(150,-118),(200,-66)],9,13)
    slab([(410,-120),(410,120),(380,140),(340,100),(340,-100),(380,-140)],22,52);slab([(-390,-110),(-390,110),(-336,100),(-336,-100)],60,86)
    slab([(300,-40),(300,40),(210,40),(210,-40)],13,96);slab([(-210,-46),(-210,46),(-300,46),(-300,-46)],13,100);slab([(210,-14),(210,14),(-210,14),(-210,-14)],24,78);slab([(-60,24),(-60,112),(-170,112),(-170,24)],13,150);slab([(90,-104),(90,-30),(10,-30),(10,-104)],13,96)
    for s in(1,-1):
        for x in(A,-A):
            for z,w in((40,34),(82,20)): slab([(x+w,s*46),(x-w,s*46),(x-9,s*128),(x+9,s*128)],z,z+7)
            bar((x,s*46,63.5),(x,s*140,63.5),5,6)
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
for nm,R,half,rim,dish,off in(('Wheel',HUB_F,30.,48.5,0,MID_F-KING_F),):
    os_=[]
    for k,p in PT.wheel(R,half,rim,HI,dish).items():
        o=mesh(nm+k,p['v']+[0,0,off],p['f'],p['mat']);b=bmesh.new();b.from_mesh(o.data);bmesh.ops.remove_doubles(b,verts=b.verts,dist=.001);bmesh.ops.triangulate(b,faces=b.faces)
        b.to_mesh(o.data);b.free();o.data.transform(Matrix(((1,0,0,0),(0,0,-1,0),(0,1,0,0),(0,0,0,1))));o.data.shade_smooth();o.data.set_sharp_from_angle(angle=radians(p['smooth']));os_.append((o,None))
    W.append(join(nm,os_))
PLACES=(('WheelFR',LENGTH/2,-KING_F,HUB_F),('WheelFL',LENGTH/2,KING_F,HUB_F),('WheelRR',-LENGTH/2,-KING_R,HUB_R),('WheelRL',-LENGTH/2,KING_R,HUB_R))
print('TRIS body',tri(car),'wheels',[tri(w) for w in W],'floor',tri(floor) if HI else '')
if len(a)>2 and a[2]!='-':
    for n,x,y,z in PLACES:
        o=bpy.data.objects.new('see'+n,W[0].data);S.collection.objects.link(o);o.location=(x,y,z);o.rotation_euler=(0,0,pi if y>0 else 0)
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
