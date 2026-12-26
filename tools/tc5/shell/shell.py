"""The 1:5 touring car bodyshell's shape, from the measured photos (trace.py on Joe's PC). Millimetres: x forward (0 half way
between the axles, which are 520 apart), y left, z up from the ground. Makes ../work/shell.npz: a dense mesh of the outside,
whose windows and openings (regions.py) asm.py cuts. Worked out the same way as the F1 Modern's (tools/f1/)."""
import numpy as np,sys
from regions import *
H=float(sys.argv[1]) if len(sys.argv)>1 else 1.8
def line(*p):
    "a feature line: (x, y, z) points -> functions of x"
    p=np.array(p,float);return lambda q:np.stack([pchip(p[:,0],p[:,1],q),pchip(p[:,0],p[:,2],q)],-1)
X=np.arange(-470,475+H,H);Y=np.arange(0,222+H,H);Z=np.arange(-4,276+H,H)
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
c0=line((475,0,60),(455,0,84),(440,0,98),(418,0,111),(380,0,127),(350,0,137),(312,0,146.5),(260,0,157),(220,0,163),(150,0,160),(0,0,158),(-150,0,160),(-260,0,172),(-320,0,190),(-370,0,184),(-431,0,167),(-470,0,154))(X)
b=line((475,60,55),(455,60,78),(440,70,93),(418,86,107),(380,94,123),(340,97,135.5),(300,102,145),(250,108,152),(220,114,156),(150,130,161),(0,140,163),(-150,140,167),(-250,127,178),(-330,110,184),(-400,105,172),(-440,100,161),(-470,95,152))(X)
f=line((475,100,40),(455,108,62),(440,115,76),(410,130,98),(376,143,124),(350,148,142),(329,151,153),(300,155,160),(255,160,163.5),(200,158,163.5),(150,155,163.5),(50,153,164),(-50,152,167),(-150,152,172),(-230,157,177),(-290,157,176),(-350,146,170),(-400,133,162),(-440,120,151),(-470,110,142))(X)
s_=line((475,120,35),(455,128,50),(440,138,62),(410,153,83),(376,176,106),(340,192,130),(300,194,145),(262,195.5,149),(215,190,147),(180,176,146),(150,167,146),(50,164,147),(-60,165,149),(-130,172,152),(-190,186,155),(-240,198,159),(-270,200,159),(-330,194,154),(-400,172,144),(-440,155,133),(-470,135,122))(X)
w=line((475,130,30),(455,140,40),(440,151,46),(410,172,56),(370,195,74),(330,205,98),(262,205,124),(205,202,116),(172,187,108),(150,181,104),(100,177,102),(0,175,102),(-70,177,106),(-140,186,112),(-200,199,118),(-240,204,122),(-270,205,122),(-330,206,114),(-380,195,104),(-415,181,97),(-440,167,92),(-470,140,85))(X)
l=line((475,140,20),(440,157,22),(410,177,22),(370,198,20),(330,206,28),(262,204,62),(205,201,28),(172,189,18),(150,184,16),(100,181,14),(0,179,13),(-100,181,12),(-170,190,10),(-212,201,8),(-265,204,60),(-335,205,14),(-380,194,20),(-415,178,36),(-440,164,44),(-470,140,48))(X)
low=poly(sec(at(-60,0)*[1,0]+np.stack([0*X,c0[:,1]],-1),c0,b,f,s_,w,l,np.stack([l[:,0]-1,0*X-20],-1),np.stack([0*X-60,0*X-20],-1)))
# ---------------------------------------------------------------- the cabin: windscreen, roof and fastback in one line
zr=line((260,0,146),(226,0,163),(200,0,175.5),(150,0,199),(100,0,220),(57,0,238),(38,0,245.5),(-7,0,256),(-52,0,261),(-91,0,261.5),(-148,0,254),(-180,0,246),(-230,0,230),(-280,0,212),(-320,0,197),(-360,0,184),(-400,0,170))(X)
e=line((260,20,140),(226,50,158),(200,97,160),(175,126,162),(148,144,166),(120,137,187),(80,125,210),(47,115,227),(0,109,238),(-52,107,242),(-116,107,239),(-173,104,228.5),(-230,101,213),(-280,97,200),(-320,93,191),(-345,87,184),(-400,70,164))(X)
g_=line((260,21,138),(226,52,155),(200,99,157),(175,129,159),(148,148,163),(120,145,178),(80,136,199),(47,128,215),(0,122,227),(-52,120,232),(-116,120,229),(-173,117,218),(-230,115,202),(-280,109,190),(-320,102,184),(-345,94,179),(-400,75,160))(X)
k=line((260,22,132),(226,54,149),(200,101,152),(175,132,155),(148,151,159),(100,153.5,164),(0,151,165.5),(-100,147,170),(-180,139,177),(-244,126,185),(-300,113,181),(-345,99,172),(-400,78,152))(X)
dr=np.maximum(zr[:,1]-e[:,1],0);mid=lambda t,p:np.stack([e[:,0]*t,zr[:,1]-dr*p],-1)
cab=poly(sec(np.stack([0*X-60,zr[:,1]],-1),zr,mid(.35,.07),mid(.65,.27),mid(.87,.6),e,g_,k,np.stack([k[:,0],0*X-20],-1),np.stack([0*X-60,0*X-20],-1)))
cab=np.maximum(cab,np.maximum(XX-244,-(XX+385))).astype('f4');d=smin(low,cab,9.)
# ---------------------------------------------------------------- nose and tail, rounded in plan
nose=pchip([0,50,95,120,140,160,180,196,222],[456,452,441,430,418,401,379,351,290],Y)[None,:,None]-pchip([-10,20,27,36,55,80,95,110,140,280],[6,0,0,7,8,4,9,20,46,120],Z)[None,None,:]
tail=-pchip([0,60,100,125,145,165,185,200,222],[446,444,439,433,423,406,380,350,290],Y)[None,:,None]+pchip([-10,12,45,70,100,125,150,168,280],[14,9,3,0,0,2,6,14,90],Z)[None,None,:]
rec=4.*np.clip((104-YY)/8,0,1)*np.clip((ZZ-138)/10,0,1)*np.clip((162-ZZ)/3,0,1)*(XX<-380)      # under the tail's lip, where the light bar is
d=smax(d,((XX-nose)*.86).astype('f4'),11.);d=smax(d,((tail+rec-XX)*.86).astype('f4'),6.)
def blur(a,s):
    r=int(3*s/H+1);k=np.exp(-.5*(np.arange(-r,r+1)*H/s)**2);k/=k.sum()
    for ax in range(3):
        p=[(0,0)]*3;p[ax]=(r,r);q=np.pad(a,p,mode='reflect' if ax==1 else 'edge');n=a.shape[ax];o=np.zeros_like(a)
        for i,w in enumerate(k): sl=[slice(None)]*3;sl[ax]=slice(i,i+n);o+=np.float32(w)*q[tuple(sl)]
        a=o
    return a
