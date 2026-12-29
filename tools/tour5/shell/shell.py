"""The six bodies' shapes (bodies.py), worked out the same way as the other 1:5 cars'. BODY=<name> python shell.py [size of a step, mm].
Makes ../work/shell_<name>.npz: a dense mesh of the outside, whose windows and openings (regions.py) asm.py cuts."""
import numpy as np,sys
from regions import *
import regions as RG
H=float(sys.argv[1]) if len(sys.argv)>1 else 1.8
def line(*p):
    "a feature line: (x, y, z) points -> functions of x"
    p=np.array(p,float);return lambda q:np.stack([pchip(p[:,0],p[:,1],q),pchip(p[:,0],p[:,2],q)],-1)
X=np.arange(-484,484+H,H);Y=np.arange(0,214+H,H);Z=np.arange(-4,296+H,H)
def poly(S):
    """signed distance to a closed outline in every slice; S: slices x corners x (y,z)"""
    yy,zz=np.meshgrid(Y,Z,indexing='ij');out=np.empty((len(X),len(Y),len(Z)),'f4')
    for k,P in enumerate(S):
        d=np.full(yy.shape,1e9);s=np.ones(yy.shape);n=len(P)
        for i in range(n):
            a,b=P[i-1],P[i];ey,ez=a[0]-b[0],a[1]-b[1];wy,wz=yy-b[0],zz-b[1];t=np.clip((wy*ey+wz*ez)/(ey*ey+ez*ez+1e-9),0,1)
            d=np.minimum(d,(wy-ey*t)**2+(wz-ez*t)**2);c=np.stack([zz>=b[1],zz<a[1],ey*wz>ez*wy]);s=np.where(c.all(0)|(~c).all(0),-s,s)
        out[k]=s*np.sqrt(d)
    return out
def smin(a,b,r): h=np.maximum(r-abs(a-b),0)/r;return np.minimum(a,b)-h*h*h*r/6*1.5
def smax(a,b,r): return -smin(-a,-b,r)
def sec(*L): return np.stack(L,1)
at=lambda y,z:np.broadcast_to(np.array([y,z],float),(len(X),2))
XX=X[:,None,None];YY=Y[None,:,None];ZZ=Z[None,None,:]

# ---------------------------------------------------------------- the lower body, from its middle line, wing crests and widest line
def L(y,z): return np.stack([np.broadcast_to(y,X.shape),np.broadcast_to(z,X.shape)],-1)
def blur1(a,s): t=np.arange(-30,31)*H;k=np.exp(-.5*(t/s)**2);return np.convolve(a,k/k.sum(),'same')
C,F,YF,W,ZW=(pc(k,X) for k in('C','F','YF','W','ZW'));box=KEY=='eighties'
c0=L(0,C);b=L(YF*.62,C+(F-C)*(.12 if box else .2)-np.where(F<C,1.,0));f=L(YF*.93,F-(.6 if box else 1.));f2=L(YF+(W-YF)*(.55 if box else .4),F-(2.2 if box else 4.5))
s_=L(YF+(W-YF)*(.95 if box else .83),F-(8 if box else 17));w=L(W,np.minimum(ZW,F-22));l=L(W-1.5-D['tuck'],12)
low=poly(sec(L(-60,C),c0,b,f,f2,s_,w,l,L(W-3-D['tuck'],-20),L(-60,-20)))
def pod(xa,R,p,lead,yi,yo):
    """an arch standing out from the body: round (p = 2) or flat-topped (more), drawn out forwards by lead"""
    dx=XX-xa;dx=np.where(dx>0,dx/lead,dx);dz=np.maximum(ZZ-63.5,0);q=((abs(dx)**p+dz**p)**(1/p)-R).astype('f4');k=np.maximum(YY-yo,yi-YY);k=np.maximum(k,8.-ZZ).astype('f4');return smax(q+0*YY.astype('f4'),k+0*XX.astype('f4'),9. if p<3 else 4.)
