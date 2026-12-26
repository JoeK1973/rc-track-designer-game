"""The Formula Classic's stock liveries and its template, painted by code. python paint.py <hi.glb> <out folder> [liveries|template] [only these ids]
Every point of the sheet knows where on the car it is (mm: x forward, y left, z up), so a design is a rule in space
and runs on across the panels' joins."""
import sys,os,json,struct,gzip,numpy as np
from PIL import Image,ImageDraw,ImageFilter,ImageFont
import layout as LY
GLB,DST=sys.argv[1:3];WHAT=sys.argv[3] if len(sys.argv)>3 else 'liveries';ONLY=sys.argv[4:]
N=4096;H=2048;SHIFT=17.99;K=N/LY.S;os.makedirs(DST,exist_ok=True)
# ---------------------------------------------------------------- where each point is
def load():
    b=open(GLB,'rb').read();n=struct.unpack('<I',b[12:16])[0];d=json.loads(b[20:20+n]);bin_=b[28+n:];T={'SCALAR':1,'VEC2':2,'VEC3':3}
    def arr(i): a=d['accessors'][i];v=d['bufferViews'][a['bufferView']];return np.frombuffer(bin_,{5126:'f4',5125:'u4',5123:'u2'}[a['componentType']],a['count']*T[a['type']],v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,T[a['type']])
    for m in d['meshes']:
        if m['name']!='Body': continue
        for p in m['primitives']:
            if d['materials'][p['material']]['name']=='ClassicLivery': q=arr(p['attributes']['POSITION'])*1000;return np.c_[q[:,0]-SHIFT,-q[:,2],q[:,1]],arr(p['attributes']['TEXCOORD_0']),arr(p['indices']).reshape(-1,3).astype(int)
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
    X,Y,Zz=x-1.6,y,z-67.2;c=lay(c,a,HE*1.);c=lay(c,b,HE*aa(abs(abs(Y)-5.2)-1.5)*aa(-(Zz-1.5)));c=lay(c,b,HE*aa(abs(Zz+7.4+.12*X)-1.2))
    v=np.maximum(abs(Zz-1.2+.05*X)-4.1,-(X-1.5-.25*abs(Zz-1.2)));c=lay(c,(.8,.8,.82),HE*aa(v-.55));return lay(c,k,HE*aa(v))
def driver(c,a,b):
    X=x+24;A=ay/1.12;c=lay(c,(.035,.035,.04),DR*1.);arm=DR*aa(abs(A-(8.2-.085*(X-20)))-2.7)*aa(X-59);c=lay(c,a,arm);c=lay(c,a,DR*aa(A-5.4)*aa(X-46));c=lay(c,b,DR*aa(abs(A-(4.2-.12*(X-26)))-.8)*aa(X-50));return lay(c,b,DR*aa(abs(A-(8.2-.085*(X-20)))-2.7)*aa(abs(X-56)-3))
def trim(c,wing,accent,hel,hel2):
    """wings and driver, the same way on each"""
    c=lay(c,wing,(FW|RW)*1.);c=lay(c,accent,isp('fendl','fendr')*aa(z-(20.5+.42*(199-x))+3.4));c=lay(c,accent,isp('fwing')*aa(-(x-191)));c=lay(c,accent,isp('rwing')*aa(x+176.6))
    c=lay(c,accent,isp('rendl','rendr')*aa(z-38));return driver(helmet(c,hel,hel2),hel,hel2)
base=lambda col:np.repeat(C(col)[None],len(x),0)
def cowl(k=0.):
    """how far outside the driver's surround and engine cover each point is: they run back to the tail"""
    w=np.interp(x,[-150,-128,-100,-60,-12,16,48,54],[-2,4,13,20,24,24,21,8]);return np.maximum(np.maximum(ay-w-k,56-z-k),x-52-k)
def pod(): return BO*(x<21.6)*(ay>19)*(z<58)
def panel(k=0.):
    """the long dark shape on the side of the tub, below the nose"""
    top=np.interp(x,[21,60,110,150,166],[57,56,54,49.5,45]);return np.maximum(np.maximum(z-top-k,np.interp(x,[21,74,76],[24,24,0])-z-k),np.maximum(x-164-k,18-x))
