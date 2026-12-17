"""Puts people together: the shared body let out or taken in, posed, with a head on."""
import pose as ps, pickle, json, struct, numpy as np, sys
from pose import V,sm,MID,SHIFT,NECK
BODY,W,NL=pickle.load(open('/tmp/ch/out/body.pkl','rb'))
# how much broader at the shoulders, waist and hips (metres each side), the belly, the collar
WHO={'Cap':dict(head='73',sh=.004,wa=.004,hi=.004),'Bob':dict(head='66',sh=-.020,wa=-.012,hi=.002,bust=.020,collar=1.0),
 'Crop':dict(head='79',sh=.008,wa=.002,hi=.002),'Fringe':dict(head='83',sh=.014,wa=.028,hi=.018,belly=.035,collar=1.09),
 'Grey':dict(head='87',sh=.006,wa=.006,hi=.004,belly=.010,collar=1.02),
 'SpecsM':dict(head='59',sh=.008,wa=.020,hi=.014,belly=.028,collar=1.08,pose='hips'),'GreyM':dict(head='87',sh=.006,wa=.006,hi=.004,belly=.010,collar=1.02,pose='stand'),
 'CapM':dict(head='73',sh=.004,wa=.004,hi=.004,pose='hips'),'BobM':dict(head='66',sh=-.020,wa=-.012,hi=.002,bust=.020,pose='stand'),
 'Joe':dict(head='joe'),'Beard':dict(head='52',sh=.014,wa=.024,hi=.016,belly=.045,collar=1.06),'Specs':dict(head='59',sh=.008,wa=.020,hi=.014,belly=.028,collar=1.08)}
def widen(P,q):
    y=P[:,1]; sh,wa,hi=q.get('sh',0),q.get('wa',0),q.get('hi',0); w=np.interp(y,[.70,.90,1.05,1.36],[hi*.7,hi,wa,sh]); r=P.copy(); z=np.abs(P[:,2]); r[:,2]+=np.sign(P[:,2])*w*np.clip(z/.15,0,1)
    r[:,0]=MID+(P[:,0]-MID)*(1+w*2.0); r[:,0]+=np.where(P[:,0]>MID,q.get('belly',0)*np.exp(-((y-1.04)/.13)**2)*np.clip((P[:,0]-MID)/.08,0,1)*np.exp(-(z/.15)**2),0)
    if 'bust' in q: r[:,0]+=np.where(P[:,0]>MID,q['bust']*np.exp(-((y-1.275)/.065)**2)*np.exp(-((z-.075)/.05)**2),0)
    return r
def collar(P,out,c):
    from scipy.spatial import cKDTree
    k=(1-sm(.02,.07,cKDTree(NL).query(P)[0]))[:,None]*(c-1); m=np.array([-.049,0,0]); r=out.copy(); r[:,[0,2]]+=((P-m)*k)[:,[0,2]]; return r
def targets(q):
    po=q.get('pose','drive')
    if po=='drive': return W
    d=q.get('wa',0); e=q.get('sh',0)
    if po=='stand': return {s:(V(.035+.02*s,.925,s*(.272+max(d,e))),V(.16,-1,-.04*s),V(.1,0,-s),.34,V(-1,0,s*.35)) for s in (-1,1)}
    return {s:(V(.045,1.035,s*(.243+d)),V(.62,-.42,-s*.42),V(.1,-.2,-s),.30,V(-.35,0,s)) for s in (-1,1)}
