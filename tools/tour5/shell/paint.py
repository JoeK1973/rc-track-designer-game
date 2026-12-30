"""The liveries and templates of the six touring bodies, painted by code. BODY=<name> python paint.py <hi.glb> <out folder> [liveries|template] [only these ids]
Every point of the sheet knows where on the car it is (mm: x forward, y left, z up), so a design is a rule in space and runs on
across the panels' joins. No real makers, teams or sponsors: plain colours, shapes and made-up race numbers."""
import sys,os,json,struct,gzip,numpy as np
from PIL import Image,ImageDraw,ImageFilter,ImageFont
import layout as LY
from regions import *
from regions import KEY,D as BD
GLB,DST=sys.argv[1:3];WHAT=sys.argv[3] if len(sys.argv)>3 else 'liveries';ONLY=sys.argv[4:]
N=4096;H=2048;SHIFT=10.6;K=N/LY.S;os.makedirs(DST,exist_ok=True)
# ---------------------------------------------------------------- where each point is
def load():
    b=open(GLB,'rb').read();n=struct.unpack('<I',b[12:16])[0];d=json.loads(b[20:20+n]);bin_=b[28+n:];T={'SCALAR':1,'VEC2':2,'VEC3':3}
    def arr(i): a=d['accessors'][i];v=d['bufferViews'][a['bufferView']];return np.frombuffer(bin_,{5126:'f4',5125:'u4',5123:'u2'}[a['componentType']],a['count']*T[a['type']],v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,T[a['type']])
    for m in d['meshes']:
        if m['name']!='Body': continue
        for p in m['primitives']:
            if d['materials'][p['material']]['name']=='Tour5Livery': q=arr(p['attributes']['POSITION'])*1000;return np.c_[q[:,0]-SHIFT,-q[:,2],q[:,1]],arr(p['attributes']['TEXCOORD_0']),arr(p['indices']).reshape(-1,3).astype(int)
def raster(n):
    f=os.path.join('..','work',f'pos_{KEY}{n}.npz')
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
GLASS,HOLE,DARK=regions(x,y,z);WING=isp('wing')
for q in(GLASS,HOLE,DARK): q[WING]=99.
K_=(.035,.037,.042)
def mesh_(c,a,u,v,s,m,line=(.42,.43,.45)):
    """honeycomb over the part a"""
    q=np.full(len(u),9e9)
    for ox,oy in((0,0),(s*1.5,s*.866)): du=(u-ox+s*1.5)%(3*s)-1.5*s;dv=(v-oy+s*.866)%(1.732*s)-.866*s;du,dv=abs(du),abs(dv);q=np.minimum(q,np.maximum(dv,du*.866+dv*.5))
    c=lay(c,K_,a);return lay(c,line,a*aa(-(q-s*.866+m),.5))
if not BD.get('measured'): LP=lamps(x,ay,z);GR,MO,CH=fronts(x,y,z);VE=vents(x,y,z);DU=ducts(x,y,z);TL=tails(x,ay,z);EY,EZ=edge(x);BELT=belt(x);_,SG=side_glass(x,ay,z)
else: EY,EZ=edge(x);BELT=np.full(len(x),200.);EZ=np.interp(x,[-364,-240,48,210],[206,262,262,194]) if KEY=='sport' else np.interp(x,[-346,-240,55,200],[198,252,246,172])
def rbox(u,v,a,b,c,d,r): p=abs(u-(a+b)/2)-(b-a)/2+r;q=abs(v-(c+d)/2)-(d-c)/2+r;return np.hypot(np.maximum(p,0),np.maximum(q,0))+np.minimum(np.maximum(p,q),0)-r
arch=np.minimum(np.hypot(x-265,z-63.5),np.hypot(x+265,z-63.5))
base=lambda col:np.repeat(C(col)[None],len(x),0)
OVER=TOP|(ay<118)|WING
LOWS=(SIDE|isp('front','back')|(z<112)|((x<-380)&(z<170)))&~WING
def mix(c,col,a): return lay(c,C(col),np.clip(a,0,1))
def bars(c,cols,x0,w,slope=.62,gap=0.,where=None):
    """bands leaning across the car, one after another going back"""
    u=x-slope*(z-110);m=np.ones(len(x)) if where is None else where
    for i,k in enumerate(cols): c=mix(c,k,m*aa(abs(u-(x0-i*(w+gap)-w/2))-w/2,.6))
    return c