if D['pods']:
    q=D['pods'];low=smin(low,pod(265.,q['R'],q['p'],q['lead'],q['yi'],q['yo']),q['r']);low=smin(low,pod(-265.,q['R2'],q['p2'],1.05,q['yi2'],q['yo2']),q['r2'])
if D['dome']:                                                                                        # a raised (or sunken) middle to the bonnet
    a=np.array(D['dome'],float);hw=pchip(a[:,0],a[:,1],X)[:,None,None];hh=(pchip(a[:,0],a[:,2],X)*np.clip((X-120)/40,0,1))[:,None,None];low=low-(hh*np.clip((hw-YY)/9+.5,0,1)*(ZZ>80)).astype('f4')
if D['crease']:                                                                                      # a line pressed along each side
    a=np.array(D['crease'][0],float);zl=pchip(a[:,0],a[:,1],X)[:,None,None];on=((X<a[:,0].max())&(X>a[:,0].min())).astype(float);on=blur1(on,8)[:,None,None];low=low+(D['crease'][1]*on*np.tanh((zl-ZZ)/2.2)*np.exp(-np.maximum(zl-ZZ,0)/38.)*(ZZ<zl)*(YY>120)).astype('f4')
# ---------------------------------------------------------------- the cabin
M=np.array(MID);zr=pchip(M[:,0],M[:,1],X);ey,ez=edge(X);E_=np.array(EDGE);bl=belt(X)
xa=CAB['xc']-76;tk=np.clip((xa+12-X)/24,0,1);yk=np.where(X>xa+12,ey+3,np.interp(X,[CAB['xb']-26,CAB['xb']+10,D['quarter'],-60,xa],[CAB['yb']+4,CAB['yb']+16,CAB['yw']-9,CAB['yw']+3,CAB['yw']+4]));yk=np.minimum(yk,YF*.98)
zk=np.minimum(bl-5,ez-4);gy=ey+np.clip((ez-zk)*.3,1.5,8.5)*np.where(X>xa,.4,1);gz=ez-np.clip((ez-zk)*.35,2,10)
dr=np.maximum(zr-ez,0);mid=lambda t,p:L(ey*t,zr-dr*p)
cab=poly(sec(L(-60,zr),L(0,zr),mid(.35,.07),mid(.65,.27),mid(.87,.6),L(ey,ez),L(gy,gz),L(yk,zk),L(yk,-20),L(-60,-20)))
cab=np.maximum(cab,np.maximum(XX-(CAB['xc']+24),-(XX-(CAB['xb']-24)))).astype('f4');d=smin(low,cab,5. if box else 8.)
# ---------------------------------------------------------------- nose and tail, rounded in plan
def prof(name,p,q): a=np.array(D[name],float);b_=np.array(D[p],float);return pchip(a[:,0],a[:,1],Y)[None,:,None]-pchip(b_[:,0],b_[:,1],Z)[None,None,:]
r=5. if box else 8.
d=smax(d,((XX-prof('nose','nprof',1))*.88).astype('f4'),r);d=smax(d,((-prof('tail','tprof',1)-XX)*.88).astype('f4'),5.)
if D['wing']=='lip':                                                                                 # a small lip stands up along the boot's edge
    q=np.maximum(np.maximum(abs(XX+447-.0009*YY**2)-10,YY-134),np.maximum(ZZ-(203-.0006*YY**2),170-ZZ)).astype('f4');d=smin(d,q,9.)
def blur(a,s):
    r=int(3*s/H+1);k=np.exp(-.5*(np.arange(-r,r+1)*H/s)**2);k/=k.sum()
    for ax in range(3):
        p=[(0,0)]*3;p[ax]=(r,r);q=np.pad(a,p,mode='reflect' if ax==1 else 'edge');n=a.shape[ax];o=np.zeros_like(a)
        for i,w in enumerate(k): sl=[slice(None)]*3;sl[ax]=slice(i,i+n);o+=np.float32(w)*q[tuple(sl)]
        a=o
    return a
d=blur(d.astype('f4'),.8)
d=blur(d.astype('f4'),2.)