d=blur(d.astype('f4'),.8)
d=blur(d.astype('f4'),2.)

# louvres and ducts are pressed in
xx,yy=np.meshgrid(X,Y,indexing='ij');m=np.clip(.5-inpoly(VENT,xx,yy)/3,0,1);rib=1.2+2.6*(.5+.5*np.cos((xx-300)/11.5*2*np.pi))*np.clip((xx-228)/5,0,1);d=d+(m*rib)[:,:,None]*(ZZ>110)
m=np.clip(.5-inpoly(BVENT,xx,yy)/3,0,1);d=d+(m*2.2)[:,:,None]*(ZZ>110)
xz=np.meshgrid(X,Z,indexing='ij');m=np.clip(.5-inpoly(DUCT,*xz)/8,0,1);d=(d+(m*7)[:,None,:]*(YY>130)).astype('f4')
yz=np.meshgrid(Y,Z,indexing='ij');m=np.clip(.5-np.minimum(inpoly(GRILLE,*yz),inpoly(CHEEK,*yz))/5,0,1);d=(d+(m*6)[None]*(XX>330)).astype('f4');d2=d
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
edge=pchip([-446,-415,-378,-352,-336,-212,-160,0,160,185,205,330,360,410,456],[57,53,32,15,11,7,10,12,13.5,8,7,12,18,23,25],x);edge=edge+np.where(x<-395,np.clip((44-ay)/8,0,1)*9,0)
arF=np.hypot(x-260,z-61)-69.5;arR=np.hypot(x+262,z-61)-68.5;arch=np.where(ay>110,np.minimum(arF,arR),99)
posts=np.minimum(np.hypot(x-333,ay-66)-3.6,np.hypot(x+372,ay-66)-3.6);posts=np.where(z>110,posts,99)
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