def below(c,col,P,line=None,lw=4.):
    """everything under a line along the sides"""
    e=z-np.interp(x,*zip(*P));s=1.*(LOWS)
    if line: c=mix(c,line,s*aa(e-lw,.6))
    return mix(c,col,s*aa(e,.6))
def bonnet(c,cols,b,gap=2.,roof=True):
    """stripes over the top, from the middle out"""
    m=OVER*((x>CAB['xc']-90)|roof);a=0
    for k,w in zip(cols,b): c=mix(c,k,m*aa(abs(ay-(a+w/2))-w/2,.6));a+=w+gap
    return c
def roof(c,col): return mix(c,col,aa(EZ-1-z,.8)*(x<CAB['xf']+14)*(x>CAB['xb']+8)*(z>CAB['zb']+8))
def discs(c,L):
    for col,cx,cz,r in L: c=mix(c,col,SIDE*aa(np.hypot(x-cx,z-cz)-r,.6)+TOP*(z<EZ-2)*aa(np.hypot(x-cx,(ay-150)*.9)-r*.8,.6)*0)
    return c
def shards(c,cols,seed,x0=-480,x1=480,n=26,fade=False):
    """flat facets, like folded paper"""
    r=np.random.default_rng(seed);P=np.c_[r.uniform(x0-60,x1+60,n),r.uniform(-20,330,n)];v=np.where(SIDE,z,150+(200-ay)*.75);u=x;d=[];m=np.full(len(x),1e9);k=np.zeros(len(x),int);sk=.55
    for i,(a,b) in enumerate(P): q=abs((u-a)+sk*(v-b))*.62+abs(v-b)*1.15;s=q<m;m=np.where(s,q,m);k=np.where(s,i,k)
    pal=np.array([C(cols[i%len(cols)]) for i in range(n)]);a=((x>x0)&(x<x1))*1.;return lay(c,pal[k],a)
FONT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','..','assets','fonts','Rajdhani-Bold.ttf');FONT=FONT if os.path.exists(FONT) else '../../rc-track-sim-godot-southend/assets/fonts/Rajdhani-Bold.ttf'
def text(s,h):
    f=ImageFont.truetype(FONT,int(h*8*1.45));l,t,r,b=f.getbbox(s);im=Image.new('L',(r-l+8,b-t+8));ImageDraw.Draw(im).text((4-l,4-t),s,font=f,fill=255);return np.asarray(im,'f4')/255
def stamp(c,s,h,u,v,col,m):
    """writing h mm tall, its middle at u = v = 0"""
    I=text(s,h);k=(I.shape[0]-8)/h;a=np.round(u*k+I.shape[1]/2).astype(int);b=np.round(I.shape[0]/2-v*k).astype(int);ok=(a>=0)&(a<I.shape[1])&(b>=0)&(b<I.shape[0])&m;o=np.zeros(len(x),'f4');o[ok]=I[b[ok],a[ok]];return mix(c,col,o)
def number(c,s,plate='#ffffff',ink='#111215',cx=28,cz=108,h=36,top=True,shape='box'):
    """a race number on each door, and on the roof"""
    w=22+h*.5*len(s);sd=SIDE&(ay>120);u=np.where(y>0,cx-x,x-cx);v=z-cz
    if plate: q=rbox(u,v,-w/2,w/2,-h*.72,h*.72,6) if shape=='box' else np.hypot(u,v)-h*.95;c=mix(c,ink,sd*aa(q-2,.6));c=mix(c,plate,sd*aa(q,.6))
    c=stamp(c,s,h,u,v,ink,sd)
    if top:
        X0=(CAB['xf']+CAB['xr'])/2;r=TOP&(z>CAB['zr']-26);q=rbox(y,x-X0,-w*.72,w*.72,-h*.95,h*.95,8)
        if plate: c=mix(c,ink,r*aa(q-2,.6));c=mix(c,plate,r*aa(q,.6))
        c=stamp(c,s,h*1.3,-y,x-X0,ink,r)
    return c