import sys; sys.path.insert(0,'/home/claude/rc-track-sim-godot/tools'); import make_people as mp, fast_simplification as fs
def hands(q):
    '''Hands for a pose without a transmitter; all one colour, so all one spot of the skin's texture.'''
    t=targets(q); f=[]
    for s in (-1,1):
        w,way,palm,curl,out=t[s]; el=mp.elbow(V(-.02,1.43,s*(.186+q.get('sh',0))),w,.275,.238,out); f.append(mp.melt(.02,mp.hand(w,way,palm,curl,.96),mp.limb(w+(el-w)*.12,w,.024,.0255)))
    g=lambda p:np.minimum(f[0](p),f[1](p)); v,i=mp.solid(g,(-.2,.70,-.42),(.3,1.2,.42),.0028); v,i=fs.simplify(v.astype(np.float32),i.astype(np.int32),target_count=1800,agg=3); v=v.astype(float)
    for _ in range(2): v=v-mp.slope(g,v)*np.clip(g(v),-.004,.004)[:,None]
    N=mp.slope(g,v); i=i.astype(int).copy(); b=(np.cross(v[i[:,1]]-v[i[:,0]],v[i[:,2]]-v[i[:,0]])*N[i].mean(1)).sum(1)<0; i[b]=i[b][:,::-1]
    P,I,u,sg=BODY['hands']; x,y=u[I[:,1]]-u[I[:,0]],u[I[:,2]]-u[I[:,0]]; a=np.abs(x[:,0]*y[:,1]-x[:,1]*y[:,0]); m=I[np.argmax(a)]; c=u[m].mean(0); return v,i,np.tile(c,(len(v),1))+(v[:,:2]-v[:,:2].mean(0))*1e-3,np.ones(len(v))
def top(P,q):
    Pb=collar(P,ps.fit_top(P),q.get('collar',1)); arm=ps.is_arm(P); body=widen(Pb,q)+SHIFT; r=body.copy(); d=q.get('sh',0)
    for side in (-1,1):
        m=P[:,2]*side>.05; tg=dict(W); 
        ps.DS=d; mv,k=ps.arms(P[m],side,TG); r[m]=body[m]*(1-k)+mv*k
    return ease(P,r)
def ease(P,r):
    '''Smooths the creases where the sleeves meet the body.'''
    I=BODY['top'][1]; _,w=np.unique(np.round(P*5e4).astype(int),axis=0,return_inverse=True); w=w.ravel(); n=w.max()+1; Q=np.zeros((n,3)); Q[w]=r; R=np.zeros((n,3)); R[w]=P
    from scipy.sparse import coo_matrix
    J=w[I]; e=np.concatenate([J[:,[0,1]],J[:,[1,2]],J[:,[2,0]]]); A=coo_matrix((np.ones(2*len(e)),(np.r_[e[:,0],e[:,1]],np.r_[e[:,1],e[:,0]])),(n,n)).tocsr(); A.data[:]=1; D=np.maximum(np.asarray(A.sum(1)).ravel(),1)
    g=np.abs(R[:,2])-ps.hole_line(R[:,1]); k=(np.exp(-(g/.045)**2)*sm(1.16,1.24,R[:,1])*sm(1.50,1.45,R[:,1]))[:,None]
    for _ in range(14): Q=Q+k*.6*((A@Q)/D[:,None]-Q)
    return Q[w]
import inspect
src=inspect.getsource(ps.arms).replace("s2=sh+SHIFT;","s2=sh+SHIFT+V(0,0,side*DS);"); assert 'DS)' in src; ps.DS=0; TG=W; exec(src,ps.__dict__)
def frame(P,q,I,u):
    _,inv=np.unique(np.round(P*5e4).astype(int),axis=0,return_inverse=True); inv=inv.ravel(); fn=np.cross(q[I[:,1]]-q[I[:,0]],q[I[:,2]]-q[I[:,0]]); n=np.zeros((inv.max()+1,3))
    for j in range(3): np.add.at(n,inv[I[:,j]],fn)
    n=n[inv]; n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-12)
    e1,e2=q[I[:,1]]-q[I[:,0]],q[I[:,2]]-q[I[:,0]]; d1,d2=u[I[:,1]]-u[I[:,0]],u[I[:,2]]-u[I[:,0]]; det=d1[:,0]*d2[:,1]-d2[:,0]*d1[:,1]; det=np.where(np.abs(det)<1e-12,1e-12,det); tf=(e1*d2[:,1:]-e2*d1[:,1:])/det[:,None]*np.linalg.norm(fn,axis=1)[:,None]; t=np.zeros_like(q)
    for j in range(3): np.add.at(t,I[:,j],tf)
    t-=n*(t*n).sum(1,keepdims=True); t/=np.maximum(np.linalg.norm(t,axis=1,keepdims=True),1e-12); return n,t
def mesh(parts,shape,o):
    A=[[],[],[],[],[]]; off=0
    for k,(P,I,u,sg) in parts.items(): q=shape(k,P); n,t=frame(P,q,I,u); A[0].append(q-o);A[1].append(n);A[2].append(np.c_[t,sg]);A[3].append(u);A[4].append(I+off); off+=len(q)
    return [np.concatenate(a) for a in A]
