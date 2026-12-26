"""The Formula Classic bodyshell's shape, from the measured photos (trace.py on Joe's PC). Millimetres: x forward (0 half way
between the axles, which are 257 apart), y left, z up from the ground. Makes ../work/shell.npz: a dense mesh of the outside,
each corner knowing whether it is paint, the air intakes or gone (openings). Worked out the same way as the F1 Modern's (tools/f1/)."""
import numpy as np,sys
H=float(sys.argv[1]) if len(sys.argv)>1 else .8
def pchip(x,y,q):
    x=np.asarray(x,float);y=np.asarray(y,float);k=np.argsort(x);x,y=x[k],y[k];h=np.diff(x);d=np.diff(y)/h;m=np.zeros_like(y)
    for i in range(1,len(x)-1):
        if d[i-1]*d[i]>0: w1,w2=2*h[i]+h[i-1],h[i]+2*h[i-1];m[i]=(w1+w2)/(w1/d[i-1]+w2/d[i])
    m[0],m[-1]=d[0],d[-1];q=np.clip(q,x[0],x[-1]);i=np.clip(np.searchsorted(x,q)-1,0,len(x)-2);t=(q-x[i])/h[i]
    return y[i]*(1+2*t)*(1-t)**2+m[i]*h[i]*t*(1-t)**2+y[i+1]*t*t*(3-2*t)+m[i+1]*h[i]*t*t*(t-1)
def line(*p):
    "a feature line: (x, y, z) points -> functions of x"
    p=np.array(p,float);return lambda q:np.stack([pchip(p[:,0],p[:,1],q),pchip(p[:,0],p[:,2],q)],-1)
X=np.arange(-152,200+H,H);Y=np.arange(0,72+H,H);Z=np.arange(8,101+H,H)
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
# ---------------------------------------------------------------- the tub: a high, flat nose, and the cowl round the driver's head running back to a point
top=line((197.5,0,45.4),(196,0,48.2),(192,0,49.8),(185,0,50.8),(172,0,52.6),(158,0,55.8),(145,0,59.6),(134,0,62.6),(122,0,64.4),(105,0,65),(90,0,65),(48,0,63.6),(12,0,64),(0,0,68.6),(-12,0,70.6),(-34,0,70.8),(-60,0,69.6),(-85,0,68.4),(-111,0,67),(-135,0,64),(-147,0,62.4))(X)
sho=line((197.5,1,45),(196,5.4,46.4),(192,9.2,47.4),(185,11.6,48.4),(172,12.6,50.4),(158,12.8,53.4),(145,12.6,57),(134,12.8,59.8),(122,14,61.4),(104,16.4,62.2),(79,20.2,62.2),(60,23.2,61.8),(48,25,61.4),(30,26,61.2),(18,26.2,61.8),(9,26.8,64.8),(0,27.2,67.8),(-12,27.4,69),(-34,27,69.2),(-54,25.4,68.2),(-78,23,67),(-100,18.4,66),(-114,14.6,65.4),(-130,8,64),(-140,3.8,62.8),(-147,1.2,62))(X)
bot=line((197.5,1,44),(196,5.8,42.8),(192,9.8,41.8),(185,12.4,41.2),(172,13.6,41),(158,13.8,41),(145,13.8,40.8),(122,15.2,38),(104,17.6,34),(90,20,26),(76,22,17),(60,24.6,16),(20,28,15),(0,29,15),(-60,29,15),(-147,20,15))(X)
mid=.5*(sho+bot)+np.array([.6,0]);tub=poly(sec(at(-40,0)*[1,0]+np.stack([0*X,top[:,1]],-1),top,sho,mid,bot,at(-40,0)*[1,0]+np.stack([0*X,bot[:,1]],-1)))
tub=np.maximum(tub,XX-197.5)
# the two struts under the nose, down to the wing
strut=[(136,46),(150,45),(188.5,45),(187.4,34),(185,24.6),(182.4,24.4),(168,33),(153,40)]
def inside(P,u,v):
    d=np.full(np.broadcast(u,v).shape,1e9);s=np.ones(d.shape)
    for (ax,ay_),(bx,by) in zip(P[-1:]+P[:-1],P):
        ex,ey=ax-bx,ay_-by;wx,wy=u-bx,v-by;t=np.clip((wx*ex+wy*ey)/(ex*ex+ey*ey),0,1);d=np.minimum(d,(wx-ex*t)**2+(wy-ey*t)**2);c=np.stack(np.broadcast_arrays(v>=by,v<ay_,ex*wy>ey*wx));s=np.where(c.all(0)|(~c).all(0),-s,s)
    return s*np.sqrt(d)
