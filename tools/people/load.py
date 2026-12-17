import json,struct,numpy as np,cv2
b=open('/tmp/ch/c.glb','rb').read(); n=struct.unpack('<I',b[12:16])[0]; g=json.loads(b[20:20+n]); o=20+n+8
def acc(i):
    a=g['accessors'][i]; v=g['bufferViews'][a['bufferView']]; T={5126:('f4',4),5125:('u4',4),5123:('u2',2)}[a['componentType']]; c={'SCALAR':1,'VEC2':2,'VEC3':3}[a['type']]
    return np.frombuffer(b,T[0],a['count']*c,o+v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,c)
raw=[]
for nd in g['nodes'][:12]:
    p=g['meshes'][nd['mesh']]['primitives'][0]
    raw.append([acc(p['attributes']['POSITION'])+np.array(nd['translation']),acc(p['indices']).reshape(-1,3).astype(int),acc(p['attributes']['TEXCOORD_0']).astype(float) if 'TEXCOORD_0' in p['attributes'] else None])
lo=min(r[0][:,1].min() for r in raw); hi=max(r[0][:,1].max() for r in raw); S=1.78/(hi-lo)
for r in raw: r[0]=(r[0]-[0,lo,0])*[-S,S,-S]
for i in (2,4,6,7,8,10):
    r=raw[i]
    if r[2].max()<.07: r[2]=r[2]*16
raw[2][2][:,1]=1-raw[2][2][:,1]
NAMES=dict(shoes=0,rib=1,jumper=2,jeans=3,eyeR=4,eyeL=5,glasses=6,neck=7,head=8,handA=9,bridge=10,handB=11)
def weld(P,I):
    _,f,inv=np.unique(np.round(P*5e4).astype(int),axis=0,return_index=True,return_inverse=True); J=inv.ravel()[I]; ok=(J[:,0]!=J[:,1])&(J[:,1]!=J[:,2])&(J[:,0]!=J[:,2]); return P[f],J[ok]