def club(main,dark,light,mid):
    """the stock scheme: a dark spine and flanks, a light edge, and bars over the nose"""
    c=base(main);d=cowl();c=lay(c,C(light),BO*aa(d-1.7));c=lay(c,C(dark),BO*aa(d))
    e=np.where(x<21.6,(z-(24+.17*(21-x)))*1.,(z-(26+.2*(x-21)))*1.);w=BO*(z<56)*(ay>8)*(x<150);c=lay(c,C(light),w*aa(e-2.6));c=lay(c,C(mid),w*aa(e-1.1));c=lay(c,C(dark),w*aa(e))
    for a0,h,col in((188,5,dark),(179,2.4,light),(108,2.4,light),(99,8,dark),(88,2.4,mid)): c=lay(c,C(col),BO*(x>60)*(z>40)*aa(abs(x+.9*ay-a0)-h/2-.5))
    for a0,h,col in((-60,6,dark),(-70,2.6,light),(-78,6,dark)): c=lay(c,C(col),pod()*(z>34+.17*(21-x))*aa(abs(x-.6*(ay-30)-a0)-h/2))
    return trim(c,C(dark),C(main),C(main),C(light))
def ember():
    """orange and black, after Joe's own car, without anybody's stickers"""
    o,k=C('#ff5a0c'),C('#111114');c=base('#ff5a0c');c=lay(c,k,BO*(z<57)*(ay>8)*aa(panel()))
    # the airbox: a black teardrop with an orange edge, on a black surround that ends in orange
    c=lay(c,k,BO*aa(np.maximum(cowl(1.),-(x+82-.5*ay+.0*z)))*aa(-(x+1e3)));s=np.maximum(cowl(1.),abs(z-(69.5+.035*(x+20)))-1.1+(x>-15)*50);c=lay(c,o,BO*aa(s)*(ay>4))
    c=lay(c,k,BO*aa(((x+52)/50)**2*8+((z-82)/11)**2*8-8)*(z>70.6));c=lay(c,o,BO*(z>70)*aa(-(z-(94.+0*x)))*0)
    # each sidepod's long oval, and the nose's band
    q=np.hypot((np.clip(x,-46,-6)-x),(z-39))-8.6;c=lay(c,k,pod()*(ay>48)*aa(q));c=lay(c,C('#ffb68a'),pod()*(ay>48)*aa(abs(q-1.1)-.35))
    b=np.abs(x-88-.012*ay**2)-9;c=lay(c,k,BO*(z>56)*(x>60)*aa(b));c=lay(c,k,BO*(z>56)*aa(abs(x-(66+.02*ay**2))-1.1)*(x>50))
    c=lay(c,o,BO*(x>21)*(z<24.2)*1.);return driver(helmet(lay(c,k,(FW|RW)*1.),C('#17171b'),C('#ff7a1c')),k,o)
def greenwood():
    """deep green with a cream band round the nose and a cream line down it"""
    g,w,y_=C('#0b4a2b'),C('#efe6cf'),C('#d9b13c');c=base('#0b4a2b');c=lay(c,w,BO*aa(abs(x-176)-7));c=lay(c,y_,BO*aa(abs(abs(x-176)-9)-.6));c=lay(c,w,BO*(z>46)*aa(ay-3.4)*(x<166));c=lay(c,y_,BO*(z>46)*aa(abs(ay-5.2)-.45)*(x<166)*(x>50))
    e=z-(30+.1*(21-x));c=lay(c,w,pod()*(ay>30)*aa(abs(e)-1.5));c=lay(c,y_,pod()*(ay>30)*aa(abs(abs(e)-2.8)-.4));q=np.hypot(x+16,z-42.5)-0;c=lay(c,w,pod()*(ay>50)*aa(q-8));c=lay(c,g,pod()*(ay>50)*aa(abs(q-6.6)-.45))
    return trim(c,g,w,g,w)
def chequer():
    """yellow, breaking into black squares toward the tail"""
    c=base('#ffd21a');k=C('#121214');u=np.floor((x+200)/7.4);v=np.floor(np.where(TOP,y+3.7,z+2)/7.4);h=np.random.default_rng(5).random((80,60));odd=(u+v)%2;f=np.clip((40-x)/150,0,1);on=(odd>0)&(h[(u.astype(int))%80,(v.astype(int)+30)%60]<f*1.5)
    c=lay(c,k,BO*on*(x<48));c=lay(c,k,BO*aa(cowl())*(x>-14));c=lay(c,k,BO*aa(-(x+.7*ay-184)));c=lay(c,C('#ffffff'),BO*aa(abs(x+.7*ay-181.4)-.9));c=lay(c,k,BO*(x>60)*aa(abs(ay-7.)-1.)*(z>44)*(x<176));c=lay(c,C('#d7261e'),BO*(x>21)*(z<27)*1.)
    return trim(c,k,C('#ffd21a'),C('#ffd21a'),k)
