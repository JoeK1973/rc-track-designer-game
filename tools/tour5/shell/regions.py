"""Where the windows and openings are in the shells: shared by shell.py, asm.py and paint.py. Which body: the BODY variable."""
import os,numpy as np
from bodies import B
KEY=os.environ.get('BODY','saloon');D=B[KEY];CAB=D['cab']
def pchip(x,y,q):
    x=np.asarray(x,float);y=np.asarray(y,float);k=np.argsort(x);x,y=x[k],y[k];h=np.diff(x);d=np.diff(y)/h;m=np.zeros_like(y)
    for i in range(1,len(x)-1):
        if d[i-1]*d[i]>0: w1,w2=2*h[i]+h[i-1],h[i]+2*h[i-1];m[i]=(w1+w2)/(w1/d[i-1]+w2/d[i])
    m[0],m[-1]=d[0],d[-1];q=np.clip(q,x[0],x[-1]);i=np.clip(np.searchsorted(x,q)-1,0,len(x)-2);t=(q-x[i])/h[i]
    return y[i]*(1+2*t)*(1-t)**2+m[i]*h[i]*t*(1-t)**2+y[i+1]*t*t*(3-2*t)+m[i+1]*h[i]*t*t*(t-1)
def inpoly(P,u,v):
    """how far inside (-) an outline each point is"""
    P=np.asarray(P,float);D=np.full(np.shape(u),1e9);s=np.ones(np.shape(u))
    for a,b in zip(np.roll(P,1,0),P):
        ex,ey=a-b;wx,wy=u-b[0],v-b[1];t=np.clip((wx*ex+wy*ey)/(ex*ex+ey*ey+1e-9),0,1);D=np.minimum(D,(wx-ex*t)**2+(wy-ey*t)**2);c=np.stack([v>=b[1],v<a[1],ex*wy>ey*wx]);s=np.where(c.all(0)|(~c).all(0),-s,s)
    return s*np.sqrt(D)
def curve(P,n=6):
    """a closed smooth line through points"""
    P=np.asarray(P,float);o=[]
    for i in range(len(P)):
        a,b,c,e=P[i-1],P[i],P[(i+1)%len(P)],P[(i+2)%len(P)]
        for t in np.linspace(0,1,n,endpoint=False): o.append(.5*(2*b+(c-a)*t+(2*a-5*b+4*c-e)*t*t+(3*b-a-3*c+e)*t**3))
    return np.array(o)
def pc(name,q): p=np.array(D[name],float);return pchip(p[:,0],p[:,1],q)
def rnd(P,r=5,n=5):
    """a polygon with its corners rounded"""
    o=[];P=[np.array(p,float) for p in P]
    for i,p in enumerate(P):
        a,b=P[i-1],P[(i+1)%len(P)];u,v=a-p,b-p;lu,lv=np.linalg.norm(u),np.linalg.norm(v);k=min(r,lu*.45,lv*.45);q0=p+u/lu*k;q1=p+v/lv*k
        for t in np.linspace(0,1,n): o.append(q0*(1-t)**2+p*2*t*(1-t)+q1*t*t)
    return np.array(o)
def cabin():
    """the cabin's feature lines, from the body's few numbers: (x, y, z) points for the middle, the roof's edge, the glass top and the waist"""
    c=CAB;xc,zc,xf,zf,xr,zr,xb,zb,yw,yr,yb=(c[k] for k in('xc','zc','xf','zf','xr','zr','xb','zb','yw','yr','yb'));L=lambda a,b,t:a+(b-a)*t
    mid=[(xc+34,zc-17),(xc,zc-1)]+[(L(xc,xf+14,t),L(zc,zf-10,t)+5*np.sin(np.pi*t)) for t in(.3,.6,.85,1)]+[(xf-10,zf-3),(xf-50,zf),(L(xf,xr,.6),zf+.5),(xr+20,zr+1),(xr-10,zr-4)]
    bot=(xb,zb+1);top=(xr-10,zr-4);mid+=[(L(top[0],bot[0],t),L(top[1],bot[1],t)+c.get('bow',3)*np.sin(np.pi*t)) for t in(.3,.6,.85)]+[bot,(xb-26,zb-14)]
    xa=xc-76;za=zc+5                                       # the screen pillar's foot
    e=[(xc+34,20,zc-22),(xc,52,zc-6),(xc-27,98,zc-3),(xc-51,127,zc-1),(xa,yw,za)]+[(L(xa,xf-4,t),L(yw-7,yr+5,t),L(za+12,zf-21,t)+4*np.sin(np.pi*t)) for t in(.2,.5,.8,1)]+[(xf-44,yr,zf-15),(L(xf,xr,.6),yr,zf-15),(xr+16,yr-2,zr-17),(xr-22,yr-4,zr-24)]
    e+=[(L(xr-22,xb+14,t),L(yr-4,yb,t),L(zr-24,zb+7,t)+3*np.sin(np.pi*t)) for t in(.35,.7,1)]+[(xb-26,yb-14,zb-18)]
    return mid,e
