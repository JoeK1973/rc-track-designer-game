"""The F1's stock liveries and its template, painted by code. python paint.py <hi.glb> <out folder> [liveries|template] [only these ids]
Every point of the sheet knows where on the car it is (mm: x forward, y left, z up), so a design is a rule in space
and runs on across the panels' joins."""
import sys,os,json,struct,gzip,numpy as np
from PIL import Image,ImageDraw,ImageFilter,ImageFont
import layout as LY
GLB,DST=sys.argv[1:3];WHAT=sys.argv[3] if len(sys.argv)>3 else 'liveries';ONLY=sys.argv[4:]
N=4096;H=2048;SHIFT=18.2;K=N/LY.S;os.makedirs(DST,exist_ok=True)
# ---------------------------------------------------------------- where each point is
def load():
    b=open(GLB,'rb').read();n=struct.unpack('<I',b[12:16])[0];d=json.loads(b[20:20+n]);bin_=b[28+n:];T={'SCALAR':1,'VEC2':2,'VEC3':3}
    def arr(i): a=d['accessors'][i];v=d['bufferViews'][a['bufferView']];return np.frombuffer(bin_,{5126:'f4',5125:'u4',5123:'u2'}[a['componentType']],a['count']*T[a['type']],v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,T[a['type']])
    for m in d['meshes']:
        if m['name']!='Body': continue
        for p in m['primitives']:
            if d['materials'][p['material']]['name']=='F1Livery': q=arr(p['attributes']['POSITION'])*1000;return np.c_[q[:,0]-SHIFT,-q[:,2],q[:,1]],arr(p['attributes']['TEXCOORD_0']),arr(p['indices']).reshape(-1,3).astype(int)
