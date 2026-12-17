import sys; sys.path.insert(0,'/home/claude/rc-track-sim-godot/tools')
from load import *
import make_people as mp, fast_simplification as fs, xatlas
import bpy
from mathutils.bvhtree import BVHTree
V=lambda *a: np.array(a,float)
MID=-.03 # (front to back middle of the trunk)
def sm(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def vn(P,I):
    n=np.cross(P[I[:,1]]-P[I[:,0]],P[I[:,2]]-P[I[:,0]]); N=np.zeros_like(P)
    for k in range(3): np.add.at(N,I[:,k],n)
    return N/np.maximum(np.linalg.norm(N,axis=1,keepdims=True),1e-12)
def hole_line(y): # between trunk and sleeve
    return np.where(y<1.2,.172+(1.2-y)*.095,.172-(y-1.2)*.075)
def is_arm(P): return np.abs(P[:,2])>hole_line(P[:,1])
# ---- the clean originals, by what they're made of
tex=[cv2.cvtColor(cv2.imread('t%d.jpg'%i),cv2.COLOR_BGR2RGB) for i in range(3)]
def smooth_uv(P,I,u0):
    import scipy.sparse as sp
    key=np.concatenate([np.round(P*5e4),np.round(u0*256)],1).astype(int); _,f,inv=np.unique(key,axis=0,return_index=True,return_inverse=True); inv=inv.ravel(); t=inv[I]; a=u0[f]
    e=np.concatenate([t[:,[0,1]],t[:,[1,2]],t[:,[2,0]]]); e=e[np.abs(a[e[:,0]]-a[e[:,1]]).max(1)<.03]; n=len(f)
    A=sp.coo_matrix((np.ones(2*len(e)),(np.r_[e[:,0],e[:,1]],np.r_[e[:,1],e[:,0]])),(n,n)).tocsr(); A.data[:]=1; D=np.maximum(np.asarray(A.sum(1)).ravel(),1); u=a.copy()
    for _ in range(40): u=np.clip(.5*u+.5*(A@u)/D[:,None],a-1/400,a+1/400)
    return u[inv]
raw[2][2]=smooth_uv(*raw[2][:3])
class Src:
    def __init__(s,P,I,uv=None,t=None): s.P,s.I,s.uv,s.t=P,I,uv,t; s.N=None; s.b=BVHTree.FromPolygons(P.tolist(),I.tolist())
    def near(s,q):
        r=[s.b.find_nearest(x) for x in q.tolist()]; h=np.array([x[0] for x in r]); f=np.array([x[2] for x in r]); a,b,c=(s.P[s.I[f,k]] for k in range(3))
        v0,v1,v2=b-a,c-a,h-a; d00,d01,d11,d20,d21=(v0*v0).sum(1),(v0*v1).sum(1),(v1*v1).sum(1),(v2*v0).sum(1),(v2*v1).sum(1); D=np.maximum(d00*d11-d01*d01,1e-18)
        v=(d11*d20-d01*d21)/D; w=(d00*d21-d01*d20)/D; return f,np.clip(np.stack([1-v-w,v,w],1),0,1)
    def colour(s,q):
        f,w=s.near(q); u=(s.uv[s.I[f]]*w[...,None]).sum(1); m=(u*2047).astype(np.float32); return np.concatenate([cv2.remap(s.t,m[i:i+30000,:1],m[i:i+30000,1:],cv2.INTER_LINEAR).reshape(-1,3) for i in range(0,len(m),30000)])/255.
    def normal(s,q):
        if s.N is None: s.N=vn(s.P,s.I)
        f,w=s.near(q); n=(s.N[s.I[f]]*w[...,None]).sum(1); return n/np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-9)
def join(ids):
    P=np.concatenate([raw[i][0] for i in ids]); off=0; I=[]
    for i in ids: I.append(raw[i][1]+off); off+=len(raw[i][0])
    return weld(P,np.concatenate(I))
def outer(P,I,mask_only=False,rays=7): # the outside layer only: from just off each face, is most of the sky in view?
    b=BVHTree.FromPolygons(P.tolist(),I.tolist()); n=np.cross(P[I[:,1]]-P[I[:,0]],P[I[:,2]]-P[I[:,0]]); n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-12); C=P[I].mean(1)
    ok=np.zeros(len(I),bool); rng=np.random.default_rng(1)
    for i in range(len(I)):
        o_=C[i]+n[i]*.0008
        for k in range(rays):
            d=n[i]*1.1+rng.normal(size=3)*.55
            if b.ray_cast(o_.tolist(),d.tolist(),.5)[0] is None: ok[i]=True; break
    if mask_only: return ok
    k=I[ok]; u,j=np.unique(k,return_inverse=True); return P[u],j.reshape(-1,3)
def low(P,I,n): 
    p,i=fs.simplify(P.astype(np.float32),I.astype(np.int32),target_count=n,agg=4); return weld(p.astype(float),i.astype(int))

from scipy.spatial import cKDTree
from scipy.ndimage import distance_transform_edt as edt
def unwrap(LOW,TX,R,pad=6):
    A=xatlas.Atlas()
    for k in LOW: A.add_mesh((LOW[k][0]*TX.get(k,1)).astype(np.float32),LOW[k][1].astype(np.uint32))
    po=xatlas.PackOptions(); po.padding=pad; ar=sum((TX.get(k,1)**2)*np.linalg.norm(np.cross(LOW[k][0][LOW[k][1][:,1]]-LOW[k][0][LOW[k][1][:,0]],LOW[k][0][LOW[k][1][:,2]]-LOW[k][0][LOW[k][1][:,0]]),axis=1).sum()/2 for k in LOW); po.texels_per_unit=float(np.sqrt(R*R*.74/ar)); co=xatlas.ChartOptions(); co.max_cost=8.; co.normal_deviation_weight=1.; A.generate(co,po); sc=min(1,R/max(A.width,A.height)); print('atlas',A.width,A.height)
    return {k:(A[i][0],A[i][1].astype(int),A[i][2]*np.array([A.width,A.height])*sc) for i,k in enumerate(LOW)}