blade=np.maximum(inside(strut,XX,ZZ),abs(YY-(11.6+np.clip(45-ZZ,0,30)*.02))-1.35)
# ---------------------------------------------------------------- the airbox over the driver, and the fin behind it
ft=line((-8,0,91.6),(-14,0,93.2),(-20,0,94.8),(-30,0,95.6),(-50,0,96),(-70,0,95.8),(-77,0,94.8),(-84,0,92),(-98,0,85.4),(-118,0,75.8),(-133,0,68.6),(-147,0,62.6))(X)
base=sho[:,1]-1;yb=np.maximum(sho[:,0]-4.5,.8);S=[]
tw=pchip([-147,-125,-95,-60,-30,-14],[1.,1.6,3.,5.2,6.6,6.8],X);tw=np.minimum(tw,yb)
for t in(0,.12,.3,.5,.7,.86,1.): S.append(np.stack([tw+np.maximum(yb-tw,0)*(t**2*.8+.2*t**6),ft[:,1]+(np.minimum(base,ft[:,1]-.6)-ft[:,1])*t],-1))
fin=poly(sec(np.stack([0*X-40,ft[:,1]],-1),*S,np.stack([0*X-40,np.minimum(base,ft[:,1]-.6)],-1)))
face=XX-np.interp(Z,[60,68,74,84,92,100],[-13,-13.4,-13.8,-14.6,-16,-20])[None,None,:]   # its upright front
fin=smax(fin,face.astype('f4'),2.5)
# ---------------------------------------------------------------- sidepods: square in front, curving in to the back wheels
cr=line((21.5,54,48.4),(19,56.6,49.8),(13,59.2,51.4),(4,61.2,52.4),(-8,62.2,52.8),(-30,62.2,52.4),(-48,60.8,51.6),(-60,58,50.8),(-72,54,50),(-84,49.6,49.2),(-95,45,48.4),(-104,41,47.8),(-150,40,47.6))(X)
pi=line((21.5,20,54),(10,20,57.6),(-10,20,58.8),(-40,20,58.6),(-75,17,57),(-100,14,54.8),(-150,10,53))(X)
pm=line((21.5,44,52.4),(14,45,55),(4,46,56.6),(-10,46,57),(-40,45,56),(-66,42,54.4),(-84,38,53),(-104,32,51.6),(-150,32,51))(X)
pb=line((21.5,55.6,27.6),(16,58.6,27),(6,61.6,26.6),(-8,63.6,26.6),(-30,64,26.8),(-48,62.6,27.2),(-60,60,28),(-72,56,29.4),(-84,51.4,31.4),(-96,46.4,34),(-104,42.6,36),(-150,42,37))(X)
pod=poly(sec(np.stack([0*X-40,pi[:,1]],-1),pi,pm,cr,.5*(cr+pb)+np.array([1.6,0]),pb,np.stack([pb[:,0]-1.5,0*X+10],-1),np.stack([0*X-40,0*X+10],-1)))
pod=np.maximum(pod,XX-21.5)
# ---------------------------------------------------------------- the floor's edge, sticking out under the sidepods
ed=line((23,62.6,21.6),(21,64.4,22),(14,65.6,22.2),(0,66.2,22),(-30,66.6,22.2),(-48,65.6,23),(-60,62.8,24.4),(-72,58.6,26.4),(-84,53.6,29),(-96,48,32.4),(-104,43.6,35),(-150,43,36))(X)
vi=line((23,46,22.2),(0,52,23),(-40,54,23.4),(-60,50,26),(-84,42,31),(-104,34,37),(-150,34,38))(X)
sk=poly(sec(np.stack([0*X-40,vi[:,1]],-1),vi,ed,np.stack([ed[:,0]+.7,0*X+10],-1),np.stack([0*X-40,0*X+10],-1)))
sk=np.maximum(sk,XX-23)
# ---------------------------------------------------------------- put together
d=smin(tub,fin,3.);d=smin(d,pod,4.);d=smin(d,sk,2.5);d=smin(d,blade.astype('f4'),3.)
def blur(a,s):
    r=int(3*s/H+1);k=np.exp(-.5*(np.arange(-r,r+1)*H/s)**2);k/=k.sum()
    for ax in range(3):
        p=[(0,0)]*3;p[ax]=(r,r);q=np.pad(a,p,mode='reflect' if ax==1 else 'edge');n=a.shape[ax];o=np.zeros_like(a)
        for i,w in enumerate(k): sl=[slice(None)]*3;sl[ax]=slice(i,i+n);o+=np.float32(w)*q[tuple(sl)]
        a=o
    return a
