"""A body measured from photos (<name>_body.py: its surfaces, <name>.py: what's pressed into them) -> ../work/shell_<name>.npz. BODY=<name> python shell2.py [step, mm]"""
import numpy as np,sys,os
from skimage.measure import marching_cubes
from scipy.ndimage import gaussian_filter,map_coordinates
KEY=os.environ.get('BODY','sport');B=__import__(KEY+'_body');R=__import__(KEY)
H=float(sys.argv[1]) if len(sys.argv)>1 else 1.5
X,Y,Z=np.arange(-480,480+H,H),np.arange(0,228+H,H),np.arange(-6,300+H,H);d=B.field(X,Y,Z);d=np.concatenate([d[:,4:0:-1],d],1);Y=np.concatenate([-Y[4:0:-1],Y]);d=gaussian_filter(d,(1.5 if KEY=='sport' else .9)/H)
xz=np.meshgrid(X,Z,indexing='ij');yz=np.meshgrid(Y,Z,indexing='ij');xy=np.meshgrid(X,Y,indexing='ij');xx,yy,zz=X[:,None,None],Y[None,:,None],Z[None,None,:]
ramp=lambda s,w:np.clip(-s/w,0,1);f4=lambda a:a.astype('f4')
def saloon(d):
    q=R.front(np.full(yz[0].shape,440.),*yz);cut=1.*ramp(q['grille'],1.5)+4.5*ramp(q['mesh'],2.5)+5*ramp(q['band'],3.5)+R.lampbed(abs(yz[0]),yz[1])-R.muzzle(abs(yz[0]),yz[1])-R.block(abs(yz[0]),yz[1])+1.*ramp(q['cheek_in'],1.5);d+=f4(cut)[None]*(xx>335)
    t=R.tails(np.full(yz[0].shape,-440.),abs(yz[0]),yz[1]);d+=f4(1.5*ramp(t,2.))[None]*(xx<-380)
    ws,bw,_,_=R.windows(xy[0],abs(xy[1]),np.full(xy[0].shape,230.));w=f4(1.1*ramp(np.minimum(ws,bw),1.6))[:,:,None]*(zz>180)
    _,_,a,b=R.windows(xz[0],np.full(xz[0].shape,140.),xz[1]);d+=w+f4(1.1*ramp(np.minimum(a,b),1.6))[:,None,:]*(yy>95)
    d+=f4(R.pocket(*xy))[:,:,None]*(zz>120);d+=f4(R.hollow(*xz))[:,None,:]*(abs(yy)>185)
    return d
d=R.sculpt(d,X,Y,Z) if KEY!='sport' else saloon(d)
d=gaussian_filter(d,(.85 if KEY=='sport' else .7)/H)
V,T,_,_=marching_cubes(d,0,method='lewiner');g=np.gradient(d,H);n=np.stack([map_coordinates(k,V.T,order=1) for k in g],1);n/=np.linalg.norm(n,axis=1)[:,None]+1e-9;V=V*H+[X[0],Y[0],Z[0]]
f=np.cross(V[T[:,1]]-V[T[:,0]],V[T[:,2]]-V[T[:,0]]);T=T if (f*n[T[:,0]]).sum()>0 else T[:,::-1]
# ---------------------------------------------------------------- cut along the bottom edge, the wheel arches and the posts' holes
def clip(V,T,g,*A):
    s=g[T]>0;k=s.sum(1);out=[T[k==3]];Q=T[(k==1)|(k==2)];sb=g[Q]>0;alone=np.where(sb.sum(1)==1,np.argmax(sb,1),np.argmin(sb,1));I=np.arange(len(Q));a,b,c=Q[I,alone],Q[I,(alone+1)%3],Q[I,(alone+2)%3];nv=len(V)
    e=np.sort(np.concatenate([np.stack([a,b],1),np.stack([a,c],1)]),1);u,inv=np.unique(e,axis=0,return_inverse=True);inv=inv.ravel();t=(g[u[:,0]]/(g[u[:,0]]-g[u[:,1]]))[:,None];mk=lambda W:np.concatenate([W,W[u[:,0]]*(1-t)+W[u[:,1]]*t])
    ab,ac=nv+inv[:len(Q)],nv+inv[len(Q):];one=g[a]>0;out+=[np.stack([a,ab,ac],1)[one],np.stack([ab,b,c],1)[~one],np.stack([ab,c,ac],1)[~one]];T2=np.concatenate(out);V2=mk(V);A=[mk(q) for q in A];use=np.unique(T2);re=-np.ones(len(V2),'i8');re[use]=np.arange(len(use));return (V2[use],re[T2],*[q[use] for q in A])
x,y,z=V.T;ay=abs(y);bot=B.pch(B.BOTTOM,x);bot=bot if KEY!='sport' else np.where((x<-389.5)|((x<-370)&(ay<158)),B.pch(B.BUMPER,ay),bot);arch=np.full(len(V),99.)
for cx,rx,rz in B.ARCH: arch=np.minimum(arch,np.where(z>63.5,(np.hypot((x-cx)/rx,(z-63.5)/rz)-1)*rx,abs(x-cx)-rx+(63.5-z)*.03))
arch=np.where(ay>112,arch,99.);PY=getattr(B,'POSTY',60.);holes=np.where(z>100,np.minimum(np.hypot(x-B.POSTS[0],ay-PY),np.hypot(x-B.POSTS[1],ay-PY))-3.8,99.)
V,T,n=clip(V,T,np.minimum.reduce([z-bot,arch,holes]),n);n/=np.linalg.norm(n,axis=1)[:,None]
use=np.unique(T);V[:,1]=np.where(abs(V[:,1])<1e-6,0,V[:,1]);V=np.concatenate([V,V*[1,-1,1]]);n=np.concatenate([n,n*[1,-1,1]])   # (the other side, for asm.py's shading)
np.savez(f'../work/shell_{KEY}.npz',v=V.astype('f4'),t=T.astype('i4'),n=n.astype('f4'),ex=X,ey=X);print(len(V),len(T),V.min(0),V.max(0))
