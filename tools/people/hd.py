import json,struct,numpy as np,cv2,sys
from scipy.spatial import cKDTree
from scipy.optimize import minimize
def load(n):
    b=open(f'/tmp/ch/h{n}.glb','rb').read(); k=struct.unpack('<I',b[12:16])[0]; g=json.loads(b[20:20+k]); o=20+k+8; A=g['accessors']
    def acc(i,t,c): a=A[i]; v=g['bufferViews'][a['bufferView']]; return np.frombuffer(b,t,a['count']*(c if a['type']!='SCALAR' else 1),o+v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,c)
    p=g['meshes'][0]['primitives'][0]; a=p['attributes']; P=acc(a['POSITION'],'f4',3)+np.array(g['nodes'][0]['translation'],'f4'); I=acc(p['indices'],{5125:'u4',5123:'u2'}[A[p['indices']]['componentType']],3)
    t=cv2.cvtColor(cv2.imread(f'/tmp/ch/h{n}_1.jpg'),4); u=acc(a['TEXCOORD_0'],'f4',2); m=np.clip((u*t.shape[0]).astype(int),0,t.shape[0]-1); return P,acc(a['NORMAL'],'f4',3),I,t[m[:,1],m[:,0]]
if __name__=='__main__':
    for n in sys.argv[1:]:
        P,N,I,C=load(n); H=P[:,1].max(); print(n,len(P),'tex',cv2.imread(f'/tmp/ch/h{n}_1.jpg').shape)
        S=P[P[:,1]>H*(.50 if n=='52' else .42)][::400].astype(float); T=P[P[:,1]>H*.36][::40].astype(float)
        def cost(v):
            th,roll,x0=v; c,s=np.cos(th),np.sin(th); R=np.array([[c,0,s],[0,1,0],[-s,0,c]]); c,s=np.cos(roll),np.sin(roll); R=np.array([[c,-s,0],[s,c,0],[0,0,1]])@R
            A=(S-[0,H*.6,0])@R.T; A[:,0]=2*x0-A[:,0]; d,_=tree.query((A@R)+[0,H*.6,0]); return np.minimum(d,.05).mean()
        tree=cKDTree(T); best=min((minimize(cost,(a,0,0),method='Nelder-Mead',options=dict(xatol=1e-3,fatol=1e-6,initial_simplex=np.array([(a,0,0),(a+.1,0,0),(a,.05,0),(a,0,.03)]))) for a in (-.5,-.25,0,.25,.5)),key=lambda r:r.fun)
        print(n,'yaw %.1f roll %.1f x0 %.3f cost %.4f'%(np.degrees(best.x[0]),np.degrees(best.x[1]),best.x[2],best.fun)); np.save(f'al{n}.npy',best.x)
        th,roll,x0=best.x; c,s=np.cos(th),np.sin(th); R=np.array([[c,0,s],[0,1,0],[-s,0,c]]); c,s=np.cos(roll),np.sin(roll); R=np.array([[c,-s,0],[s,c,0],[0,0,1]])@R; Q=(P-[0,H*.6,0])@R.T+[-x0,H*.6,0]; NN=N@R.T
        # straight-on pictures with a ruler
        out=[]
        for ax,sg,d in ((0,1,2),(2,-1,0)):
            im=np.full((1000,1000,3),60,np.uint8); f=(NN[:,d]>.1); q=Q[f]; col=C[f]; o_=np.argsort(q[:,d]); x=((q[o_,ax]*sg+.5)*999).astype(int); y=((1-q[o_,1])*999).astype(int); k=(x>=0)&(x<1000)&(y>=0)&(y<1000); im[y[k],x[k]]=col[o_][k]
            for j in range(0,10): cv2.line(im,(0,j*100),(999,j*100),(0,255,255),1); cv2.putText(im,'%.1f'%(1-j/10),(2,j*100+14),0,.5,(0,255,0),1); cv2.line(im,(j*100,0),(j*100,999),(0,120,120),1)
            cv2.line(im,(500,0),(500,999),(255,0,255),1); out.append(im)
        cv2.imwrite(f'/tmp/s/al{n}.jpg',cv2.cvtColor(np.hstack(out),4))
