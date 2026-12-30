"""The 1:5 four-wheel drive hatchback's stock liveries and its template, painted by code. python paint.py <hi.glb> <out folder> [liveries|template] [only these ids]
Every point of the sheet knows where on the car it is (mm: x forward, y left, z up), so a design is a rule in space
and runs on across the panels' joins."""
import sys,os,json,struct,gzip,numpy as np
from PIL import Image,ImageDraw,ImageFilter,ImageFont
import layout as LY
from regions import regions,inpoly,curve,lamp,GRILLE,MOUTH,CHEEK,SCOOP,DOOR,QUARTER
GLB,DST=sys.argv[1:3];WHAT=sys.argv[3] if len(sys.argv)>3 else 'liveries';ONLY=sys.argv[4:]
N=4096;H=2048;SHIFT=10.2;K=N/LY.S;os.makedirs(DST,exist_ok=True)
# ---------------------------------------------------------------- where each point is
def load():
    b=open(GLB,'rb').read();n=struct.unpack('<I',b[12:16])[0];d=json.loads(b[20:20+n]);bin_=b[28+n:];T={'SCALAR':1,'VEC2':2,'VEC3':3}
    def arr(i): a=d['accessors'][i];v=d['bufferViews'][a['bufferView']];return np.frombuffer(bin_,{5126:'f4',5125:'u4',5123:'u2'}[a['componentType']],a['count']*T[a['type']],v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,T[a['type']])
    for m in d['meshes']:
        if m['name']!='Body': continue
        for p in m['primitives']:
            if d['materials'][p['material']]['name']=='Hatch5Livery': q=arr(p['attributes']['POSITION'])*1000;return np.c_[q[:,0]-SHIFT,-q[:,2],q[:,1]],arr(p['attributes']['TEXCOORD_0']),arr(p['indices']).reshape(-1,3).astype(int)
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
SIDE=isp('left','right');TOP=isp('top')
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
_D=np.load(os.path.join('..','work','shell.npz'));GLASS,HOLE,DARK=regions(x,y,z,_D['ex'],_D['ey'])
K_=(.035,.037,.042)
def mesh_(c,a,u,v,s,m,line=(.6,.61,.63)):
    """honeycomb over the part a"""
    q=np.full(len(u),9e9)
    for ox,oy in((0,0),(s*1.5,s*.866)): du=(u-ox+s*1.5)%(3*s)-1.5*s;dv=(v-oy+s*.866)%(1.732*s)-.866*s;du,dv=abs(du),abs(dv);q=np.minimum(q,np.maximum(dv,du*.866+dv*.5))
    c=lay(c,K_,a);return lay(c,line,a*aa(-(q-s*.866+m),.5))
LAMPD,lu,lv=lamp(x,ay,z)
FR=x>300;gr=np.where(FR&(z<140),inpoly(GRILLE,y,z),99);mo=np.where(FR&(z<92),inpoly(MOUTH,y,z)-4,99);ch=np.where(FR&(z<92),inpoly(CHEEK,ay,z),99);sc=np.where((z>140)&(x>300),inpoly(SCOOP,x,y),99)
def rbox(u,v,a,b,c,d,r): p=abs(u-(a+b)/2)-(b-a)/2+r;q=abs(v-(c+d)/2)-(d-c)/2+r;return np.hypot(np.maximum(p,0),np.maximum(q,0))+np.minimum(np.maximum(p,q),0)-r
RR=np.where(x<-300,rbox(ay,z,113,143,104,156,9),99)                                                  # tail lamps
belt=np.interp(x,[-366,-298,-125,0,100,141,160,190,210],[176,190,188.5,180.5,174,172.5,172,174,160])  # where the cabin stands on the body
arch=np.minimum(np.hypot(x-255,z-63.5),np.hypot(x+255,z-63.5))-89.5;ARCH=np.maximum(arch,(150-ay))
def trim(c,led=(1,1,.95),bar=(.8,.02,.03)):
    """lamps, grilles and window frames: the same on each"""
    c=lay(c,K_,aa(GLASS-4.5,.6))
    for d,fr,s_,w in((gr,7,5.2,.75),(mo,2.5,5.2,.75),(ch,2.5,5.2,.75)): c=lay(c,K_,aa(d-fr,.6));c=mesh_(c,aa(d+1,.6),y,z,s_,w,(.42,.43,.45))
    c=lay(c,(.8,.81,.83),aa(abs(gr-4)-1.3,.5));c=lay(c,(.012,.012,.013),aa(sc,.6))
    c=lay(c,K_,aa(LAMPD-3.2,.6));c=lay(c,(.82,.83,.85),aa(abs(LAMPD-.2)-1.5,.5));q=np.hypot(lu,lv);inn=LAMPD<-1.3
    c=lay(c,(.5,.52,.55),aa(LAMPD+1.3,.5));c=lay(c,(.16,.17,.19),inn*aa(abs(q-22)-1.2,.5));c=lay(c,led,inn*aa(np.hypot(lu,lv-5)-13.5,.6));c=lay(c,(.72,.76,.82),inn*aa(np.hypot(lu,lv-5)-8,.6));c=lay(c,(1,.6,.1),inn*aa(np.hypot(lu,(lv+20)*1.4)-6.5,.6))
    c=lay(c,K_,aa(RR-3,.6));c=lay(c,(.8,.81,.83),aa(abs(RR-.6)-1.1,.5));c=lay(c,bar,aa(RR+1,.6));c=lay(c,(1,.62,.15),aa(np.maximum(RR+3,abs(z-119)-5),.6));c=lay(c,(.95,.95,.95),aa(np.maximum(RR+3,abs(z-111)-2.4),.6))
    c=lay(c,K_,(x<-300)*aa(rbox(y,z,-92,92,20,50,8),.6))
    for q in (np.where(SIDE&(z<belt-6)&(z>18),abs(x+119+.0*z)-.45,99),np.where(SIDE&(z<belt-6)&(z>18),abs(x-126)-.45,99),np.where((x<-300)&(z>56),abs(rbox(y,z,-100,100,58,196,16))-.45,99)): c=lay(c,c*.45,aa(q,.5))
    return c
