"""Heads for the shared body: straightened, cut at the neck, made light, and baked to a small texture each."""
from forge import *
import hd,pickle,sys
# scale to metres; where the clothes start at the front, side and back of the neck (z, y); the middle of the neck (z, y); triangles
SPEC={'52':dict(s=.47,edge=[(.087,.213),(0,.337),(-.156,.42)],mid=(-.035,.32),n=4200),
      '59':dict(s=.36,edge=[(.097,.095),(-.053,.199),(-.25,.28)],mid=(-.077,.195),n=5200),
      '73':dict(s=.44,edge=[(.046,.256),(0,.29),(-.2,.37)],mid=(-.077,.315),n=4500,plain=(.12,.80,.93)),
      '66':dict(s=.30,edge=[(-1,-1),(1,-1)],mid=(.0,-.01),n=6500,neck=.050),
      '79':dict(s=.44,edge=[(.172,.20),(.06,.27),(0,.305),(-.156,.335)],mid=(.005,.22),n=4600,dark=75,fade=.10),
      '83':dict(s=.35,edge=[(.05,.045),(-.13,.165),(-.30,.285)],mid=(-.13,.075),n=5600,skirt=(.095,1.65)),
      '87':dict(s=.33,edge=[(.05,.10),(-.10,.20),(-.27,.325)],mid=(-.09,.075),n=5600,skirt=(.11,1.665))}
C0=V(-.049,1.547,0)
def comps(P,I,keep=.004):
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
    k,l=connected_components(coo_matrix((np.ones(len(I)*2,np.int8),(np.r_[I[:,0],I[:,1]],np.r_[I[:,1],I[:,2]])),(len(P),)*2),False); c=np.bincount(l[I[:,0]],minlength=k); return c[l[I[:,0]]]>keep*len(I)
def tidy(P,I): u,j=np.unique(I,return_inverse=True); return P[u],j.reshape(-1,3)
def skirt(P,I,depth=.075,top=1.60):
    """The neck carried on down, so there's always some inside the collar."""
    e=np.sort(np.concatenate([I[:,[0,1]],I[:,[1,2]],I[:,[2,0]]]),1); d=np.concatenate([I[:,[0,1]],I[:,[1,2]],I[:,[2,0]]]); u,inv,c=np.unique(e,axis=0,return_inverse=True,return_counts=True); b=d[c[inv.ravel()]==1]
    b=b[(P[b][:,:,1]<top).all(1)]; ids=np.unique(b); m=np.full(len(P),-1); m[ids]=np.arange(len(ids))+len(P); c0=P[ids].mean(0); Q=P[ids].copy(); Q[:,1]-=depth; Q[:,[0,2]]=c0[[0,2]]+(Q[:,[0,2]]-c0[[0,2]])*.96
    a,b_=b[:,0],b[:,1]; return np.r_[P,Q],np.r_[I,np.c_[b_,a,m[a]],np.c_[b_,m[a],m[b_]]]
