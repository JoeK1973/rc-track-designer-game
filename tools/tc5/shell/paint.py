"""The 1:5 touring car's stock liveries and its template, painted by code. python paint.py <hi.glb> <out folder> [liveries|template] [only these ids]
Every point of the sheet knows where on the car it is (mm: x forward, y left, z up), so a design is a rule in space
and runs on across the panels' joins."""
import sys,os,json,struct,gzip,numpy as np
from PIL import Image,ImageDraw,ImageFilter,ImageFont
import layout as LY
from regions import regions,inpoly,curve,VENT,BVENT
GLB,DST=sys.argv[1:3];WHAT=sys.argv[3] if len(sys.argv)>3 else 'liveries';ONLY=sys.argv[4:]
N=4096;H=2048;SHIFT=15.6;K=N/LY.S;os.makedirs(DST,exist_ok=True)
# ---------------------------------------------------------------- where each point is
def load():
    b=open(GLB,'rb').read();n=struct.unpack('<I',b[12:16])[0];d=json.loads(b[20:20+n]);bin_=b[28+n:];T={'SCALAR':1,'VEC2':2,'VEC3':3}
    def arr(i): a=d['accessors'][i];v=d['bufferViews'][a['bufferView']];return np.frombuffer(bin_,{5126:'f4',5125:'u4',5123:'u2'}[a['componentType']],a['count']*T[a['type']],v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,T[a['type']])
    for m in d['meshes']:
        if m['name']!='Body': continue
        for p in m['primitives']:
            if d['materials'][p['material']]['name']=='Tc5Livery': q=arr(p['attributes']['POSITION'])*1000;return np.c_[q[:,0]-SHIFT,-q[:,2],q[:,1]],arr(p['attributes']['TEXCOORD_0']),arr(p['indices']).reshape(-1,3).astype(int)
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
LAMP=np.array([353.,145,133]);_u=np.array([47.,0,-54])/71.6;_v=np.array([-31.,56,0])/64.
_p=np.stack([x,ay,z],1)-LAMP;lu,lv=_p@_u,_p@_v;lamp=np.where((x>290)&(z>90),(np.hypot(lu/35.,lv/30.)-1)*30,99)
barz=136+21*(ay/165)**2.2;tk=np.interp(ay,[0,92,112,150,176,190],[5,5,12,13,8,1]);tail=np.where(x<-300,abs(z-barz)-tk,99);tail=np.maximum(tail,-(-330-x))
LIGHTS=np.maximum(aa(lamp),aa(tail))
def trim(c,led=(1,1,.93),bar=(.86,.02,.03)):
    """lamps, vents and window frames: the same on each"""
    c=lay(c,K_,aa(GLASS-4.5,.6))
    v=inpoly(VENT,x,ay);on=(TOP|SIDE)*(z>112)*(ay>125)*(x>170)*(x<315);a=on*aa(v,.6);c=lay(c,K_,on*aa(v-2.5,.6));r=.5+.5*np.cos((x-300)/11.5*2*np.pi);c=lay(c,(.2,.2,.22),a*(x>=231)*np.clip(1.6*r-.7,0,1));c=mesh_(c,a*(x<228),x,ay,7.,.9)
    b=inpoly(BVENT,x,y);c=lay(c,K_,TOP*(z>105)*aa(b-2,.6));c=mesh_(c,TOP*(z>105)*aa(b,.6),x,y,7.,1.)
    c=lay(c,(.75,.76,.78),aa(lamp-1.6,.6));c=lay(c,K_,aa(lamp,.6))
    for a in(-11,11):
        for b in(-10,10): c=lay(c,led,aa(np.maximum(abs(lu-a),abs(lv-b))-4.2,.6)*(lamp<0))
    c=lay(c,K_,aa(tail-3,.6));c=lay(c,bar,aa(tail,.6));return lay(c,K_,aa(DARK-2,.6)*(DARK<20))
base=lambda col:np.repeat(C(col)[None],len(x),0)
def club(main,dark,light,mid):
    """the stock scheme: dark sills sweeping up to the tail, a light edge, and two stripes over the top"""
    c=base(main);e=z-np.interp(x,[-446,-330,-120,120,330,456],[150,118,72,58,50,46]);w=(TOP==0)|(z<130)
    c=lay(c,C(light),w*aa(e-9,.6));c=lay(c,C(mid),w*aa(e-4.5,.6));c=lay(c,C(dark),w*aa(e,.6))
    t=(z>95)*(TOP|(ay<120));wd=np.interp(x,[-446,-200,60,456],[46,54,58,34]);c=lay(c,C(light),t*aa(ay-wd-5,.6));c=lay(c,C(dark),t*aa(ay-wd,.6));c=lay(c,C(main),t*aa(ay-wd*.42,.6));c=lay(c,C(mid),t*aa(abs(ay-wd*.42)-1.6,.6))
    for a0,h,col in((-40,9,dark),(-58,4,light),(-72,4,mid)): c=lay(c,C(col),SIDE*(e>9)*(z<158)*aa(abs(x-.75*(z-60)-a0)-h,.6))
    return trim(c)