# grilles, intakes, vents and ducts are pressed in; the louvres over the wheels stand in ribs
XZ_=np.meshgrid(X,Z,indexing='ij');YZ_=np.meshgrid(Y,Z,indexing='ij');XY_=np.meshgrid(X,Y,indexing='ij')
g,mo,ch=fronts(np.full(YZ_[0].shape,460.),*YZ_);m=np.clip(-np.minimum.reduce([g,mo,ch])/4,0,1);d=(d+(m*5)[None]*(XX>345)).astype('f4')
v_=vents(XY_[0],XY_[1],np.full(XY_[0].shape,150.));d=(d+(np.clip(-v_/3,0,1)*5)[:,:,None]*(ZZ>112)).astype('f4')
v_=ducts(XZ_[0],np.full(XZ_[0].shape,190.),XZ_[1]);d=(d+(np.clip(-v_/5,0,1)*6)[:,None,:]*(YY>140)).astype('f4')
if D['louvre']:
    for xa_ in(265,-265):
        q=np.maximum(abs(XY_[0]-xa_)-46,abs(XY_[1]-180)-14);d=(d+(np.clip(-q/4,0,1)*(1.2+2.2*np.cos((XY_[0]-xa_)/11.5*2*np.pi)))[:,:,None]*(ZZ>140)).astype('f4')
if D['wing']=='street': pass
tl=tails(np.full(YZ_[0].shape,-460.),*YZ_);d=(d+(np.clip(-tl/3,0,1)*1.6)[None]*(XX<-380)).astype('f4')
lm=lamps(np.full(YZ_[0].shape,440.),*YZ_);d=(d+(np.clip(-lm/3,0,1)*1.6)[None]*(XX>345)).astype('f4');d2=d
# ---------------------------------------------------------------- the surface (naive surface nets)
def nets(f,org):
    s=f<0;idx=-np.ones(np.array(f.shape)-1,'i8');sm=np.zeros(idx.shape,'u1');c=[(i,j,k) for i in(0,1) for j in(0,1) for k in(0,1)]
    cut=lambda i,j,k:(slice(i,f.shape[0]-1+i),slice(j,f.shape[1]-1+j),slice(k,f.shape[2]-1+k))
    for q in c: sm+=s[cut(*q)]
    act=(sm>0)&(sm<8);I=np.argwhere(act);idx[act]=np.arange(len(I));acc=np.zeros((len(I),3));n=np.zeros(len(I))
    for a in c:
        for ax in range(3):
            if a[ax]: continue
            b=list(a);b[ax]=1;fa=f[tuple((I+a).T)];fb=f[tuple((I+b).T)];m=(fa<0)!=(fb<0);t=np.where(m,fa/(fa-fb+1e-20),0);p=np.repeat(np.array(a,float)[None],len(I),0);p[:,ax]=t;acc[m]+=p[m];n[m]+=1
    V=org+H*(I+acc/n[:,None]);F=[]
    for ax in range(3):
        b,c2=(ax+1)%3,(ax+2)%3;s0=[slice(None)]*3;s1=[slice(None)]*3;s0[ax]=slice(0,-1);s1[ax]=slice(1,None);e=s[tuple(s0)]!=s[tuple(s1)];E=np.argwhere(e)
        E=E[(E[:,b]>0)&(E[:,c2]>0)&(E[:,b]<f.shape[b]-1)&(E[:,c2]<f.shape[c2]-1)];g=[]
        for db,dc in((1,1),(0,1),(0,0),(1,0)): o=E.copy();o[:,b]-=db;o[:,c2]-=dc;g.append(idx[tuple(o.T)])
        g=np.stack(g,1);fl=~s[tuple(E.T)];g[fl]=g[fl][:,::-1];F.append(g)
    return V,np.concatenate(F)