base=lambda col:np.repeat(C(col)[None],len(x),0)
OVER=TOP|(ay<118)                                                                                     # what a stripe along the car runs over
def glasshouse(c,col='#101114'):
    """the pillars and the rail over the doors, all one dark band as on the real one"""
    return lay(c,C(col),(ay>85)*aa(np.maximum(belt-z,z-np.interp(x,[-330,-294,-170,0,40,62,84,112,141],[226,241,252.5,252,247,242,224,197,174])),.6)*(x<168)*(x>-352)+0)
def roof(c,col): return lay(c,C(col),aa(np.interp(x,[-330,-313,-294,-170,0,40,62,84],[226,230,241,252.5,252,247,242,300])-z,.6)*(x<72))
def stripes(c,col,edge=None,a=16.,b=48.,rear=True):
    """a pair of stripes from the nose over the roof"""
    t=OVER*((x>-300)|rear)*(z>12);
    if edge: c=lay(c,C(edge),t*aa(abs(ay-(a+b)/2)-(b-a)/2-2.4,.6))
    return lay(c,C(col),t*aa(abs(ay-(a+b)/2)-(b-a)/2,.6))
def arches(c,col='#141518'): c=lay(c,C(col),aa(ARCH,.6));c=lay(c,C(col),aa(np.maximum(z-20,-x+300),.6));return c
def chequer(c,z0,n,s,a='#ffffff',b='#111113',x0=-168,x1=168):
    m=SIDE*(ay>120)*aa(rbox(x,z,x0,x1,z0,z0+n*s,.1),.4);k=(np.floor(x/s)+np.floor((z-z0)/s))%2;return lay(c,np.where(k[:,None]>0,C(a),C(b)),m)
def disc(c,cx,cz,r,col='#ffffff',edge='#111113'): q=np.hypot(x-cx,z-cz)-r;m=SIDE*(ay>120);c=lay(c,C(edge),m*aa(q-3,.6));return lay(c,C(col),m*aa(q,.6))
def club(main,dark,light,mid):
    """the stock scheme: the roof and glasshouse dark, twin stripes, and a chequered sill"""
    c=base(main);c=glasshouse(c,dark);c=roof(c,light);c=stripes(c,light,mid);t=OVER*(z>255);c=lay(c,C(main),t*aa(abs(ay-32)-16,.6));c=lay(c,C(mid),t*aa(abs(abs(ay-32)-17.2)-1.2,.6))
    e=z-np.interp(x,[-385,-120,120,405],[62,50,46,46]);s=SIDE*(ay>110)*(abs(x)<260);c=lay(c,C(mid),s*aa(e-2.5,.6));c=lay(c,C(dark),s*aa(e,.6));c=arches(c,dark);return trim(c)