def apex():
    """red, white and bright yellow, after Joe's own car, without anybody's stickers"""
    Y_,W,B=C('#eaff00'),C('#f4f5f6'),C('#0d0d10');c=base('#e00d1e');S_=(ay>100)*(z<172)
    p=inpoly([(-247,133),(-216,168),(-155,165),(-64,156),(158,143),(211,95),(187,73),(-184,83)],x,z);c=lay(c,Y_,S_*aa(p,.6));c=lay(c,W,S_*aa(p+9,.6));q=abs(p+15)-1.6;c=lay(c,B,S_*aa(q,.6)*(((x<-150)&(z>106))|((z<100)&(x>-60))))
    low=S_*(x<175)*(x>-215);k=np.where(x>-196,np.maximum(z-np.interp(x,[-196,-184,160,175],[20,83,72,72]),0),99);c=lay(c,C('#b30a18'),low*aa(k,.6));r=inpoly([(-152,-9),(-128,58),(150,50),(150,-9)],x,z);c=lay(c,Y_,low*aa(r-8,.6)*(z<67));c=lay(c,W,low*aa(r,.6));c=lay(c,B,low*aa(abs(r+5)-1.5,.6)*(x<10))
    # over the top: a white band with yellow edges
    t=(z>96)*(ay<150);wo=np.interp(x,[-190,-170,40,60,200,330,400,425],[84,86,97,108,112,97,72,30]);wi=wo-np.interp(x,[-190,60,330,425],[20,22,30,14]);f=(x>-185)*t;c=lay(c,Y_,f*aa(np.maximum(ay-wo,x-424),.6));c=lay(c,W,f*aa(np.maximum(ay-wi,x-411),.6))
    # the tail
    e=np.where(z>100,x+318+.0*z-np.clip(ay-150,-60,0)*.5-np.clip(150-ay,0,200)*.35,x+330-(100-z)*.5);b=(x<-290)*((ay>62)|(z<158));tl=(e<0)*b
    c=lay(c,W,b*aa(e,.6)*(z>98)*np.where(z>160,aa(94-ay+.0*x,.6),1));c=lay(c,Y_,b*aa(abs(e-3)-4,.6)*(z>90)*(z<158)*(ay>120));c=lay(c,Y_,(x<-326)*aa(abs(z-94)-5,.6))
    return trim(c)
def regatta():
    """pale blue with an orange stripe over the top and along each side"""
    o,n=C('#ff6a13'),C('#10254f');c=base('#8fd0ee');wd=np.interp(x,[-446,60,456],[40,46,30]);t=(z>95);c=lay(c,n,t*aa(ay-wd-5,.6)*(TOP|(ay<120)));c=lay(c,o,t*aa(ay-wd,.6)*(TOP|(ay<120)))
    e=z-np.interp(x,[-446,-200,150,456],[112,98,82,70]);s=(ay>95)|(abs(x)>400);c=lay(c,n,s*aa(abs(e)-14,.6)*(abs(x)<452));c=lay(c,o,s*aa(abs(e)-10,.6));c=lay(c,n,aa(z-22,.6))
    q=np.hypot(x-20,z-100)-34;c=lay(c,n,SIDE*aa(q-3,.6));c=lay(c,C('#ffffff'),SIDE*aa(q,.6));return trim(c)
def hornet():
    """yellow with black slashes breaking up towards the tail"""
    k=C('#121214');c=base('#ffc800')
    for i in range(9): a0=-420+i*58;h=22-2.1*i;c=lay(c,k,aa(abs(x-.6*np.where(TOP,(ay-60)*.8,(z-90)*1.6)-a0)-h,.6)*(x<150))
    c=lay(c,k,(z>95)*(x>90)*(TOP|(ay<120))*aa(ay-np.interp(x,[90,456],[74,34]),.6));c=lay(c,C('#ffffff'),(z>95)*(x>90)*(TOP|(ay<120))*aa(abs(ay-np.interp(x,[90,456],[80,40]))-2,.6));c=lay(c,k,aa(z-30,.6));return trim(c,(1,1,1))
def graphite():
    """dark grey facets with lime edges"""
    a,b=C('#2b2f36'),C('#1c1f24');c=base('#2b2f36');g=C('#a6f000');rn=np.random.default_rng(4);S_=rn.uniform([-460,-10],[460,270],(26,2));shade=rn.random(26)
    u,v=np.where(TOP,x,x),np.where(TOP,ay+90,z);d=np.stack([np.hypot(u-p,(v-q)*1.3) for p,q in S_]);i=d.argmin(0);s2=np.sort(d,0)[:2];c=a+(b-a)*shade[i][:,None]*1.6;c=np.clip(c,.02,1).astype('f4');c=lay(c,g,aa((s2[1]-s2[0])-3.2,.8)*(x<-40+90*np.sin(z/40)));c=lay(c,g,aa(abs(z-26)-2.5,.6)*(TOP==0));c=lay(c,g,(z>95)*(TOP|(ay<120))*(x>60)*aa(abs(ay-np.interp(x,[60,456],[60,28]))-3,.6));return trim(c)
