"""Where the windows and openings are in the shell, and the pressed-in louvres: shared by shell.py and asm.py."""
import numpy as np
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
VENT=curve([(181,163),(230,140),(272,137),(299,142),(304,158),(292,180),(268,188),(225,178)])          # seen from above
BVENT=[(312,-74),(312,74),(345,66),(352,40),(354,0),(352,-40),(345,-66)]
DUCT=curve([(-158,140),(-143,116),(-138,92),(-147,79),(-164,86),(-182,111),(-196,137),(-182,148)])     # the scoop in each side
GRILLE=[(-90,32),(90,32),(94,40),(78,84),(70,87),(-70,87),(-78,84),(-94,40)]
CHEEK=curve([(84,74),(112,84),(140,92),(152,86),(153,68),(138,52),(110,40),(100,46)])
def regions(x,y,z,EX,EY):
    """how far inside a window, a hole or a dark opening each point is (- is in)"""
    ay=abs(y)
    base=pchip([0,60,100,130,150],[221,212,192,167,146],ay);topx=pchip([0,60,120],[52,50,44],ay);eY=np.interp(x,EX,EY)
    ws=np.maximum.reduce([x-base,topx-x,ay-eY+5]);ws=np.where((z>150)&(x>20),ws,99)
    SIDE=curve([(112,167),(60,167.5),(0,168),(-62,169),(-135,173.5),(-190,180),(-232,187),(-243,192),(-234,199),(-206,208),(-160,221),(-117,228),(-62,231),(-13,226),(37,208),(79,186)])
    sw=inpoly(SIDE,x,z);sw=np.where(ay>90,sw,99);sw=np.maximum(sw,4-abs(x+108+.08*(z-170)))
    REAR=curve([(-174,0),(-176,60),(-180,88),(-190,95),(-250,97),(-300,93),(-318,86),(-328,60),(-332,0),(-328,-60),(-318,-86),(-300,-93),(-250,-97),(-190,-95),(-180,-88),(-176,-60)],3)
    rw=inpoly(REAR,x,y);rw=np.where(z>150,rw,99)
    glass=np.minimum.reduce([ws,sw,rw])
    def rbox2(u,v,x0,x1,y0,y1,r): a=abs(u-(x0+x1)/2)-(x1-x0)/2+r;b=abs(v-(y0+y1)/2)-(y1-y0)/2+r;return np.hypot(np.maximum(a,0),np.maximum(b,0))+np.minimum(np.maximum(a,b),0)-r
    hole=np.maximum(np.minimum(sw,99)+8,-99);hole=np.where(x>-100,hole,99);hole=np.minimum(hole,rw+15);scoop=np.where((ay>130)&(z<150)&(z>50),inpoly(DUCT,x,z)+5,99)
    grille=np.where((x>400)&(z<95),inpoly(GRILLE,y,z),99);cheek=np.where((x>330)&(z<100),inpoly(CHEEK,ay,z),99);mouth=np.where((x>400),rbox2(y,z,-74,74,56,84,8),99)
    dark=np.minimum(grille,cheek);hole=np.minimum.reduce([hole,scoop,mouth])
    return glass,hole,dark