d=blur(d.astype('f4'),.8)
def rbox(x,y,x0,x1,y0,y1,r):
    a=abs(x-(x0+x1)/2)-(x1-x0)/2+r;b=abs(y-(y0+y1)/2)-(y1-y0)/2+r;return np.hypot(np.maximum(a,0),np.maximum(b,0))+np.minimum(np.maximum(a,b),0)-r
# air intakes, sunk in: the open front of each sidepod, and the hole over the driver's head
slot=np.maximum(rbox(YY,ZZ,33.5,53,30.4,47.6,4.5),-(XX-4));slot=np.broadcast_to(slot,d.shape).astype('f4')
air=np.maximum(np.hypot(YY,(ZZ-80.)*.6)-3.6,-(XX+30));air=np.broadcast_to(np.where(ZZ>71,np.maximum(air,XX+5),99),d.shape)
wide=17.+np.clip(20-XX,0,40)*-.01;rim=rbox(XX,YY,-13.,48.5,-wide,wide,3.);d=np.where((XX>-16)&(ZZ>50),smax(d,-np.maximum(np.broadcast_to(rim,d.shape),-(d+1.3)),1.),d).astype('f4')
sunk=np.minimum(slot,air);deep=d+np.where(slot<air,9.,7.);d2=np.maximum(d,-np.maximum(sunk,-deep))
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
# ---------------------------------------------------------------- what's paint, what's intake, what's open
def samp(f,V):
    p=np.stack([(V[:,0]-X[0])/H,abs(V[:,1])/H,(V[:,2]-Z[0])/H],1);i=np.clip(p.astype(int),0,np.array(f.shape)-2);t=p-i;o=0
    for a in(0,1):
        for b in(0,1):
            for c in(0,1): o=o+f[i[:,0]+a,i[:,1]+b,i[:,2]+c]*(t[:,0] if a else 1-t[:,0])*(t[:,1] if b else 1-t[:,1])*(t[:,2] if c else 1-t[:,2])
    return o
