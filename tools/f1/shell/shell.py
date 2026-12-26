"""The F1 Modern bodyshell's shape, from the measured photos (geo.py). Millimetres: x forward (0 half way between
the axles, which are 260 apart), y left, z up from the ground. Makes ../work/shell.npz: a dense mesh of the outside,
each corner knowing whether it is paint, the air intakes or gone (openings)."""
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
X=np.arange(-156,232+H,H);Y=np.arange(0,78+H,H);Z=np.arange(-4,104+H,H)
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
# ---------------------------------------------------------------- the tub: nose, cockpit and the ridge behind it
top=line((217.5,0,25.5),(214.5,0,30),(209,0,34.4),(200,0,38.8),(190,0,43),(180,0,46.4),(170,0,49.4),(160,0,53),(151,0,57),(143,0,59.2),(130,0,59.8),(100,0,60.8),(60,0,61),(38,0,62),(12,0,67.5),(-20,0,66),(-60,0,60),(-100,0,55.5),(-150,0,49))(X)
sho=line((217.5,.8,25.2),(216,4.6,27),(212.5,8.2,29.4),(207,10.4,32),(200,11.6,34.8),(190,13,38.8),(180,14.2,42),(170,15.4,45.2),(160,17,49),(152,18.5,53.3),(144,19.6,56),(130,21.7,57),(110,23.2,58),(80,24.6,58.6),(50,25.2,58.6),(38,25.2,60),(26,24.8,63.8),(12,24.4,66.6),(0,24.2,66.4),(-20,23.2,64.7),(-40,20.4,61.8),(-60,17.4,58.8),(-80,14.4,56.4),(-100,10.6,54.8),(-120,7,52.8),(-150,4,49.2))(X)
bot=line((217.5,.8,23),(216,5,22),(212.5,9,20.6),(207,11.8,19.4),(200,14,18.6),(188,17.4,18),(170,20.6,16.4),(157,21.6,17.5),(140,22.6,18),(100,25.6,12),(80,28,6),(50,29.5,4),(0,31,4),(-150,30,4))(X)
mid=.5*(sho+bot)+np.array([.7,0]);tub=poly(sec(at(-40,0)*[1,0]+np.stack([0*X,top[:,1]],-1),top,sho,mid,bot,at(-40,0)*[1,0]+np.stack([0*X,bot[:,1]],-1)))
tub=np.maximum(tub,XX-217.5)
# ---------------------------------------------------------------- engine cover fin
ft=line((6,0,97),(-4,0,96.4),(-15,0,95.8),(-30,0,93.4),(-50,0,87.6),(-70,0,78.4),(-90,0,67.2),(-105,0,59.8),(-120,0,53.4),(-135,0,49.9),(-150,0,48.8))(X)
base=sho[:,1]-2;yb=sho[:,0]+1.5;S=[]
tw=pchip([-150,-90,-40,6],[1.2,1.6,2.2,3.2],X)
for t in(0,.12,.3,.5,.7,.86,1.): S.append(np.stack([tw+(yb-tw)*(t**2.1*.8+.2*t**5),ft[:,1]+(np.minimum(base,ft[:,1]-1)-ft[:,1])*t],-1))
fin=poly(sec(np.stack([0*X-40,ft[:,1]],-1),*S,np.stack([0*X-40,np.minimum(base,ft[:,1]-1)],-1)))
face=XX-np.interp(Z,[50,55,60,66,72,80,96,104],[27,23,16,11,7.6,5,2,1])[None,None,:]   # its sloping front, open to the driver
fin=smax(fin,face.astype('f4'),4.)
# ---------------------------------------------------------------- sidepods and the tail
cr=line((58,24,39.5),(56,27,41),(50,30.2,42.4),(45,34.6,44.2),(40,39.4,45.8),(35,43.8,47),(30,48.2,47.8),(25,52.2,47.9),(20,55.4,47.6),(10,58.6,46.4),(0,60,45),(-20,58.6,44.8),(-40,54.4,45.6),(-57,49.4,46.6),(-77,44.6,47.4),(-93,42.4,47.8),(-120,42,48),(-150,41,48.2))(X)
pi=line((58,18,44),(50,18,47.5),(36,18,53),(20,18,54),(0,18,53.2),(-20,18,52.4),(-60,12,51.2),(-100,8,50.6),(-150,5,49.2))(X)
pm=line((58,22,42.4),(50,25,46),(40,33,49.8),(30,40,51),(20,45,51.4),(0,48,50.4),(-20,46,50.3),(-60,39,49.6),(-100,34,49.4),(-150,34,48.8))(X)
pb=line((58,24.6,22),(50,32,20.5),(40,41.4,19.5),(30,50.8,19),(20,57.6,19),(10,61,19),(0,62.6,19),(-30,62.4,19),(-50,59.6,22),(-62,56.4,27),(-75,51,35),(-88,45.6,41),(-97,42.8,42),(-150,41.4,42))(X)
pod=poly(sec(np.stack([0*X-40,pi[:,1]],-1),pi,pm,cr,.5*(cr+pb)+np.array([.9,0]),pb,np.stack([0*X-40,pb[:,1]],-1)))
pod=np.maximum(pod,XX-57.5)
# ---------------------------------------------------------------- the skirt along the floor, kicking up in front of the rear wheels
ed=line((73,24,16),(70,30,18.6),(66,34.6,20.4),(60,41,21.6),(50,50.2,21.8),(40,58,21.6),(30,62.8,21.4),(20,66.4,21.6),(10,68.2,21.4),(0,69.2,21),(-20,69.9,21.8),(-40,70.1,25),(-50,70.1,27.4),(-60,70.1,30.8),(-70,70.1,35),(-80,70.1,38.4),(-90,70.1,41.4),(-98,70.1,43.6),(-150,70.1,46))(X)
vi=line((73,10,17),(60,30,21.4),(40,44,21.6),(20,56,21.6),(0,60,21.4),(-30,60,21.8),(-50,56,27),(-62,52,33.6),(-75,46,41),(-88,40,46),(-98,36,48),(-150,36,48))(X)
sk=poly(sec(np.stack([0*X-40,vi[:,1]],-1),vi,ed,np.stack([ed[:,0]+1.8,0*X+2],-1),np.stack([0*X-40,0*X+2],-1)))
sk=np.maximum(np.maximum(sk,XX-73),-97.5-XX+(np.clip(YY-42,0,40)*.09))
# ---------------------------------------------------------------- put together
d=smin(tub,fin,5.);d=smin(d,pod,5.);d=smin(d,sk,4.)
def blur(a,s):
    r=int(3*s/H+1);k=np.exp(-.5*(np.arange(-r,r+1)*H/s)**2);k/=k.sum()
    for ax in range(3):
        p=[(0,0)]*3;p[ax]=(r,r);q=np.pad(a,p,mode='reflect' if ax==1 else 'edge');n=a.shape[ax];o=np.zeros_like(a)
        for i,w in enumerate(k): sl=[slice(None)]*3;sl[ax]=slice(i,i+n);o+=np.float32(w)*q[tuple(sl)]
        a=o
    return a