def raster(n):
    f=os.path.join('..','work',f'pos{n}.npz')
    if os.path.exists(f) and os.path.getmtime(f)>os.path.getmtime(GLB): z=np.load(f);return z['p'],z['c']
    P,U,T=load();pos=np.zeros((n,n,3),'f4');cov=np.zeros((n,n),bool);Q=U*n-.5
    for t in T:
        a,b,c=Q[t];x0,y0=np.floor(np.minimum(np.minimum(a,b),c)-.6).astype(int);x1,y1=np.ceil(np.maximum(np.maximum(a,b),c)+.6).astype(int)
        D=(b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
        if abs(D)<1e-9: continue
        x0,y0=max(x0,0),max(y0,0);X,Y=np.meshgrid(np.arange(x0,min(x1+1,n)),np.arange(y0,min(y1+1,n)));w1=((X-a[0])*(c[1]-a[1])-(Y-a[1])*(c[0]-a[0]))/D;w2=((b[0]-a[0])*(Y-a[1])-(b[1]-a[1])*(X-a[0]))/D;w0=1-w1-w2;e=.02
        m=(w0>=-e)&(w1>=-e)&(w2>=-e)
        if m.any(): p=P[t];pos[Y[m],X[m]]=w0[m,None]*p[0]+w1[m,None]*p[1]+w2[m,None]*p[2];cov[Y[m],X[m]]=1
    np.savez(f,p=pos,c=cov);return pos,cov
def spread(img,cov,k):
    """colour carried past each outline, so no gap shows at a join"""
    img=img.copy();cov=cov.copy()
    for i in range(k):
        add=np.zeros_like(img);w=np.zeros(cov.shape,'f4')
        for dy,dx in((0,1),(0,-1),(1,0),(-1,0),(1,1),(1,-1),(-1,1),(-1,-1)):
            c=np.roll(cov,(dy,dx),(0,1));add+=np.roll(img,(dy,dx),(0,1))*c.reshape(c.shape+(1,)*(img.ndim-2));w+=c
        new=(~cov)&(w>0);img[new]=add[new]/w[new].reshape((-1,)+(1,)*(img.ndim-2));cov|=new
    return img,cov
POS,COV=raster(H);PF,CF=spread(POS,COV,10)
IX=np.nonzero(CF);x,y,z=PF[IX].T;ay=abs(y);PX=(IX[1]+.5)/H*LY.S;PY=(IX[0]+.5)/H*LY.S
part=np.full(len(x),-1);NM=list(LY.P)
for i,(n,(l,t,w,h,_)) in enumerate(LY.P.items()): part[(PX>l-2.5)&(PX<l+w+2.5)&(PY>t-2.5)&(PY<t+h+2.5)&(part<0)]=i
isp=lambda *n:np.isin(part,[NM.index(k) for k in n])
FW=isp('fwing','fendl','fendr');RW=isp('rwing','rback','rendl','rendr');HE=isp('hleft','hright','hfront','hback','htop');DR=isp('driver');BO=~(FW|RW|HE|DR)
C=lambda h:np.array([int(h[i:i+2],16)/255 for i in(1,3,5)],'f4')
aa=lambda d,w=.16:np.clip(.5-d/w/2,0,1)              # inside (d<0) of an edge, softened over a fraction of a mm
def lay(c,col,a): return c+(np.asarray(col,'f4')-c)*a[:,None]
rg=np.random.default_rng(7)
def noise(p,s,seed=0,oct=1):
    """smooth noise in space, 0 to 1"""
    out=0;amp=1;tot=0
    for o in range(oct):
        g=np.random.default_rng(seed+o*17).random((48,48,48),'f4');q=np.stack(p,-1)/s*2**o+7.3*o;i=np.floor(q).astype(int);f=q-i;f=f*f*(3-2*f);v=0
        for a in(0,1):
            for b in(0,1):
                for e in(0,1): v=v+g[(i[:,0]+a)%48,(i[:,1]+b)%48,(i[:,2]+e)%48]*np.where(a,f[:,0],1-f[:,0])*np.where(b,f[:,1],1-f[:,1])*np.where(e,f[:,2],1-f[:,2])
        out=out+v*amp;tot+=amp;amp*=.5
    return out/tot
XYZ=(x,y,z)
def specks(density,seed,rmin,rmax,area=None):
    """drops of paint: how far inside one each point is"""
    r=np.random.default_rng(seed);sc=[H/LY.S];im=Image.new('L',(H*2,H*2));D=ImageDraw.Draw(im);k=H*2/LY.S
    for _ in range(density):
        a,b=r.random(2)*LY.S;R=rmin+(rmax-rmin)*r.random()**5;e=1+.5*r.random();D.ellipse([(a-R)*k,(b-R*e)*k,(a+R)*k,(b+R*e)*k],fill=255)
        if R>rmax*.55:
            for _ in range(5): g=r.random()*6.28;q=R*(1.3+r.random());s=R*.22;D.ellipse([(a+q*np.cos(g)-s)*k,(b+q*np.sin(g)-s)*k,(a+q*np.cos(g)+s)*k,(b+q*np.sin(g)+s)*k],fill=255)
    return np.asarray(im.resize((H,H),Image.BOX),'f4')[IX]/255
def tri(pts,side):
    """a triangle seen from the side (x,z) or above (x,y), as a sticker"""
    u,v={'s':(x,z),'t':(x,ay)}[side];d=-9e9;c=np.mean(pts,0)
    for (a,b),(e,f) in zip(pts,pts[1:]+pts[:1]):
        n=np.array([f-b,a-e],float);n/=np.hypot(*n);k=(u-a)*n[0]+(v-b)*n[1];k=k if (c[0]-a)*n[0]+(c[1]-b)*n[1]<0 else -k;d=np.maximum(d,k)
    return aa(d)
SIDE=isp('left','right');TOP=isp('top')
def helmet(c,a,b,k=(.05,.05,.06)):
    """shell colour a, bands b, a dark visor"""
    X,Y,Zz=x-25.4,y,z-65.4;c=lay(c,a,HE*1.);c=lay(c,b,HE*aa(abs(abs(Y)-5.2)-1.5)*aa(-(Zz-1.5)));c=lay(c,b,HE*aa(abs(Zz+7.4+.12*X)-1.2))
    v=np.maximum(abs(Zz-1.2+.05*X)-4.1,-(X-1.5-.25*abs(Zz-1.2)));c=lay(c,(.8,.8,.82),HE*aa(v-.55));return lay(c,k,HE*aa(v))
def driver(c,a,b):
    c=lay(c,(.035,.035,.04),DR*1.);arm=DR*aa(abs(ay-(8.2-.085*(x-20)))-2.7)*aa(x-59);c=lay(c,a,arm);c=lay(c,a,DR*aa(ay-5.4)*aa(x-46));c=lay(c,b,DR*aa(abs(ay-(4.2-.12*(x-26)))-.8)*aa(x-50));return lay(c,b,DR*aa(abs(ay-(8.2-.085*(x-20)))-2.7)*aa(abs(x-56)-3))
def trim(c,wing,accent,hel,hel2):
    """wings and driver, the same way on each"""
    c=lay(c,wing,(FW|RW)*1.);c=lay(c,accent,isp('fendl','fendr')*aa(-(z-37.5)));c=lay(c,accent,isp('rendl','rendr')*aa(-(z-(77-.35*(x+165)))))
    c=lay(c,accent,isp('fwing')*aa(-(ay-70)-0*x)*aa(-(x-(196-.0*ay))));c=lay(c,accent,isp('rwing')*aa(x+196.5));return driver(helmet(c,hel,hel2),hel,hel2)
base=lambda col:np.repeat(C(col)[None],len(x),0)
fin=lambda s:z-(62+s*0)
def club(main,dark,light,mid):
    """the stock scheme: colour over dark, a light flash between, and arrows on the nose"""
    c=base(main);e=26+15*np.clip((60-x)/160,0,1)**1.3+2.5*np.clip((x-90)/60,0,1);d=z-e       # the line along the side
    d=np.where(TOP&(ay<30)&(x<60),9,d);c=lay(c,C(light),BO*aa(d-3.2));c=lay(c,C(mid),BO*aa(d-1.4));c=lay(c,C(dark),BO*aa(d))
    # the spine, dark, with a light edge
    s=ay-(3.4+.10*np.clip(8-x,0,200)*1.)-0*z;s=np.maximum(s,x-9);s=np.maximum(s,-(z-(50.5)));c=lay(c,C(light),BO*aa(s-1.5));c=lay(c,C(dark),BO*aa(s))
    # chevrons down the nose
    for k,(a0,w,col) in enumerate([(196,9,dark),(181,4,light),(112,5,light),(102,10,dark),(88,3,mid)]): q=x+1.1*ay;c=lay(c,C(col),BO*(x>76)*aa(abs(q-a0)-w/2)*(z>22))
    # slashes on the tail
    for a0,w,col in((-112,7,dark),(-124,3.5,light),(-133,7,dark)): c=lay(c,C(col),BO*TOP*(ay>13)*aa(abs(x-.75*ay+25-a0)-w/2)*(x<-84))
    return trim(c,C(dark),C(main),C(main),C(light))
def speckle():
    """grey, spattered black, with blue and red triangles: after a car of Joe's, without its stickers"""
    c=base('#a9abae');n=noise(XYZ,60,3,3);c=c*(1+.10*(n[:,None]-.5))
    red,blue=C('#d8482a'),C('#4db6e6')
    for s,p,q in((red,'s',[(82,22),(44,31),(62,46)]),(red,'s',[(-60,13),(-88,10),(-80,24)]),(red,'s',[(196,24),(150,29),(150,38)]),(red,'s',[(23,38),(0,30),(6,46)]),
        (blue,'s',[(44,11),(4,20),(-2,11)]),(blue,'s',[(-30,46),(-44,28),(-22,30)]),(blue,'s',[(128,56),(96,58),(104,42)]),
        (red,'t',[(5,46),(-12,30),(6,29)]),(red,'t',[(-92,13),(-142,34),(-100,21)]),(blue,'t',[(-28,31),(-88,28),(-52,39)]),(blue,'t',[(150,6),(120,22),(125,8)]),(blue,'t',[(-66,58),(-44,68),(-70,69)])):
        c=lay(c,s,BO*(SIDE if p=='s' else TOP)*tri(q,p))
    c=lay(c,blue,BO*aa(-(x-196+.25*ay)));c=lay(c,blue,BO*aa(-(z-(88+.12*(x)))) *(x<20)*(x>-34))
    c=lay(c,C('#17181a'),BO*specks(5200,4,.22,1.5));c=lay(c,C('#17181a'),BO*(z>56)*(x<8)*np.clip((noise((x*.5+z*.4,y,z*.9),5.5,9,3)-.60)*9,0,1)*np.clip((-(x)+5)/30,0,1))
    c=lay(c,C('#101114'),(FW|RW)*1.);c=lay(c,C('#e07b28'),isp('rwing')*aa(abs(x+192)-1.1));return driver(helmet(c,C('#f2f4f5'),blue),C('#3aa9de'),C('#1d3fc0'))
def arrow():
    """white and navy with a hot orange dart along it"""
    c=base('#f4f5f6');nv,o=C('#0d1f4f'),C('#ff5a14');q=z-(20+.17*(x+100)*(x<120)+.0*x);c=lay(c,nv,BO*aa(z-(12+.22*np.clip(x+97,0,200))));e=abs(z-(30-.045*(x-10)))-np.clip((150-x)*.055,0,11)*(x>-97);c=lay(c,nv,BO*SIDE*aa(e-1.6)*(x<150)*(z<52));c=lay(c,o,BO*SIDE*aa(e)*(x<150)*(z<52))
    s=ay-np.clip((214-x)*.045,0,9.5);c=lay(c,nv,BO*TOP*aa(s-1.8)*(x>72));c=lay(c,o,BO*TOP*aa(s)*(x>72))
    f=z-(58+.30*(x+100));c=lay(c,nv,BO*(x<9)*(ay<22)*aa(-f)*(z>50));c=lay(c,o,BO*(x<9)*(ay<22)*aa(abs(f+1.6)-1.4)*(z>50));c=lay(c,o,BO*TOP*(x<-128)*aa(-(ay-12)));c=lay(c,nv,BO*TOP*(x<-121)*(x>-128)*aa(-(ay-12)));return trim(c,nv,o,C('#ffffff'),o)
def gold():
    """black with fine gold lines, like the pinstriped cars of the seventies"""
    g=C('#d9a944');c=base('#0c0c0f')
    for d in(z-(13+.04*(x+97)),z-(16+.04*(x+97)),abs(ay-30-.02*x)*1.+(z<46)*50+(x>5)*50,abs(ay-(12.5-.02*(x-75)))+(x<74)*50+(z<30)*50,abs(ay-(4+.13*np.clip(6-x,0,200)))+(z<51)*50+(x>4)*50): c=lay(c,g,BO*aa(abs(d)-.55))
    c=lay(c,g,BO*aa(abs(x+.9*ay-192)-.7));c=lay(c,g,BO*aa(-(x+.9*ay-197)));c=lay(c,g,BO*SIDE*aa(abs(z-(47-.0*x))-.55)*(x>-90)*(x<10)*0);c=lay(c,g,BO*(z>88+.2*x)*(x<20)*(x>-30)*1.);c=trim(c,C('#0c0c0f'),g,C('#0c0c0f'),g);return c
def aurora():
    """deep violet to green, flowing"""
    w=x*.9+22*np.sin(z/17+ay/21)+26*(noise(XYZ,48,21,3)-.5);t=np.clip((w+150)/360,0,1);st=np.array([0,.25,.45,.62,.8,1]);co=np.array([C(k) for k in('#12f0a0','#0fb9c9','#2a50e0','#6a22d0','#c21fb0','#ff3d8a')]);c=np.stack([np.interp(t,st,co[:,i]) for i in range(3)],-1).astype('f4')
    r=np.sin(w/7.5+6*noise(XYZ,30,5,2));c=lay(c,(1,1,1),BO*np.clip((r-.93)*14,0,1)*.55);k=z-(12+7*np.sin(x/38));c=lay(c,C('#0a0a22'),BO*aa(k-0*x));c=lay(c,C('#e9fff8'),BO*aa(abs(k-1)-.6));c=lay(c,(1,1,1),BO*specks(900,12,.15,.5)*.8)
    c=lay(c,C('#0a0a22'),(FW|RW)*1.);c=lay(c,C('#12f0a0'),isp('fendl','fendr')*aa(-(z-36)));c=lay(c,C('#ff3d8a'),isp('rwing')*aa(x+196));c=lay(c,C('#ff3d8a'),isp('rendl','rendr')*aa(-(z-(77-.35*(x+165)))));return driver(helmet(c,C('#6a22d0'),C('#12f0a0')),C('#2a1a70'),C('#12f0a0'))
def retro():
    """cream with three warm stripes over the top"""
    c=base('#f3ead6')
    for i,k in enumerate(('#7a1f2b','#e2502a','#f5a623')): 
        a=3+i*4.2;c=lay(c,C(k),BO*(TOP|(z>50))*aa(np.maximum(abs(ay-a-1.8)-1.7,-(x-72)))) ;q=z-(12+.0*x+i*5.2);c=lay(c,C(k),BO*SIDE*aa(abs(q-1.8-np.clip((x-20)*.16,0,20))-2.1)*(x<118))
        c=lay(c,C(k),BO*(x<9)*(ay<24)*(z>50)*aa(abs(z-(62+.42*(x+60)+i*6.4))-2.6))
    c=lay(c,C('#7a1f2b'),BO*aa(-(x+.2*ay-202)));c=trim(c,C('#7a1f2b'),C('#f5a623'),C('#f3ead6'),C('#e2502a'));return c
LIV={'blaze':lambda:club('#1f56d1','#0a1230','#ffffff','#39c6f4'),'venom':lambda:club('#2bbd3e','#0d1a10','#f2fff2','#c9f31d'),'scarlet':lambda:club('#d91f26','#1b0b0d','#ffffff','#ff9a1f'),
 'sunburst':lambda:club('#ffc412','#17130a','#ffffff','#ff6a00'),'silver':lambda:club('#b4bac1','#1d2126','#ffffff','#e0202a'),
 'speckle':speckle,'dart':arrow,'pinstripe':gold,'aurora':aurora,'retro':retro}
def sheet(c,n=H,back=(.93,.94,.95),pad=10):
    im=np.full((H,H,3),back,'f4');im[IX]=np.clip(c,0,1);return im
def save(id): im=sheet(LIV[id]());Image.fromarray((im*255+.5).astype('u1')).save(f'{DST}/f1_{id}.jpg',quality=90,subsampling=0);print(id)
if WHAT=='liveries':
    for id in ONLY or LIV: save(id)
    sys.exit()
# ================================================================ the template
def rle(ch):
    """PackBits, as PSD wants it: runs in lines"""
    rows=[]
    for r in ch:
        n=len(r);e=np.flatnonzero(np.diff(r))+1;s=np.r_[0,e];l=np.diff(np.r_[s,n]);o=bytearray();lit=bytearray()
        def flush():
            for i in range(0,len(lit),128): q=lit[i:i+128];o.append(len(q)-1);o.extend(q)
            lit.clear()
        for a,k in zip(s.tolist(),l.tolist()):
            v=int(r[a])
            if k<3: lit.extend([v]*k);continue
            flush()
            while k>0:
                q=min(k,128)
                if q==1: lit.append(v)
                else: o.append(257-q);o.append(v)
                k-=q
        flush();rows.append(bytes(o))
    return struct.pack('>H',1)+b''.join(struct.pack('>H',len(q)) for q in rows)+b''.join(rows),rows
def psd(path,layers,whole):
    """layers bottom first: (name, RGBA or None, kind) with kind '' or 'open' (a group's end marker) or 'group'"""
    rec=b'';data=b''
    for name,a,kind in layers:
        if a is None or not a[...,3].any(): t=l=b=r=0;chs=[(k,struct.pack('>H',0)) for k in(-1,0,1,2)]
        else:
            ys,xs=np.nonzero(a[...,3]);t,b,l,r=ys.min(),ys.max()+1,xs.min(),xs.max()+1;q=a[t:b,l:r];chs=[(k,rle(q[...,j])[0]) for k,j in((-1,3),(0,0),(1,1),(2,2))]
        ex=struct.pack('>I',0)*2;nm=name.encode('ascii')[:255];p=bytes([len(nm)])+nm;p+=b'\0'*(-len(p)%4);ex+=p
        u=name.encode('utf-16-be');u=struct.pack('>I',len(name))+u;u+=b'\0'*(-len(u)%4);ex+=b'8BIMluni'+struct.pack('>I',len(u))+u
        if kind: ex+=b'8BIMlsct'+struct.pack('>I',4)+struct.pack('>I',{'open':3,'group':1}[kind])
        rec+=struct.pack('>iiii',t,l,b,r)+struct.pack('>H',4)+b''.join(struct.pack('>hI',k,len(d)) for k,d in chs)+b'8BIMnorm'+bytes([255,0,8 if not kind else 24,0])+struct.pack('>I',len(ex))+ex;data+=b''.join(d for _,d in chs)
    info=struct.pack('>h',len(layers))+rec+data;info+=b'\0'*(-len(info)%4);lm=struct.pack('>I',len(info))+info+struct.pack('>I',0);rows=[rle(whole[...,k])[1] for k in range(3)]
    img=struct.pack('>H',1)+b''.join(struct.pack('>H',len(q)) for c in rows for q in c)+b''.join(q for c in rows for q in c)
    out=b'8BPS'+struct.pack('>H6xHIIHH',1,3,N,N,8,3)+struct.pack('>I',0)*2+struct.pack('>I',len(lm))+lm+img
    with open(path+'.gz','wb') as f: f.write(gzip.compress(out,9,mtime=0));print(os.path.basename(path),len(out)//1000,'kB, packed',os.path.getsize(path+'.gz')//1000)
def big(m): return np.asarray(Image.fromarray((np.clip(m,0,1)*255).astype('u1')).resize((N,N),Image.BICUBIC),'f4')/255
def rgba(col,a): o=np.zeros((N,N,4),'u1');a=(np.clip(a,0,1)*255+.5).astype('u1');o[a>0,:3]=(np.asarray(col)*255+.5).astype('u1') if np.ndim(col)==1 else (np.clip(col[a>0],0,1)*255+.5).astype('u1');o[...,3]=a;return o
def over(b,l): a=l[...,3:].astype('f4')/255;return b*(1-a)+l[...,:3]*a
# solid outlines: holes are kept, pinholes closed
cl=Image.fromarray((COV*255).astype('u1')).filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.MinFilter(3));body=big(np.asarray(cl,'f4')/255);body=np.clip((body-.5)*3+.5,0,1)
out_=np.asarray(Image.fromarray((body*255).astype('u1')).filter(ImageFilter.MaxFilter(25)),'f4')/255
full=np.zeros((H,H),'f4');full[IX]=1;full=np.clip(big(full)*2,0,1)
bm=Image.fromarray((body*255).astype('u1'));ln=np.asarray(bm.filter(ImageFilter.MaxFilter(5)),'f4')/255-np.asarray(bm.filter(ImageFilter.MinFilter(5)),'f4')/255
Zr=np.zeros(len(x),'f4');hc=lay(np.repeat(Zr[:,None],3,1),0,Zr);h1=helmet(np.full((len(x),3),.5,'f4'),(.5,.5,.5),(.5,.5,.5));vis=((abs(h1-.5)).max(1)>.01)&HE;h2=h1.copy();h2[~vis]=.05
def grow(v): im=np.zeros((H,H,3),'f4');im[IX]=v;return np.stack([big(im[...,k]) for k in range(3)],-1)
def mask(v): im=np.zeros((H,H),'f4');im[IX]=v;return big(im)
visor=rgba(grow(h2),mask(vis*1.)*full)
F=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','..','assets','fonts','Rajdhani-Bold.ttf');fb,fs,ft=[ImageFont.truetype(F,s) for s in(84,42,26)];OR=(255,140,30,255)
im=Image.new('RGBA',(N,N));D=ImageDraw.Draw(im)
for n,(l,t,w,h,_) in LY.P.items():
    ys,xs=np.nonzero(body[int(t*K):int((t+h)*K),int(l*K):int((l+w)*K)]>.5);x0=int(l*K)+xs.min();y0=int(t*K)+ys.min();f=fs if w>100 else ft
    if n in('left','right'): p=(int((l+2)*K),int((t+(2))*K))
    elif n=='top': p=(int((l+2)*K),int((t+4)*K))
    elif n=='rback': p=(int(l*K),int((t+h+2)*K))
    else: p=(x0,max(4,y0-(64 if w>100 else 44)))
    D.text(p,LY.NAMES[n],font=f,fill=OR)
tx,ty=int(322*K),int(474*K)
D.text((int(196*K),int(345*K)+150),'',font=fs,fill=OR)
for k,t in enumerate(['1:10 F1 MODERN','LIVERY TEMPLATE']): D.text((int(388*K),int(345*K)+k*78),t,font=ImageFont.truetype(F,66),fill=OR)
note='Paint on the layers between "Body (white)" and "Visor".\nEach piece is a panel of the car as you see it.\nHide the GUIDES group before you save your PNG.'
D.text((int(8*K),int(462*K)),note,font=ft,fill=(220,224,232,255))
labels=np.array(im);SH=(38,40,46);white=rgba((.953,.961,.973),full);lines=rgba((.06,.08,.11),ln);bg=np.empty((N,N,4),'u1');bg[...,:3]=SH;bg[...,3]=255
def flat(ls,s):
    o=np.empty((N,N,3),'f4');o[:]=s
    for l in ls: o=over(o,l)
    return np.clip(o+.5,0,255).astype('u1')
def template(name,paint,png_guides):
    w=flat([white]+[a for _,a in paint if a is not None]+[visor]+([lines,labels]),SH);L=[('Background',bg,''),('Body (white)',white,'')]
    L+=[(n,a,'') for n,a in paint] if len(paint)==1 else [('</Layer group>',None,'open')]+[(n,a,'') for n,a in paint]+[('PAINT',None,'group')]
    L+=[('Stickers',None,''),('Visor',visor,''),('</Layer group>',None,'open'),('Outlines',lines,''),('Labels',labels,''),('GUIDES - hide before saving',None,'group')];psd(os.path.join(DST,name+'.psd'),L,w)
    Image.fromarray(w if png_guides else flat([white]+[a for _,a in paint]+[visor],(243,245,248))).save(os.path.join(DST,name+'.png'),optimize=True)
template('F1 template',[('Paint (yours)',None)],True)
# the example: the stock scheme, one colour to a layer
m,k,w_,b_=[LIV_ for LIV_ in((1,0,0),(0,1,0),(0,0,1),(1,1,1))]
hx=lambda t:'#%02x%02x%02x'%tuple(int(v*255) for v in t)
S=club(hx(m),hx(k),hx(w_),hx((0,0,0)));S[vis]=0;R=[np.clip(S[:,i],0,1) for i in range(3)];rest=np.clip(1-sum(R),0,1)*~vis
template('Painted F1',[('Colour (change me)',rgba((.03,.27,.86),mask(R[0]+vis)*full)),('Black',rgba((.04,.06,.13),mask(R[1])*full)),('White',rgba((1,1,1),mask(R[2])*full)),('Second colour',rgba((.16,.78,.95),mask(rest)*full))],False)