x,y,z=V.T;ay=abs(y)
floor=z-pchip([-112,-102,-90,-78,-53,-10,21,60,76],[45,32.5,27,23.2,19,17.4,17.8,17,17.2],x)
floor=np.where(x>76,99,floor)
arch=np.where(x>72,z-pchip([72,76,82,92,120,150,165,200],[38,40.6,42,42.4,42.4,41.6,30,30],x),99);arch=np.where(x>72,np.where(z<41.5,np.maximum(arch,72.8-x),arch),99)      # nothing under the nose behind the struts
bl=(ay>9.4)&(ay<15)&(x>136)&(z<44);arch=np.where(bl,99,arch);arch=np.where((x>155)&(ay<=9.4)&(z<40),-1,arch);arch=np.where((x>150)&(z>40),99,arch)
hole=rbox(x,y,-10.6,45.6,-14.6,14.6,3.);hole=np.where((z>50)&(x<47)&(x>-13),hole,99);hole=np.where(z>75,99,hole)
tail=np.maximum(x+97.5+(ay-24)*.35,z-59.4)
tail=np.minimum(tail,np.maximum(np.maximum(x+60,ay-30),z-45))
posts=np.hypot(x+6.6,ay-46.2)-3.3;pf=np.hypot(x-181.,y)-3.3;posts=np.minimum(np.where(z>40,posts,99),np.where(z>45,pf,99))
keep=np.minimum.reduce([floor,arch,hole,tail,posts]);intake=(samp(np.asarray(sunk),V)<.45)&(samp(d,V)<-.25)
def clip(V,T,g,*A):
    """the part of a mesh where g > 0, cut cleanly"""
    s=g[T]>0;n=s.sum(1);out=[T[n==3]];add=[];new={};nv=len(V);B=T[(n==1)|(n==2)];sb=g[B]>0
    alone=np.where(sb.sum(1)==1,np.argmax(sb,1),np.argmin(sb,1));R=np.arange(len(B));a,b,c=B[R,alone],B[R,(alone+1)%3],B[R,(alone+2)%3]
    e=np.sort(np.concatenate([np.stack([a,b],1),np.stack([a,c],1)]),1);u,inv=np.unique(e,axis=0,return_inverse=True);inv=inv.ravel();t=g[u[:,0]]/(g[u[:,0]]-g[u[:,1]]);mk=lambda W:np.concatenate([W,W[u[:,0]]*(1-t).reshape((-1,)+(1,)*(W.ndim-1))+W[u[:,1]]*t.reshape((-1,)+(1,)*(W.ndim-1))])
    ab=nv+inv[:len(B)];ac=nv+inv[len(B):];one=g[a]>0
    out+=[np.stack([a,ab,ac],1)[one],np.stack([ab,b,c],1)[~one],np.stack([ab,c,ac],1)[~one]];T2=np.concatenate(out);V2=mk(V);A=[mk(q.astype(float)) for q in A]
    use=np.unique(T2);re=-np.ones(len(V2),'i8');re[use]=np.arange(len(use));return (V2[use],re[T2],*[q[use] for q in A])
nrm=np.stack([samp(g.astype('f4'),V) for g in np.gradient(d,H)],1);nrm[:,1]*=np.sign(y)+(y==0);nrm/=np.linalg.norm(nrm,axis=1)[:,None]+1e-9
V,T,nrm,g=clip(V,T,keep,nrm,np.where(samp(d,V)<-.05,-1.,1.)*0+np.maximum(samp(np.asarray(sunk),V)-.25,(samp(d2-d,V)<.02)*3-1.5))
if len(V):
    a=clip(V,T,g,nrm);b=clip(V,T,-g,nrm);V=np.concatenate([a[0],b[0]]);T=np.concatenate([a[1],b[1]+len(a[0])]);nrm=np.concatenate([a[2],b[2]]);intake=np.r_[np.zeros(len(a[0])),np.ones(len(b[0]))]
# loose bits go (the two sides of a paint edge count as one)
key=np.unique(np.round(V,4),axis=0,return_inverse=True)[1].ravel();first=np.full(key.max()+1,len(V));np.minimum.at(first,key,np.arange(len(V)));par=first[key];W=par[T]
while True:
    m=par[W].min(1);p2=par.copy()
    for k in range(3): np.minimum.at(p2,W[:,k],m)
    p2=p2[p2]
    if (p2==par).all(): break
    par=p2
par=par[first[key]];big=np.bincount(par).argmax();T=T[par[T[:,0]]==big];use=np.unique(T);re=-np.ones(len(V),'i8');re[use]=np.arange(len(use));V,T,nrm,intake=V[use],re[T],nrm[use],intake[use]
np.savez('../work/shell.npz',v=V.astype('f4'),t=T.astype('i4'),n=nrm.astype('f4'),i=intake.astype('f4'));print(len(V),len(T),V.min(0),V.max(0))