def rally():
    """red with a white roof and stripes, chequered sills and plain roundels"""
    c=glasshouse(base('#d3121b'));c=roof(c,'#f6f7f8');c=stripes(c,'#f6f7f8',None,3.,38.);t=OVER*(z>252);c=lay(c,C('#d3121b'),t*aa(abs(ay-20.5)-17.5,.6));c=disc(c,66,118,38);c=chequer(c,34,3,9);return trim(arches(c))
def wasp():
    """yellow with black stripes over the top"""
    c=glasshouse(base('#ffc60a'),'#33363b');c=stripes(c,'#111214',None,4.,40.);c=disc(c,64,116,40,'#ffffff','#5b5f66');c=chequer(c,32,3,10);return trim(arches(c))
def tiger():
    """bright blue with torn silver stripes running back from each wheel, and a dark roof with pale bars"""
    c=glasshouse(base('#0f5fd6'));u=x+.35*z+7*np.sin(z/11.)+5*np.sin(z/5.3+x/31.);w=noise(XYZ,26,3,2);s=SIDE|(TOP&(ay>110));f=np.maximum(np.clip(1-abs(x-185)/125,0,1),np.clip(1-abs(x+225)/135,0,1))*np.clip((z-62)/50,0,1)
    k=abs(((u/21.)+.6*w)%1-.5)*21;c=lay(c,C('#cfd6de'),s*(z<belt)*aa(4.6-10.5*f*1.05+k*.9,.7)*(f>.02));c=lay(c,C('#0a2f86'),SIDE*np.clip((58-z)/34,0,1)*.75)
    c=roof(c,'#15171b');r=z>250;g=C('#aeb6bf')
    for q in (abs(y)-7,abs(x+110)-9,abs(abs(y)-abs(x+110)*.55)-4.5): c=lay(c,g,r*aa(q,.6))
    c=disc(c,-46,112,27,'#ffd21a','#ffd21a');return trim(arches(c))
def candy():
    """white with hot pink sweeping back from the nose in flames"""
    p,e_=C('#ff1f8f'),C('#9cc3e6');c=base('#f6f6f4');v=np.where(TOP|(ay<118),(ay-60)*1.0,58+(170-z)*.9);L=np.interp(v,[-60,-36,-12,14,44,72,98,126,150,176,200],[232,176,236,168,240,150,214,40,150,-60,-160]);d=x-L+3*np.sin(v/9.)
    c=lay(c,e_,aa(d-3.6,.7));c=lay(c,p,aa(d,.7));c=lay(c,p,aa(np.maximum(z-26,-x+300),.6));s=SIDE*(ay>110)*(x<176);b=np.full(len(x),99.)
    for x0,x1,z0,z1,h in((176,-150,40,150,15),(176,-96,30,82,12),(176,-30,58,118,11)): t=np.clip((x0-x)/(x0-x1),0,1);b=np.minimum(b,np.where((x<x0)&(x>x1),abs(z-(z0+(z1-z0)*t**1.7))-h*(1-t)**.75,99))
    c=lay(c,e_,s*aa(b-3,.7));c=lay(c,C('#f6f6f4'),s*aa(b,.7));return trim(c)
def ivy():
    """deep green with a cream roof, gold pinstripes and yellow lamps"""
    c=roof(base('#0b4023'),'#efe6cc');c=stripes(c,'#efe6cc','#c79a3a',12.,34.);c=lay(c,C('#0b4023'),OVER*(z>254)*aa(abs(ay-23)-11,.6));e=z-66;s=SIDE*(ay>120)*(arch>5)*(abs(x)<260);c=lay(c,C('#efe6cc'),s*aa(abs(e)-8,.6));c=lay(c,C('#c79a3a'),s*aa(abs(abs(e)-11.5)-1.2,.6));c=disc(c,0,122,34,'#efe6cc','#c79a3a');c=trim(c);return lay(c,C('#ffd400'),aa(LAMPD+1.3,.5))
LIV={'blaze':lambda:club('#1f56d1','#0a1230','#ffffff','#39c6f4'),'venom':lambda:club('#2bbd3e','#0d1a10','#f2fff2','#c9f31d'),'scarlet':lambda:club('#d91f26','#1b0b0d','#ffffff','#ff9a1f'),
 'sunburst':lambda:club('#ffc412','#17130a','#ffffff','#ff6a00'),'silver':lambda:club('#b4bac1','#1d2126','#ffffff','#e0202a'),
 'rally':rally,'wasp':wasp,'tiger':tiger,'candy':candy,'ivy':ivy}