def nineties():
    """white with loud brush strokes, as they were painted then"""
    c=base('#f5f6f8');n=noise(XYZ,26,5,3)-.5;f=noise((x*.22,y*1.6,z*1.6),5,9,2)-.5
    for a0,w,sl,col in((40,17,.9,'#12b8b0'),(-22,14,.9,'#7a2bd0'),(-70,12,.9,'#ff2f8e'),(118,13,.9,'#ff2f8e'),(150,8,.9,'#12b8b0')): d=abs(x-sl*(z-40)-a0+20*n)-w+16*f;c=lay(c,C(col),BO*aa(d,.5))
    q=z-(47+5*np.sin(x/5.2)*np.sign(1)+0*x);c=lay(c,C('#ffd400'),BO*SIDE*aa(abs(q)*.72-1.1)*(x<20)*(x>-90));q=ay-(6+3.2*np.sin(x/5.2));c=lay(c,C('#ffd400'),BO*TOP*aa(abs(q)*.8-.9)*(x>56));c=lay(c,C('#1c1c3a'),BO*specks(1100,31,.2,1.2))
    c=lay(c,C('#1c1c3a'),BO*(x>-14)*aa(cowl(-4)));c=trim(c,C('#1c1c3a'),C('#12b8b0'),C('#ff2f8e'),C('#ffd400'));return c
def cobalt():
    """deep blue with yellow edges and a white-hot nose"""
    b,y_,w=C('#0a2fa8'),C('#ffd000'),C('#f7f8fa');c=base('#0a2fa8');t=np.clip((x-110)/90,0,1);c=c+(C('#1d6bff')-c)*t[:,None];c=lay(c,C('#061452'),BO*aa(cowl()));c=lay(c,y_,BO*aa(abs(cowl()-1.1)-1.))
    d=abs(ay)-np.clip((197-x)*.06,0,8);c=lay(c,y_,BO*(z>44)*(x>52)*aa(d-1.4));c=lay(c,w,BO*(z>44)*(x>52)*aa(d));p=z-(22+.2*(21-x));c=lay(c,y_,pod()*(ay>30)*aa(p-1.8));c=lay(c,w,pod()*(ay>30)*aa(p));c=lay(c,y_,BO*(x>21)*aa(z-26));return trim(c,C('#061452'),y_,y_,b)
LIV={'blaze':lambda:club('#1f56d1','#0a1230','#ffffff','#39c6f4'),'venom':lambda:club('#2bbd3e','#0d1a10','#f2fff2','#c9f31d'),'scarlet':lambda:club('#d91f26','#1b0b0d','#ffffff','#ff9a1f'),
 'sunburst':lambda:club('#ffc412','#17130a','#ffffff','#ff6a00'),'silver':lambda:club('#b4bac1','#1d2126','#ffffff','#e0202a'),
 'ember':ember,'greenwood':greenwood,'chequer':chequer,'nineties':nineties,'cobalt':cobalt}
def sheet(c,n=H,back=(.93,.94,.95),pad=10):
    im=np.full((H,H,3),back,'f4');im[IX]=np.clip(c,0,1);return im
def save(id): im=sheet(LIV[id]());Image.fromarray((im*255+.5).astype('u1')).save(f'{DST}/classic_{id}.jpg',quality=90,subsampling=0);print(id)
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
    else: p=(x0,max(4,y0-(80 if w>100 else 62)))
    D.text(p,LY.NAMES[n],font=f,fill=OR)
tx,ty=int(322*K),int(474*K)
D.text((int(196*K),int(345*K)+150),'',font=fs,fill=OR)
for k,t in enumerate(['FORMULA CLASSIC','LIVERY TEMPLATE']): D.text((int(388*K),int(345*K)+k*78),t,font=ImageFont.truetype(F,66),fill=OR)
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
template('Formula Classic template',[('Paint (yours)',None)],True)
# the example: the stock scheme, one colour to a layer
m,k,w_,b_=[LIV_ for LIV_ in((1,0,0),(0,1,0),(0,0,1),(1,1,1))]
hx=lambda t:'#%02x%02x%02x'%tuple(int(v*255) for v in t)
S=club(hx(m),hx(k),hx(w_),hx((0,0,0)));S[vis]=0;R=[np.clip(S[:,i],0,1) for i in range(3)];rest=np.clip(1-sum(R),0,1)*~vis
template('Painted Formula Classic',[('Colour (change me)',rgba((.03,.27,.86),mask(R[0]+vis)*full)),('Black',rgba((.04,.06,.13),mask(R[1])*full)),('White',rgba((1,1,1),mask(R[2])*full)),('Second colour',rgba((.16,.78,.95),mask(rest)*full))],False)