full=np.concatenate([d2[:,:0:-1],d2],1);V,Q=nets(full,np.array([X[0],-Y[-1],Z[0]]));T=np.concatenate([Q[:,[0,1,2]],Q[:,[0,2,3]]])
# ---------------------------------------------------------------- what's paint, what's window, what's open
def samp(f,V):
    p=np.stack([(V[:,0]-X[0])/H,abs(V[:,1])/H,(V[:,2]-Z[0])/H],1);i=np.clip(p.astype(int),0,np.array(f.shape)-2);t=p-i;o=0
    for a in(0,1):
        for b in(0,1):
            for c in(0,1): o=o+f[i[:,0]+a,i[:,1]+b,i[:,2]+c]*(t[:,0] if a else 1-t[:,0])*(t[:,1] if b else 1-t[:,1])*(t[:,2] if c else 1-t[:,2])
    return o
def clip(V,T,g,*A):
    """the part of a mesh where g > 0, cut cleanly"""
    s=g[T]>0;n=s.sum(1);out=[T[n==3]];add=[];new={};nv=len(V);B=T[(n==1)|(n==2)];sb=g[B]>0
    alone=np.where(sb.sum(1)==1,np.argmax(sb,1),np.argmin(sb,1));R=np.arange(len(B));a,b,c=B[R,alone],B[R,(alone+1)%3],B[R,(alone+2)%3]
    e=np.sort(np.concatenate([np.stack([a,b],1),np.stack([a,c],1)]),1);u,inv=np.unique(e,axis=0,return_inverse=True);inv=inv.ravel();t=g[u[:,0]]/(g[u[:,0]]-g[u[:,1]]);mk=lambda W:np.concatenate([W,W[u[:,0]]*(1-t).reshape((-1,)+(1,)*(W.ndim-1))+W[u[:,1]]*t.reshape((-1,)+(1,)*(W.ndim-1))])
    ab=nv+inv[:len(B)];ac=nv+inv[len(B):];one=g[a]>0
    out+=[np.stack([a,ab,ac],1)[one],np.stack([ab,b,c],1)[~one],np.stack([ab,c,ac],1)[~one]];T2=np.concatenate(out);V2=mk(V);A=[mk(q.astype(float)) for q in A]
    use=np.unique(T2);re=-np.ones(len(V2),'i8');re[use]=np.arange(len(use));return (V2[use],re[T2],*[q[use] for q in A])

x,y,z=V.T;ay=abs(y)
edge_=pchip([-474,-440,-400,-350,-334,-190,0,190,330,350,400,474],[46,42,34,22,D['edgez'],D['edgez'],D['edgez']+1,D['edgez'],D['edgez'],13,13,13],x)
arch=np.where(ay>100,np.minimum(np.hypot(x-265,z-63.5),np.hypot(x+265,z-63.5))-71.5,99)
posts=np.where(z>100,np.minimum(np.hypot(x-338,ay-60),np.hypot(x+378,ay-60))-3.6,99)
keep=np.minimum.reduce([z-edge_,arch,posts])
nrm=np.stack([samp(g.astype('f4'),V) for g in np.gradient(d,H)],1);nrm[:,1]*=np.sign(y)+(y==0);nrm/=np.linalg.norm(nrm,axis=1)[:,None]+1e-9
V,T,nrm=clip(V,T,keep,nrm);intake=np.zeros(len(V))
# loose bits go (the two sides of a paint edge count as one)
key=np.unique(np.round(V,4),axis=0,return_inverse=True)[1].ravel();first=np.full(key.max()+1,len(V));np.minimum.at(first,key,np.arange(len(V)));par=first[key];W=par[T]
while True:
    m=par[W].min(1);p2=par.copy()
    for k in range(3): np.minimum.at(p2,W[:,k],m)
    p2=p2[p2]
    if (p2==par).all(): break
    par=p2
par=par[first[key]];big=np.bincount(par).argmax();T=T[par[T[:,0]]==big];use=np.unique(T);re=-np.ones(len(V),'i8');re[use]=np.arange(len(use));V,T,nrm,intake=V[use],re[T],nrm[use],intake[use]
np.savez(f'../work/shell_{KEY}.npz',v=V.astype('f4'),t=T.astype('i4'),n=nrm.astype('f4'),ex=X,ey=ey);print(len(V),len(T),V.min(0),V.max(0))
