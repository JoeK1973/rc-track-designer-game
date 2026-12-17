import sys,pickle; sys.path.insert(0,'/home/claude/rc-track-sim-godot/tools')
import numpy as np, json, cv2, make_people as mp
V=lambda *a: np.array(a,float)
OUT,W=pickle.load(open('/tmp/ch/baked.pkl','rb')); MID=-.03
def sm(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def hole_line(y): return np.where(y<1.2,.172+(1.2-y)*.095,.172-(y-1.2)*.075)
def is_arm(P): return np.abs(P[:,2])>hole_line(P[:,1])
def fit_top(P):
    """Let out from the chest down, and long enough to lie over the hips."""
    q=P.copy(); y=P[:,1]; t=np.clip((1.22-y)/(1.22-.905),0,1); q[:,1]=np.where(y<1.22,1.22-(1.22-.822)*(t*.75+.25*t*t),y)
    k=sm(1.30,.95,y); side=1+.25*k; dep=1+.13*k; back=P[:,0]<MID
    q[:,2]=P[:,2]*side; q[:,0]=MID+(P[:,0]-MID)*np.where(back,1+.17*k,dep)
    # the band draws in a little under the hem
    b=sm(.975,.94,y)*.018; q[:,2]*=1-b; q[:,0]=MID+(q[:,0]-MID)*(1-b); return q
def fit_jeans(P):
    q=P.copy(); k=sm(.70,.80,P[:,1]); q[:,0]=np.where(P[:,0]<MID,MID+(P[:,0]-MID)*(1+.05*k),P[:,0]); n=sm(.86,.80,P[:,1]); q[:,2]=P[:,2]*(.935+.065*n)
    # under the jumper: drawn in so nothing comes through
    u=sm(.845,.87,P[:,1]); q[:,2]*=1-.10*u; q[:,0]=MID+(q[:,0]-MID)*(1-.12*u); return q
def rot_between(a,b):
    a=a/np.linalg.norm(a); b=b/np.linalg.norm(b); ax=np.cross(a,b); s=np.linalg.norm(ax); ang=np.arctan2(s,a@b); return (ax/s if s>1e-9 else V(1,0,0)),ang
def R(ax,ang):
    ang=np.atleast_1d(ang); K=np.array([[0,-ax[2],ax[1]],[ax[2],0,-ax[0]],[-ax[1],ax[0],0]]); return np.eye(3)+np.sin(ang)[:,None,None]*K+(1-np.cos(ang))[:,None,None]*(K@K)
SHIFT=V(.045,0,0)
def arms(P,side,targets):
    """The sleeve bent along its length: no pinching at the elbow."""
    sh=V(-.066,1.43,side*.186); wr=V(-.056,.925,side*.276); d=wr-sh; L=np.linalg.norm(d); d/=L
    w,way,palm,curl,out=targets[side]; s2=sh+SHIFT; want=w-way/np.linalg.norm(way)*.0; a,b=.275,L-.275; reach=np.linalg.norm(want-s2)
    el=mp.elbow(s2,want,a,b,out); u1=(el-s2)/np.linalg.norm(el-s2); u2=(want-el)/np.linalg.norm(want-el)
    ax1,an1=rot_between(d,u1); ax2,an2=rot_between(u1,u2)
    T=np.linspace(-.1,L+.1,400); r1=an1*sm(-.06,.09,T); r2=an2*sm(a-.075,a+.075,T); Q=R(ax2,r2)@R(ax1,r1); st=(Q@d)*(T[1]-T[0]); C=np.cumsum(st,0); i0=np.argmin(abs(T)); C=C-C[i0]
    # meet the wrist exactly, the difference taken up along the arm
    iw=np.argmin(abs(T-L)); gap=(want-s2)-C[iw]; C=C+gap*sm(0,L,T)[:,None]
    t=np.clip((P-sh)@d,-.1,L+.1); i=np.clip(np.searchsorted(T,t),1,399); f=((t-T[i-1])/(T[i]-T[i-1]))[:,None]; c=C[i-1]*(1-f)+C[i]*f; q=Q[i]; off=P-sh-t[:,None]*d
    moved=s2+c+np.einsum('nij,nj->ni',q,off)
    depth=np.abs(P[:,2])-hole_line(P[:,1]); k=sm(-.045,.03,depth)[:,None] if True else None
    low=P[:,1]<1.2; k=np.where(low[:,None],(depth>0)[:,None]*1.,k); return moved,k
def top(P,targets):
    body=fit_top(P)+SHIFT; q=body.copy()
    for side in (-1,1):
        m=(P[:,2]*side>.05); mv,k=arms(P[m],side,targets); q[m]=body[m]*(1-k)+mv*k
    return q
def build(targets):
    M={}
    for k,(P,I,u,N,T,sg) in OUT.items():
        if k=='top': q=top(P,targets)
        elif k=='jeans': q=fit_jeans(P)+SHIFT
        elif k in ('hands','kit','wheel'): q=P.copy()
        else: q=P+SHIFT
        # normals and tangents afresh from the new shape, joined across the seams
        _,inv=np.unique(np.round(P*5e4).astype(int),axis=0,return_inverse=True); inv=inv.ravel(); fn=np.cross(q[I[:,1]]-q[I[:,0]],q[I[:,2]]-q[I[:,0]]); n=np.zeros((inv.max()+1,3))
        for j in range(3): np.add.at(n,inv[I[:,j]],fn)
        n=n[inv]; n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-12)
        e1,e2=q[I[:,1]]-q[I[:,0]],q[I[:,2]]-q[I[:,0]]; d1,d2=u[I[:,1]]-u[I[:,0]],u[I[:,2]]-u[I[:,0]]; det=d1[:,0]*d2[:,1]-d2[:,0]*d1[:,1]; det=np.where(np.abs(det)<1e-12,1e-12,det); tf=(e1*d2[:,1:]-e2*d1[:,1:])/det[:,None]*np.linalg.norm(fn,axis=1)[:,None]; t=np.zeros_like(q)
        for j in range(3): np.add.at(t,I[:,j],tf)
        t-=n*(t*n).sum(1,keepdims=True); t/=np.maximum(np.linalg.norm(t,axis=1,keepdims=True),1e-12); M[k]=(q,n,t,sg,u,I)
    return M