MID,EDGE=cabin()
def edge(q): p=np.array(EDGE);return pchip(p[:,0],p[:,1],q),pchip(p[:,0],p[:,2],q)
def belt(x): return pc('F',x)+7.+D['beltup']
def poly_(u,v,P,m=None,r=5): return np.where(True if m is None else m,inpoly(rnd(P,r),u,v),99.)
def lamps(x,ay,z):
    """how far inside a headlamp's rim: a swept shape, or round ones"""
    f=x>330
    if D['lamp']: return poly_(ay,z,D['lamp'],f)
    return np.where(f,np.minimum.reduce([np.hypot(ay-a,z-b)-r for a,b,r in D['round']]),99.)
def fronts(x,y,z):
    """grilles, the mouth, the cheeks"""
    ay=abs(y);f=x>350;g=np.minimum.reduce([poly_(ay,z,P,f&(z<136)) if min(p[0] for p in P)>0 else np.where(f&(z<136),inpoly(rnd([p for p in P if p[0]>0]+[(-a,b) for a,b in P[::-1] if a>0],5),y,z),99.) for P in D['grille']])
    m=poly_(y,z,D['mouth'],f&(z<96)) if D['mouth'] else np.full(np.shape(y),99.);k=poly_(ay,z,D['cheek'],f&(z<96))
    if D['slot']: k=np.minimum(k,poly_(ay,z,D['slot'],f&(z<96),2))
    return g,m,k
def vents(x,y,z):
    q=np.full(np.shape(x),99.)
    for P in D['vents']: q=np.minimum(q,poly_(x,abs(y),P,z>120,3))
    return q
def ducts(x,y,z):
    q=np.full(np.shape(x),99.);s=(abs(y)>140)&(z<150)
    if D['duct']: q=np.minimum(q,poly_(x,z,D['duct'],s,6))
    if D.get('cornervent'): q=np.minimum(q,poly_(x,z,[(-376,140),(-424,146),(-432,128),(-382,104)],(abs(y)>140)&(z<150),5))
    if D['gills']:
        gx,z0,z1=D['gills']
        for i in range(5): zc=z0+(z1-z0)*i/4;q=np.minimum(q,np.where(s,np.maximum(abs(x-gx+.3*(z-zc))-13,abs(z-zc-.35*(x-gx))-2.6),99.))
    return q
def tails(x,ay,z): return poly_(ay,z,D['tl'],x<-380)
def side_glass(x,ay,z):
    ey,ez=edge(x);xc=CAB['xc'];s=(ay>70)&(x<xc-60)&(x>CAB['xb']);lo=belt(x)+3-z;hi=(z-(ez-7))*.82
    qx=D['quarter'];rr=D['qr'];sm=lambda a,b,k:np.maximum(a,b)+np.maximum(k-abs(a-b),0)**2/(4*k);g=np.maximum(sm(sm(lo,hi,5.),(qx-x+D['qs']*(z-belt(x)))*(1+D['qs']**2)**-.5,rr),x-(xc-90))
    h=g
    for px,sl,w in D['pillars']: g=np.maximum(g,w-abs(x-px-sl*(z-200)))
    return np.where(s,g,99.),np.where(s,h,99.)
def regions(x,y,z,EX=None,EY=None):
    """how far inside a window, a hole or a dark opening each point is (- is in)"""
    ay=abs(y);c=CAB;ey,ez=edge(x);base=pchip([0,60,100,130,155],[c['xc']-7,c['xc']-15,c['xc']-36,c['xc']-61,c['xc']-88],ay);topx=c['xf']+pchip([0,60,120],[4,2,-5],ay)
    ws=np.where((z>c['zc']-2)&(x>c['xf']-20),np.maximum.reduce([x-base,topx-x,ay-ey+6]),99.);sg,_=side_glass(x,ay,z)
    rw=np.where((x<c['xr'])&(z>c['zb']-4),np.maximum.reduce([x-(c['xr']-13),c['xb']+9-x+.0015*ay*ay,ay-ey+9]),99.)
    glass=np.minimum.reduce([ws,sg,rw]);front=np.where(x>D['pillars'][0][0],sg,99.);hole=front+8
    g,m,k=fronts(x,y,z);dark=np.minimum.reduce([g,m,k,vents(x,y,z),ducts(x,y,z)]);return glass,hole,dark

if KEY=='sport': from sport import regions                    # measured from photos: its own openings