def sheet(c,n=H,back=(.93,.94,.95),pad=10):
    im=np.full((H,H,3),back,'f4');im[IX]=np.clip(c,0,1);return im
def save(id): im=sheet(LIV[id]());Image.fromarray((im*255+.5).astype('u1')).save(f'{DST}/hatch5_{id}.jpg',quality=90,subsampling=0);print(id)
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
# the lamps, vents and window frames: whatever trim() does to both white and black
t1,t0=trim(np.ones((len(x),3),'f4')),trim(np.zeros((len(x),3),'f4'));vis=1-np.clip((t1-t0).mean(1),0,1);h2=t0/np.maximum(vis,.02)[:,None]
def grow(v): im=np.zeros((H,H,3),'f4');im[IX]=v;return np.stack([big(im[...,k]) for k in range(3)],-1)
def mask(v): im=np.zeros((H,H),'f4');im[IX]=v;return big(im)
visor=rgba(grow(h2),mask(vis*1.)*full);red=rgba((.86,.1,.1),mask(vis*1.)*full)
F=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','..','assets','fonts','Rajdhani-Bold.ttf');fb,fs,ft=[ImageFont.truetype(F,s) for s in(84,42,26)];OR=(255,140,30,255)
im=Image.new('RGBA',(N,N));D=ImageDraw.Draw(im)
for n,(l,t,w,h,_) in LY.P.items():
    ys,xs=np.nonzero(body[int(t*K):int((t+h)*K),int(l*K):int((l+w)*K)]>.5);x0=int(l*K)+xs.min();y0=int(t*K)+ys.min();f=fs if w>100 else ft
    if n in('left','right'): p=(int((l+2)*K),int((t+(2))*K))
    elif n=='top': p=(int((l+2)*K),int((t+4)*K))
    elif n=='rback': p=(int(l*K),int((t+h+2)*K))
    else: p=(x0,max(4,y0-(80 if w>100 else 62)))
    D.text(p,LY.NAMES[n],font=f,fill=OR)
for k,t in enumerate(['1:5 4WD HATCH','LIVERY TEMPLATE']): D.text((int(830*K),int(640*K)+k*78),t,font=ImageFont.truetype(F,66),fill=OR)
note='Paint on the layers between "Body (white)" and "Trim".\nRed: windows, lights and grilles.\nEach piece is a panel of the car as you see it.\nHide the GUIDES group before you save your PNG.'
D.text((int(830*K),int(706*K)),note,font=ft,fill=(220,224,232,255))
labels=np.array(im);SH=(38,40,46);white=rgba((.953,.961,.973),full);lines=rgba((.06,.08,.11),ln);bg=np.empty((N,N,4),'u1');bg[...,:3]=SH;bg[...,3]=255
def flat(ls,s):
    o=np.empty((N,N,3),'f4');o[:]=s
    for l in ls: o=over(o,l)
    return np.clip(o+.5,0,255).astype('u1')
def template(name,paint,png_guides):
    w=flat([white]+[a for _,a in paint if a is not None]+[red,lines,labels],SH);L=[('Background',bg,''),('Body (white)',white,'')]
    L+=[(n,a,'') for n,a in paint] if len(paint)==1 else [('</Layer group>',None,'open')]+[(n,a,'') for n,a in paint]+[('PAINT',None,'group')]
    L+=[('Stickers',None,''),('Trim',visor,''),('</Layer group>',None,'open'),('Windows, lights and grilles',red,''),('Outlines',lines,''),('Labels',labels,''),('GUIDES - hide before saving',None,'group')];psd(os.path.join(DST,name+'.psd'),L,w)
    Image.fromarray(w if png_guides else flat([white]+[a for _,a in paint]+[visor],(243,245,248))).save(os.path.join(DST,name+'.png'),optimize=True)
template('1-5 4WD Hatch template',[('Paint (yours)',None)],True)
# the example: the stock scheme, one colour to a layer
S=club('#ff0000','#00ff00','#0000ff','#000000');R=[np.clip(S[:,i],0,1)*(1-vis) for i in range(3)];rest=np.clip(1-sum(R)-vis,0,1)
template('Painted 1-5 4WD Hatch',[('Colour (change me)',rgba((.9,.12,.1),mask(R[0]+vis)*full)),('Black',rgba((.05,.05,.07),mask(R[1])*full)),('White',rgba((1,1,1),mask(R[2])*full)),('Second colour',rgba((1,.75,.1),mask(rest)*full))],False)