NECK=V(.0,1.545,0)
def write(path,M,name):
    blobs=[];views=[];accs=[];meshes=[];
    def add(d,kind,tgt):
        rawb=d.tobytes(); off=sum(map(len,blobs)); blobs.append(rawb+b'\0'*(-len(rawb)%4)); v={'buffer':0,'byteOffset':off,'byteLength':len(rawb)}
        if tgt: v['target']=tgt
        views.append(v); 
        if kind is None: return len(views)-1
        a={'bufferView':len(views)-1,'componentType':5126 if d.dtype==np.float32 else 5125,'count':d.size if kind=='SCALAR' else len(d),'type':kind}
        if kind=='VEC3': a['min'],a['max']=d.min(0).tolist(),d.max(0).tolist()
        accs.append(a); return len(accs)-1
    def mesh(nm,ks,o):
        off=0; A=[[],[],[],[],[]]
        for k in ks:
            q,n,t,sg,u,I=M[k]; A[0].append(q-o);A[1].append(n);A[2].append(np.c_[t,sg]);A[3].append(u);A[4].append(I+off); off+=len(q)
        A=[np.concatenate(a) for a in A]; f=np.float32
        meshes.append({'name':nm,'primitives':[{'attributes':{'POSITION':add(A[0].astype(f),'VEC3',34962),'NORMAL':add(A[1].astype(f),'VEC3',34962),'TANGENT':add(A[2].astype(f),'VEC4',34962),'TEXCOORD_0':add(A[3].astype(f),'VEC2',34962)},'indices':add(A[4].astype(np.uint32).ravel(),'SCALAR',34963),'material':0}]}); return len(A[4])
    hd=['head','eyeR','eyeL','glasses']; n1=mesh(name,[k for k in M if k not in hd],V(0,0,0)); n2=mesh(name+'Head',hd,NECK)
    if 1:
        orm=np.zeros((2048,2048,3),'u1'); orm[...,2]=255; orm[...,1]=cv2.imread('/tmp/ch/rough.png',0); cv2.imwrite('/tmp/ch/orm.png',cv2.cvtColor(orm,4))
    im=[]
    for f,q in (('albedo.png',92),('normal.png',94),('orm.png',85)):
        d=np.frombuffer(cv2.imencode('.jpg',cv2.imread('/tmp/ch/'+f),[1,q])[1].tobytes(),'u1'); im.append({'bufferView':add(d,None,0),'mimeType':'image/jpeg','name':f[:-4]})
    g={'asset':{'version':'2.0'},'scene':0,'scenes':[{'nodes':[0]}],'nodes':[{'name':name,'mesh':0,'children':[1]},{'name':name+'Head','mesh':1,'translation':NECK.tolist()}],'meshes':meshes,'accessors':accs,'bufferViews':views,'buffers':[{'byteLength':sum(map(len,blobs))}],'images':im,'samplers':[{'magFilter':9729,'minFilter':9987}],'textures':[{'source':i,'sampler':0} for i in range(3)],'materials':[{'name':'person','doubleSided':False,'pbrMetallicRoughness':{'baseColorTexture':{'index':0},'metallicRoughnessTexture':{'index':2},'metallicFactor':0,'roughnessFactor':1},'normalTexture':{'index':1}}]}
    import struct; j=json.dumps(g).encode(); j+=b' '*(-len(j)%4); bb=b''.join(blobs); open(path,'wb').write(struct.pack('<III',0x46546c67,2,28+len(j)+len(bb))+struct.pack('<II',len(j),0x4e4f534a)+j+struct.pack('<II',len(bb),0x4e4942)+bb); print(path,n1,'+',n2,'triangles',(28+len(j)+len(bb))//1024,'KB')
if __name__=='__main__':
    M=build(W); write('/tmp/ch/driver.glb',M,'Sculpted1')
    # the same man in a plain jumper
    a=cv2.imread('/tmp/ch/albedo.png').astype(np.float32)/255; m=cv2.imread('/tmp/ch/mask.png',0)/255.; red=(a[...,2]>1.6*a[...,1])&(a[...,2]>1.6*a[...,0])
    knit=cv2.GaussianBlur(np.random.default_rng(2).normal(size=m.shape).astype(np.float32),(0,0),1.1); knit=1+.05*knit/knit.std()
    top=np.zeros(m.shape,bool); P,I,u,*_=OUT['top']; 
    for t in (u[I]*2048).astype(np.int32): cv2.fillConvexPoly((z:=top.view(np.uint8)),t,1)
    k=cv2.dilate(top.astype(np.uint8),np.ones((5,5)))>0; c=np.array([.42,.22,.07]); p=np.where(m[...,None]>.5,c*knit[...,None],c*.8*(a[...,2:3]/.58)); a=np.where(k[...,None],p,a)
    cv2.imwrite('/tmp/ch/keep.png',cv2.imread('/tmp/ch/albedo.png')); cv2.imwrite('/tmp/ch/albedo.png',(np.clip(a,0,1)*255).astype('u1')); write('/tmp/ch/plain.glb',M,'Sculpted2'); cv2.imwrite('/tmp/ch/albedo.png',cv2.imread('/tmp/ch/keep.png'))
