"""The 1:5 four-wheel drive hatchback bodyshell's shape, from the measured photos (solve.py on Joe's PC). Millimetres: x forward (0 half way
between the axles, which are 510 apart), y left, z up from the ground. Makes ../work/shell.npz: a dense mesh of the outside,
whose windows and openings (regions.py) asm.py cuts. Worked out the same way as the F1 Modern's (tools/f1/)."""
import numpy as np,sys
from regions import *
H=float(sys.argv[1]) if len(sys.argv)>1 else 1.8
def line(*p):
    "a feature line: (x, y, z) points -> functions of x"
    p=np.array(p,float);return lambda q:np.stack([pchip(p[:,0],p[:,1],q),pchip(p[:,0],p[:,2],q)],-1)
X=np.arange(-400,418+H,H);Y=np.arange(0,212+H,H);Z=np.arange(-4,292+H,H)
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

# ---------------------------------------------------------------- the lower body: bonnet, wings, doors, hips and tail
def at(y,z): return np.stack([y+0*X,z+0*X],-1)
c0=line((412,0,120),(392,0,133),(370,0,145),(330,0,156),(280,0,165),(230,0,171.5),(185,0,176),(100,0,177),(-100,0,185),(-300,0,190),(-395,0,182))(X)
b=line((412,60,117),(392,66,129),(370,75,141),(330,86,152),(280,94,161),(230,99,167.5),(185,106,172),(100,116,175),(-100,120,185),(-300,108,190),(-395,86,180))(X)
f=line((412,104,104),(392,114,115),(370,124,127),(330,136,142),(280,144,152.5),(230,149,160.5),(185,154,167),(141,159.5,172),(0,162,179),(-125,162.5,187),(-240,160,190.5),(-298,152,190),(-350,132,186),(-395,108,176))(X)
s_=line((412,126,88),(392,137,96),(370,148,106),(330,160,121),(280,167,132),(230,169.5,141),(141,168.5,156),(0,170,163),(-125,171.5,169),(-240,171,173),(-298,165,172),(-350,147,167),(-395,122,157))(X)
w=line((412,138,60),(370,160,72),(330,171,90),(255,176,106),(141,173.5,112),(0,174.5,108),(-125,176.5,111),(-255,180,121),(-330,167,119),(-395,136,112))(X)
l=line((412,146,8),(370,168,8),(330,176,9),(255,178,10),(141,174,11),(0,174,11),(-125,175.5,11),(-255,180,14),(-330,167,24),(-395,138,38))(X)
low=poly(sec(np.stack([0*X-60,c0[:,1]],-1),c0,b,f,s_,w,l,np.stack([l[:,0]-1,0*X-20],-1),np.stack([0*X-60,0*X-20],-1)))
# ---------------------------------------------------------------- the cabin: an upright screen, a flat roof and a short, steep back
zr=line((210,0,160),(190,0,174),(160,0,198),(120,0,230),(90,0,253),(74,0,262.5),(50,0,269.5),(0,0,275),(-80,0,277.5),(-170,0,275),(-250,0,268.5),(-296,0,262),(-313,0,254),(-326,0,236),(-341,0,208),(-352,0,186),(-370,0,150))(X)
e=line((210,16,152),(190,46,170),(172,95,171),(158,130,171.5),(141,157,173),(112,146.5,200),(84,133,231),(62,122,251),(40,120,257),(0,121,261.5),(-80,122.5,264.5),(-170,121.5,262),(-250,117,256),(-294,111,250),(-313,107,240),(-326,106,222),(-341,106,197),(-352,104,178),(-370,98,140))(X)
g_=line((210,17,150),(190,48,167),(172,97,168.5),(158,133,169.5),(141,160,171),(112,150.5,194),(84,139,222),(62,130,240),(40,129,245.5),(0,130,250),(-80,131.5,253),(-170,130.5,250.5),(-250,126,245),(-294,120,239),(-313,117,228),(-326,116,211),(-341,116,190),(-352,113,172),(-370,106,136))(X)
k=line((210,18,140),(190,50,158),(172,99,160),(158,136,162),(141,162,166),(100,163,170),(0,163.5,176),(-125,163.5,184),(-240,159.5,188),(-294,149,187),(-320,138,185),(-345,126,174),(-370,114,130))(X)
dr=np.maximum(zr[:,1]-e[:,1],0);mid=lambda t,p:np.stack([e[:,0]*t,zr[:,1]-dr*p],-1)
cab=poly(sec(np.stack([0*X-60,zr[:,1]],-1),zr,mid(.35,.07),mid(.65,.27),mid(.87,.6),e,g_,k,np.stack([k[:,0],0*X-20],-1),np.stack([0*X-60,0*X-20],-1)))
cab=np.maximum(cab,np.maximum(XX-200,-(XX+366))).astype('f4');d=smin(low,cab,7.)
# ---------------------------------------------------------------- nose and tail, rounded in plan, the bumper and its lip standing out
nose=pchip([0,50,90,115,135,152,166,180,205],[403,400,392,382,369,351,329,298,250],Y)[None,:,None]-pchip([-10,5,19,24,34,60,82,88,94,112,128,138,150,290],[4,0,0,10,11,9,8,9,13,17,23,32,52,130],Z)[None,None,:]
tail=-pchip([0,60,105,130,150,165,180,205],[386,384,375,363,346,325,294,248],Y)[None,:,None]+pchip([-10,14,40,50,88,96,110,150,190,290],[22,12,1,0,0,6,8,14,27,90],Z)[None,None,:]
d=smax(d,((XX-nose)*.86).astype('f4'),7.);d=smax(d,((tail-XX)*.86).astype('f4'),7.)
# the headlamps stand proud, as round as a real one's
lampb=(np.sqrt((XX-307)**2+(YY-129)**2+((ZZ-119)*.88)**2)-35.5).astype('f4');d=smin(d,lampb,9.)
# ---------------------------------------------------------------- the arches: wide lips round each wheel
for xa,out in((255,199.),(-255,199.)):
    r=np.hypot(XX-xa,ZZ-63.5);yo=np.interp(r,[0,79,84,89.5,93],[out,out,out-1.5,out-7,out-26])
    lip=np.maximum.reduce([(YY-yo)*.75+0*r,np.broadcast_to(r-91.,d.shape),np.broadcast_to(9.-ZZ,d.shape),np.broadcast_to(120.-YY,d.shape)]).astype('f4');d=smin(d,lip,3.)