def heritage():
    """cream with a deep green nose and stripes, and plain roundels"""
    g,r=C('#0c4a33'),C('#c8371f');c=base('#f1e7cf');c=lay(c,g,aa(-(x-(338-.0*z)+.35*ay-20),.6));c=lay(c,r,aa(abs(x+.35*ay-352)-3.5,.6)*0+aa(abs(x-358+.35*ay+10)-3,.6));t=(z>95)*(x<330)*(TOP|(ay<120));c=lay(c,g,t*aa(abs(ay-34)-15,.6));c=lay(c,r,t*aa(abs(ay-55)-2,.6))
    e=z-60;c=lay(c,g,SIDE*(ay>120)*aa(abs(e+18)-14,.6));c=lay(c,r,SIDE*(ay>120)*aa(abs(e)-2,.6));q=np.hypot(x-10,z-112)-36;c=lay(c,g,SIDE*aa(q-3,.6));c=lay(c,C('#ffffff'),SIDE*aa(q,.6));return trim(c)
LIV={'blaze':lambda:club('#1f56d1','#0a1230','#ffffff','#39c6f4'),'venom':lambda:club('#2bbd3e','#0d1a10','#f2fff2','#c9f31d'),'scarlet':lambda:club('#d91f26','#1b0b0d','#ffffff','#ff9a1f'),
 'sunburst':lambda:club('#ffc412','#17130a','#ffffff','#ff6a00'),'silver':lambda:club('#b4bac1','#1d2126','#ffffff','#e0202a'),
 'apex':apex,'regatta':regatta,'hornet':hornet,'graphite':graphite,'heritage':heritage}
def sheet(c,n=H,back=(.93,.94,.95),pad=10):
    im=np.full((H,H,3),back,'f4');im[IX]=np.clip(c,0,1);return im
def save(id): im=sheet(LIV[id]());Image.fromarray((im*255+.5).astype('u1')).save(f'{DST}/tc5_{id}.jpg',quality=90,subsampling=0);print(id)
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
for k,t in enumerate(['1:5 TOURING','LIVERY TEMPLATE']): D.text((int(925*K),int(640*K)+k*78),t,font=ImageFont.truetype(F,66),fill=OR)
note='Paint on the layers between "Body (white)" and "Trim".\nRed: windows, lights and vents.\nEach piece is a panel of the car as you see it.\nHide the GUIDES group before you save your PNG.'
D.text((int(925*K),int(706*K)),note,font=ft,fill=(220,224,232,255))
labels=np.array(im);SH=(38,40,46);white=rgba((.953,.961,.973),full);lines=rgba((.06,.08,.11),ln);bg=np.empty((N,N,4),'u1');bg[...,:3]=SH;bg[...,3]=255
def flat(ls,s):
    o=np.empty((N,N,3),'f4');o[:]=s
    for l in ls: o=over(o,l)
    return np.clip(o+.5,0,255).astype('u1')
def template(name,paint,png_guides):
    w=flat([white]+[a for _,a in paint if a is not None]+[red,lines,labels],SH);L=[('Background',bg,''),('Body (white)',white,'')]
    L+=[(n,a,'') for n,a in paint] if len(paint)==1 else [('</Layer group>',None,'open')]+[(n,a,'') for n,a in paint]+[('PAINT',None,'group')]
    L+=[('Stickers',None,''),('Trim',visor,''),('</Layer group>',None,'open'),('Windows, lights and vents',red,''),('Outlines',lines,''),('Labels',labels,''),('GUIDES - hide before saving',None,'group')];psd(os.path.join(DST,name+'.psd'),L,w)
    Image.fromarray(w if png_guides else flat([white]+[a for _,a in paint]+[visor],(243,245,248))).save(os.path.join(DST,name+'.png'),optimize=True)
template('1-5 Touring template',[('Paint (yours)',None)],True)
# the example: the stock scheme, one colour to a layer
S=club('#ff0000','#00ff00','#0000ff','#000000');R=[np.clip(S[:,i],0,1)*(1-vis) for i in range(3)];rest=np.clip(1-sum(R)-vis,0,1)
template('Painted 1-5 Touring',[('Colour (change me)',rgba((.9,.12,.1),mask(R[0]+vis)*full)),('Black',rgba((.05,.05,.07),mask(R[1])*full)),('White',rgba((1,1,1),mask(R[2])*full)),('Second colour',rgba((1,.75,.1),mask(rest)*full))],False)