def visor(c,col): return c
def flame(c,col,edge,z0=70.,amp=26.):
    v=np.where(SIDE,z,150+(190-ay)*.5);d=x-(np.interp(v,[0,40,70,100,130,160,200,260],[-60,150,-10,190,40,250,120,280])+6*np.sin(v/9.));c=mix(c,edge,aa(-d-4,.7));return mix(c,col,aa(-d,.7))
dark='#15171b'
def spoiler(c,col): return mix(c,col,WING*1.)
Z=lambda *p:list(p)
DES={}
def bolt(c,col):
    v=np.where(SIDE,z,150+(200-ay)*.9);u=x+.0*v;zz=np.interp(x,[-480,-330,-250,-150,-60,20,120,200,300,480],[165,150,178,96,140,70,112,58,92,46]);return mix(c,col,LOWS*aa(z-zz,.7)+OVER*(ay>0)*aa(abs(ay-np.interp(x,[-480,-300,-200,-60,60,200,330,480],[40,60,28,66,30,58,24,50]))-9,.7))
def chevrons(c,col):
    u=x+abs(z-104)*.9
    for i in range(4): c=mix(c,col,SIDE*aa(abs(u-(-70-i*58))-(11-2*i),.7))
    t=x+ay*.9
    for i in range(3): c=mix(c,col,TOP*(z<EZ+99)*aa(abs(t-(420-i*52))-(10-2*i),.7))
    return mix(c,dark,SIDE*aa(z-40,.6))
if BD.get('measured'):                                              # a body measured from photos: its own details and liveries
    import importlib;q=importlib.import_module(KEY+'_paint');trim,designs=q.trim,q.designs
    DES[KEY]=designs(globals())
LIV={k:(lambda f:lambda:trim(f()))(v[1]) for k,v in DES[KEY].items()}
def sheet(c,n=H,back=(.93,.94,.95),pad=10):
    im=np.full((H,H,3),back,'f4');im[IX]=np.clip(c,0,1);return im
def save(id): im=sheet(LIV[id]());Image.fromarray((im*255+.5).astype('u1')).save(f'{DST}/tour5_{KEY}_{id}.jpg',quality=90,subsampling=0);print(id)
if WHAT=='liveries':
    for id in [i for i in ONLY if i in LIV] or LIV: save(id)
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
F=FONT;fb,fs,ft=[ImageFont.truetype(F,s) for s in(84,42,26)];OR=(255,140,30,255)
im=Image.new('RGBA',(N,N));D=ImageDraw.Draw(im)
for n,(l,t,w,h,_) in LY.P.items():
    if not (body[int(t*K):int((t+h)*K),int(l*K):int((l+w)*K)]>.5).any(): continue
    ys,xs=np.nonzero(body[int(t*K):int((t+h)*K),int(l*K):int((l+w)*K)]>.5);x0=int(l*K)+xs.min();y0=int(t*K)+ys.min();f=fs if w>100 else ft
    if n in('left','right'): p=(int((l+2)*K),int((t+(2))*K))
    elif n=='top': p=(int((l+2)*K),int((t+4)*K))
    elif n=='none': p=(int(l*K),int((t+h+2)*K))
    else: p=(x0,max(4,y0-(80 if w>100 else 62)))
    D.text(p,LY.NAMES[n],font=f,fill=OR)
for k,t in enumerate(['1:5 4WD TOURING',BD['name'].upper(),'LIVERY TEMPLATE']): D.text((int(985*K),int(760*K)+k*78),t,font=ImageFont.truetype(F,66),fill=OR)
note='Paint on the layers between "Body (white)" and "Trim".\nRed: windows, lights and grilles.\nEach piece is a panel of the car as you see it.\nHide the GUIDES group before you save your PNG.'
D.text((int(985*K),int(850*K)),note,font=ft,fill=(220,224,232,255))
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
template(BD['name'].replace('é','e')+' template',[('Paint (yours)',None)],True)