def bake(LOW,TX,R,paint,normal,layers,pad=6,soft=(),flat=None):
    """paint(part,points,normals) -> {layer: values}; normal(part,points) -> the finer shape's normals, or None."""
    M={l:np.zeros((R,R,3),np.float32) for l in layers}; nrm=np.zeros((R,R,3),np.float32); nrm[:]=(.5,.5,1); done=np.zeros((R,R),bool); OUT={}
    for k,(vm,I,u) in unwrap(LOW,TX,R,pad).items():
        P=LOW[k][0][vm]; N=vn(*LOW[k])[vm]
        e1,e2=P[I[:,1]]-P[I[:,0]],P[I[:,2]]-P[I[:,0]]; d1,d2=u[I[:,1]]-u[I[:,0]],u[I[:,2]]-u[I[:,0]]; det=d1[:,0]*d2[:,1]-d2[:,0]*d1[:,1]; det=np.where(np.abs(det)<1e-9,1e-9,det)
        T=(e1*d2[:,1:]-e2*d1[:,1:])/det[:,None]; B=(e2*d1[:,:1]-e1*d2[:,:1])/det[:,None]; TT=np.zeros_like(P); BB=np.zeros_like(P); ar=np.linalg.norm(np.cross(e1,e2),axis=1)[:,None]
        for j in range(3): np.add.at(TT,I[:,j],T*ar); np.add.at(BB,I[:,j],B*ar)
        TT-=N*(TT*N).sum(1,keepdims=True); TT/=np.maximum(np.linalg.norm(TT,axis=1,keepdims=True),1e-12); sg=np.where((np.cross(N,TT)*BB).sum(1)<0,-1.,1.)
        xs,ys,ws,ts=[],[],[],[]
        for f in range(len(I)):
            a,b_,c=u[I[f]]; x0,y0=np.floor(np.minimum(np.minimum(a,b_),c)-1).astype(int); x1,y1=np.ceil(np.maximum(np.maximum(a,b_),c)+1).astype(int); X,Y=np.meshgrid(np.arange(max(x0,0),min(x1,R-1)+1),np.arange(max(y0,0),min(y1,R-1)+1)); X=X.ravel(); Y=Y.ravel(); px=X+.5-a[0]; py=Y+.5-a[1]
            D=(b_[0]-a[0])*(c[1]-a[1])-(c[0]-a[0])*(b_[1]-a[1])
            if abs(D)<1e-9: continue
            v=(px*(c[1]-a[1])-(c[0]-a[0])*py)/D; w=((b_[0]-a[0])*py-px*(b_[1]-a[1]))/D; m=(v>=-.02)&(w>=-.02)&(v+w<=1.02)
            xs.append(X[m]); ys.append(Y[m]); ws.append(np.stack([1-v[m]-w[m],v[m],w[m]],1)); ts.append(np.full(m.sum(),f))
        x,y,w,t=map(np.concatenate,(xs,ys,ws,ts)); pp=(P[I[t]]*w[...,None]).sum(1); nn=(N[I[t]]*w[...,None]).sum(1); nn/=np.maximum(np.linalg.norm(nn,axis=1,keepdims=True),1e-9)
        for l,c in paint(k,pp,nn).items(): M[l][y,x]=c
        done[y,x]=True; h=normal(k,pp)
        if h is not None:
            h=np.where(np.isnan(h),nn,h)
            if flat is not None: # (no detail where it would come out wrong)
                f=flat(k,pp)[:,None]; h=h*(1-f)+nn*f; h/=np.maximum(np.linalg.norm(h,axis=1,keepdims=True),1e-9)
            if k in soft: # (no deep creases: they come out as smudges)
                f=np.clip(((h*nn).sum(1)-.55)/.3,0,1)[:,None]; h=h*f+nn*(1-f); h/=np.maximum(np.linalg.norm(h,axis=1,keepdims=True),1e-9)
            tt=(TT[I[t]]*w[...,None]).sum(1); tt-=nn*(tt*nn).sum(1,keepdims=True); tt/=np.maximum(np.linalg.norm(tt,axis=1,keepdims=True),1e-9); bb=np.cross(nn,tt)*sg[I[t,0]][:,None]
            q=np.stack([(h*tt).sum(1),-(h*bb).sum(1),np.maximum((h*nn).sum(1),.25)],1); q/=np.linalg.norm(q,axis=1,keepdims=True); q[(h*nn).sum(1)<.1]=(0,0,1); nrm[y,x]=q*.5+.5
        OUT[k]=(P,I,u/R,-sg); print(' ',k,len(I),'triangles')
    ix=edt(~done,return_distances=False,return_indices=True); return OUT,{l:m[ix[0],ix[1]] for l,m in M.items()}|{'normal':nrm[ix[0],ix[1]]}
def save(path,m,q=93): cv2.imwrite(path,cv2.cvtColor((np.clip(m,0,1)*255).round().astype('u1'),cv2.COLOR_RGB2BGR),[1,q])