d=blur(d.astype('f4'),.95)
def rbox(x,y,x0,x1,y0,y1,r):
    a=abs(x-(x0+x1)/2)-(x1-x0)/2+r;b=abs(y-(y0+y1)/2)-(y1-y0)/2+r;return np.hypot(np.maximum(a,0),np.maximum(b,0))+np.minimum(np.maximum(a,b),0)-r
# air intakes, sunk in: a slot across the front corner of each sidepod, and the hole over the driver's head
A=np.array([57.5,28.6,30.6]);B=np.array([31.5,49.2,37.]);u=(B-A)/np.linalg.norm(B-A);n=np.cross(u,[0,0,1.]);n/=np.linalg.norm(n);n*=np.sign(n[0]+n[1]);w=np.cross(n,u)
P=np.stack(np.broadcast_arrays(XX,YY,ZZ),-1).astype('f4')-A.astype('f4');a_=P@u.astype('f4');b_=P@w.astype('f4');b_=b_*np.sign(w[2]);c_=P@n.astype('f4');L=np.linalg.norm(B-A)
half=np.interp(a_,[0,L*.25,L*.8,L],[2.4,4.6,6.6,6.2]).astype('f4');q1=np.abs(a_-L/2)-(L/2-3.5);q2=np.abs(b_+.6)-(half-3.);slot=np.hypot(np.maximum(q1,0),np.maximum(q2,0))+np.minimum(np.maximum(q1,q2),0)-3.
slot=np.maximum(slot,np.abs(c_)-12);del P
air=np.maximum(np.hypot(YY/1.0,(ZZ-84.)*.62)-2.9,-(XX+9));air=np.broadcast_to(air,d.shape)
rim=rbox(XX,YY,13.5,74,-14.8-np.clip(70-XX,0,60)*.02,14.8+np.clip(70-XX,0,60)*.02,6.);d=np.where((XX>12)&(ZZ>44),smax(d,-np.maximum(np.broadcast_to(rim,d.shape),-(d+1.3)),1.2),d).astype('f4')
sunk=np.minimum(slot,air);deep=d+np.where(slot<air,4.5,6.);d2=np.maximum(d,np.maximum(-sunk,0*d-99));d2=np.where(sunk<2,np.maximum(d,np.minimum(-sunk,-(-deep))),d)
d2=np.maximum(d,np.minimum(-sunk,deep*-1*-1)) if False else np.maximum(d,-np.maximum(sunk,-deep))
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
floor=z-pchip([-100,-60,0,40,70,80],[5.2,4.8,5.6,6.4,8.6,9.8],x)
floor=np.where(x>90,z-pchip([150,163,188,205,212,218],[17,17.4,19.4,20.2,21.2,23.6],x),floor)
arch=rbox(x,z,86,156,-30,46.8,7.);arch=np.minimum(arch,rbox(x,z,99,156,20,46.8,5.))                     # behind the front wheels
arch=np.where(z>33,np.maximum(arch,(86.5+1.28*(z-33)-x)*.62),arch);arch=np.where(ay<34,arch,99);arch=np.where((x>78)&(x<90)&(z<14),np.minimum(arch,np.hypot(x-78,z-22)*0+9),arch)
hole=rbox(x,y,17.,70.5,-(11.6+np.clip(70-x,0,60)*.028),11.6+np.clip(70-x,0,60)*.028,5.);hole=np.where((z>45)&(x>10),hole,99)
tail=np.where(x<-97.4-.09*np.clip(ay-42,0,40),np.where(ay<43.6,z-43.2,-9),99);tail=np.where((x<-97)&(ay>=43.6),np.minimum(tail,x+96.-.09*np.clip(ay-42,0,40)),tail)
tail=np.minimum(tail,x+pchip([0,20,38,42],[149.4,148.8,147.6,146],ay))
posts=np.hypot(x+20.2,ay-42.4)-3.3;pf=np.hypot(x-171.,y)-3.3;posts=np.minimum(np.where(z>40,posts,99),np.where(z>30,pf,99))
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