def blur(a,s):
    r=int(3*s/H+1);k=np.exp(-.5*(np.arange(-r,r+1)*H/s)**2);k/=k.sum()
    for ax in range(3):
        p=[(0,0)]*3;p[ax]=(r,r);q=np.pad(a,p,mode='reflect' if ax==1 else 'edge');n=a.shape[ax];o=np.zeros_like(a)
        for i,w in enumerate(k): sl=[slice(None)]*3;sl[ax]=slice(i,i+n);o+=np.float32(w)*q[tuple(sl)]
        a=o
    return a
d=blur(d.astype('f4'),.8)
d=blur(d.astype('f4'),2.)

# the grille, intakes and bonnet slot are pressed in
yz=np.meshgrid(Y,Z,indexing='ij');m=np.clip(-np.minimum.reduce([inpoly(GRILLE,*yz),inpoly(MOUTH,*yz),inpoly(CHEEK,*yz)])/5,0,1);d=(d+(m*5)[None]*(XX>300)*(ZZ<140)).astype('f4')
xx,yy=np.meshgrid(X,Y,indexing='ij');m=np.clip(.5-inpoly(SCOOP,xx,yy)/3,0,1);d=(d+(m*5)[:,:,None]*(ZZ>140)).astype('f4');m=np.clip(1-np.maximum(abs(xx-311)-3,0)/9,0,1)*np.clip((38-yy)/8,0,1);d=(d-(m*3.4)[:,:,None]*(ZZ>140)).astype('f4');d2=d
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
edge=pchip([-395,-360,-340,-326,-180,0,170,190,330,405],[40,37,28,14,10,11,11,8,7,7],x)
arch=np.where(ay>110,np.minimum(np.hypot(x-255,z-63.5),np.hypot(x+255,z-63.5))-71.5,99)
posts=np.where(z>110,np.hypot(x-270,ay-42)-3.6,99)
keep=np.minimum.reduce([z-edge,arch,posts])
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
np.savez('../work/shell.npz',v=V.astype('f4'),t=T.astype('i4'),n=nrm.astype('f4'),ex=X,ey=e[:,0]);print(len(V),len(T),V.min(0),V.max(0))