def make(n):
    q=SPEC[n]; P,N,I,C=hd.load(n); H=P[:,1].max(); th,roll,x0=np.load(f'al{n}.npy'); c,s=np.cos(th),np.sin(th); R=np.array([[c,0,s],[0,1,0],[-s,0,c]]); c,s=np.cos(roll),np.sin(roll); R=np.array([[c,-s,0],[s,c,0],[0,0,1]])@R
    A=(P-[0,H*.6,0])@R.T+[-x0,H*.6,0]; A=A.astype(np.float32); NN=(N@R.T).astype(np.float32); ez=np.array(sorted(q['edge'])); cut=np.interp(A[:,2],ez[:,0],ez[:,1])+.014
    col=C.astype(np.float32); lum=col.mean(1); near=A[:,1]<cut+.10
    cloth=near&(((col[:,0]>2.3*col[:,1])&(col[:,0]>40))|((lum>205)&(col.max(1)-col.min(1)<22))|((lum<75)&(col[:,2]>=col[:,0]-3)&(A[:,1]<cut+.07)))
    if 'dark' in q: cloth|=(lum<q['dark'])&(col[:,2]>=col[:,0]-6)&(A[:,1]<cut+.24)
    under=(A[:,1]<cut+.16)&(NN[:,1]<-.30)&(A[:,2]<-.07) if n=='none' else np.zeros(len(A),bool) # (his neck is closed off underneath)
    ok=(A[:,1]>cut)&~cloth&~under; F=I[ok[I].all(1)]
    G=np.stack([A[:,2]-q['mid'][0],A[:,1]-q['mid'][1],-A[:,0]],1)*q['s']+C0; GN=np.stack([NN[:,2],NN[:,1],-NN[:,0]],1)
    used=np.unique(F); tree=cKDTree(G[used]); Cu,Nu=C[used]/255.,GN[used]; sk=used[(np.abs(A[used,1]-cut[used])<.03)]; c_=C.astype(int); sk=sk if len(sk)>200 else used[(c_[used].mean(1)>120)&(c_[used,0]-c_[used,2]>30)&(A[used,1]>.2*H)&(A[used,1]<.5*H)&(c_[used,2]>80)]; skin=np.median(C[sk],0)/255.
    Pw,Iw=tidy(G,F); Pw,Iw=weld(Pw,Iw); Iw=Iw[comps(Pw,Iw)]; Pw,Iw=tidy(Pw,Iw); print(n,len(Iw),'triangles kept, skin',(skin*255).round(),'eyes/top',Pw[:,1].max().round(3))
    p,i=fs.simplify(Pw.astype(np.float32),Iw.astype(np.int32),target_ratio=min(1,250000/len(Iw)),agg=2) if False else fs.simplify(Pw.astype(np.float32),Iw.astype(np.int32),target_count=300000,agg=2)
    p,i=fs.simplify(p,i,target_count=q['n'],agg=3); p,i=weld(p.astype(float),i.astype(int)); p,i=skirt(p,i,*q.get('skirt',())) if 'neck' not in q else (p,i)
    LOWS={'head':(p,i)}
    if 'neck' in q: # (hidden by the hair in the model, so a plain one)
        r=q['neck']; a=np.linspace(0,2*np.pi,20,endpoint=False); rows=[(1.44,1.12),(1.50,1.04),(1.56,1.0),(1.615,1.02)]; tp=np.concatenate([np.c_[-.052+(y-1.5)*.12+np.cos(a)*r*k*1.02,np.full(20,y),np.sin(a)*r*k] for y,k in rows]); ti=[]
        for j in range(3):
            for m in range(20): u0,u1,v0,v1=j*20+m,j*20+(m+1)%20,(j+1)*20+m,(j+1)*20+(m+1)%20; ti+=[(u0,v0,u1),(u1,v0,v1)]
        LOWS['neck']=(tp,np.array(ti))
    def look(a,pts): d,k=tree.query(pts,k=3,workers=-1); w=1/(d+2e-5); w/=w.sum(1,keepdims=True); return (a[k]*w[...,None]).sum(1)
    def badge(pts):
        if 'plain' not in q: return np.zeros(len(pts),bool)
        w_,y0_,y1_=q['plain']; G0=(pts-C0)/q['s']; y=G0[:,1]+q['mid'][1]; return (G0[:,0]+q['mid'][0]>.05)&(np.abs(G0[:,2])<w_*.75)&(y>y0_)&(y<y1_)
    def paint(k,pts,nn):
        c=look(Cu,pts) if k=='head' else np.tile(skin*.93,(len(pts),1)); m=badge(pts)&(c.mean(1)<.3)
        if m.any(): c[m]=np.median(c[m],0)
        if k=='head' and 'neck' not in q: # plain skin where the clothes were
            G0=(pts-C0)/q['s']; y=G0[:,1]+q['mid'][1]; e=np.interp(G0[:,0]+q['mid'][0],ez[:,0],ez[:,1])+.014; f=(1-sm(.0,q.get('fade',.035),y-e))[:,None]; c=c*(1-f)+skin*f
        return dict(albedo=c)
    def nor(k,pts):
        v=look(Nu,pts); v[tree.query(pts,workers=-1)[0]>.003]=np.nan
        if k=='neck': v[:]=np.nan
        if 'plain' in q: # (no maker's badge on the cap)
            v[badge(pts)]=np.nan
        return v/np.maximum(np.linalg.norm(v,axis=1,keepdims=True),1e-9)
    return finish(n,LOWS,{},paint,nor,skin)
def finish(n,LOW,TX,paint,nor,skin):
    OUT,M=bake(LOW,TX,1024,paint,nor,('albedo',),5)
    for l in M: save(f'out/head{n}_{l}.jpg',M[l],94)
    pickle.dump((OUT,skin),open(f'out/head{n}.pkl','wb'))
def joe():
    src={'head':join([8]),'neck':join([7]),'glasses':join([6,10]),'eyeR':join([4]),'eyeL':join([5])}; want=dict(head=3200,neck=200,glasses=1100,eyeR=120,eyeL=120); LOW={k:low(*src[k],want[k]) for k in src}
    cs={k:Src(raw[i][0],raw[i][1],raw[i][2],tex[2]) for k,i in dict(head=8,eyeR=4,eyeL=5,glasses=6).items()}; skin=np.median(cs['head'].colour(raw[8][0][(raw[8][0][:,1]<1.60)&(raw[8][0][:,0]>0)][::7]),0); hn=Src(*src['head'])
    lighter=lambda c: np.clip(c,0,1)**.86*1.14 # (his picture was taken in poor light)
    def paint(k,p,n):
        c=np.tile(skin,(len(p),1)) if k=='neck' else cs[k].colour(p)
        if k=='head': m=(1-sm(1.545,1.585,p[:,1]))[:,None]; c=c*(1-m)+skin*m
        if k=='glasses': c=c*.6
        elif k in('head','neck'): c=lighter(c)
        return dict(albedo=c)
    finish('joe',LOW,dict(head=1,eyeR=.8,eyeL=.8,glasses=.35,neck=.5),paint,lambda k,p: hn.normal(p) if k=='head' else None,lighter(skin))
if __name__=='__main__':
    for n in sys.argv[1:]: joe() if n=='joe' else make(n)