HEADS={}
def main(path):
    blobs=[];views=[];accs=[];meshes=[];nodes=[];roots=[]
    def add(d,kind,tgt):
        b=d.tobytes(); views.append({'buffer':0,'byteOffset':sum(map(len,blobs)),'byteLength':len(b),'target':tgt}); blobs.append(b+b'\0'*(-len(b)%4)); a={'bufferView':len(views)-1,'componentType':5126 if d.dtype==np.float32 else 5125,'count':d.size if kind=='SCALAR' else len(d),'type':kind}
        if kind=='VEC3': a['min'],a['max']=d.min(0).tolist(),d.max(0).tolist()
        accs.append(a); return len(accs)-1
    def put(nm,A,mat): f=np.float32; meshes.append({'name':nm,'primitives':[{'attributes':{'POSITION':add(A[0].astype(f),'VEC3',34962),'NORMAL':add(A[1].astype(f),'VEC3',34962),'TANGENT':add(A[2].astype(f),'VEC4',34962),'TEXCOORD_0':add(A[3].astype(f),'VEC2',34962)},'indices':add(A[4].astype(np.uint32).ravel(),'SCALAR',34963),'material':mat}]}); return len(meshes)-1
    skins={}
    for nm,q in WHO.items():
        H,skin=pickle.load(open(f"/tmp/ch/out/head{q['head']}.pkl",'rb')); skins[nm]=[round(float(x),3) for x in skin]
        global TG
        TG=targets(q); body=dict(BODY)
        if 'pose' in q: body={k:v for k,v in BODY.items() if k not in('hands','kit','wheel')}; body['hands']=hands(q)
        def shape(k,P):
            if k=='top':
                r=top(P,q)
                if 'pose' in q: # the vest stands off the jumper a little
                    from forge import vn
                    I=BODY['top'][1]; _,inv=np.unique(np.round(P*5e4).astype(int),axis=0,return_inverse=True); inv=inv.ravel(); fn=np.cross(r[I[:,1]]-r[I[:,0]],r[I[:,2]]-r[I[:,0]]); n=np.zeros((inv.max()+1,3)); [np.add.at(n,inv[I[:,j]],fn) for j in range(3)]; n=n[inv]; n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-12); on=ps.hole_line(P[:,1])-np.abs(P[:,2])>np.interp(P[:,1],[1.0,1.15,1.3,1.5],[0,.004,.018,.026]); r=r+n*(.009*(on&~ps.is_arm(P)))[:,None]
                return r
            if k=='jeans': return widen(ps.fit_jeans(P),q)+SHIFT
            if k=='shoes': r=P+SHIFT; r[:,2]+=np.sign(P[:,2])*q.get('hi',0)*.6; return r
            return P.copy()
        b=mesh(body,shape,V(0,0,0)); h=mesh(H,lambda k,P:P+SHIFT,NECK); HEADS.setdefault(q["head"],None); HEADS[q["head"]]=put(q["head"],h,0) if HEADS[q["head"]] is None else HEADS[q["head"]]; i=len(nodes); nodes.append({'name':nm,'mesh':put(nm,b,0),'children':[i+1]}); nodes.append({'name':nm+'Head','mesh':HEADS[q['head']],'translation':NECK.tolist()}); roots.append(i); print(nm,len(b[4]),'+',len(h[4]),'triangles, skin',skins[nm])
    g={'asset':{'version':'2.0'},'scene':0,'scenes':[{'nodes':roots}],'nodes':nodes,'meshes':meshes,'accessors':accs,'bufferViews':views,'buffers':[{'byteLength':sum(map(len,blobs))}],'materials':[{'name':'person'}]}
    j=json.dumps(g).encode(); j+=b' '*(-len(j)%4); bb=b''.join(blobs); open(path,'wb').write(struct.pack('<III',0x46546c67,2,28+len(j)+len(bb))+struct.pack('<II',len(j),0x4e4f534a)+j+struct.pack('<II',len(bb),0x4e4942)+bb); print((28+len(j)+len(bb))//1024,'KB')
if __name__=='__main__': main('/tmp/ch/out/men.glb')
