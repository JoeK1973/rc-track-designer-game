import hd,numpy as np,cv2; from scipy.spatial import cKDTree; from scipy.optimize import minimize
P,N,I,C=hd.load('66'); H=P[:,1].max(); c=C.astype(int); skin=(c.mean(1)>105)&(c[:,0]-c[:,2]>25)&(c[:,2]>70)&(N[:,2]>-.2)&(P[:,1]>.16*H)&(P[:,1]<.86*H)
F=P[skin].astype(float); S=F[::max(1,len(F)//5000)]; tree=cKDTree(F[::6]); o=np.array([0,H*.6,0]); print(skin.sum())
def rot(th,roll): c,s=np.cos(th),np.sin(th); R=np.array([[c,0,s],[0,1,0],[-s,0,c]]); c,s=np.cos(roll),np.sin(roll); return np.array([[c,-s,0],[s,c,0],[0,0,1]])@R
def cost(v): R=rot(v[0],v[1]); A=(S-o)@R.T; A[:,0]=2*v[2]-A[:,0]; d,_=tree.query(A@R+o); return np.minimum(d,.04).mean()
b=[]
for a in (-.9,-.6,-.35,-.15,.1):
    for r in (-.2,0,.2):
        r_=minimize(cost,(a,r,0),method='Nelder-Mead',options=dict(xatol=1e-3,fatol=1e-6,maxiter=150,initial_simplex=np.array([(a,r,0),(a+.1,r,0),(a,r+.07,0),(a,r,.04)]))); b.append((r_.fun,*r_.x))
b.sort(); print([tuple(np.round(x,3)) for x in b[:5]]); v=b[0][1:]; np.save('al66.npy',np.array(v)); R=rot(v[0],v[1]); Q=(P-o)@R.T+[-v[2],H*.6,0]; NN=N@R.T; out=[]
for ax,sg,d in ((0,1,2),(2,-1,0)):
    im=np.full((1000,1000,3),60,np.uint8); f=NN[:,d]>.1; q=Q[f]; o_=np.argsort(q[:,d]); x=((q[o_,ax]*sg+.5)*999).astype(int); y=((1-q[o_,1])*999).astype(int); k=(x>=0)&(x<1000)&(y>=0)&(y<1000); im[y[k],x[k]]=C[f][o_][k]
    for j in range(10): cv2.line(im,(0,j*100),(999,j*100),(0,255,255),1)
    cv2.line(im,(500,0),(500,999),(255,0,255),1); out.append(im)
cv2.imwrite('/tmp/s/al66.jpg',cv2.cvtColor(np.hstack(out),4))
