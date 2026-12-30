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
SCOOP=[(318,-34),(318,34),(329,31),(331,0),(329,-31)]                                                 # the slot in the bonnet, from above
GRILLE=curve([(-117,99),(-104,115),(-70,127),(0,132),(70,127),(104,115),(117,99),(100,93),(50,90),(-50,90),(-100,93)],4)   # from in front
MOUTH=[(-99,68),(99,68),(90,33),(-90,33)]
CHEEK=curve([(119,67),(135,70),(153,69),(153,55),(147,41),(134,37),(121,38),(118,52)],4)
LAMP=np.array([330.,146.,131.])                                                                      # the middle of a headlamp
DOOR=[(119,181),(66,241),(40,247),(-60,251),(-102,250),(-107,245),(-107,195),(-102,190)]
QUARTER=[(-140,197),(-140,245),(-135,249),(-200,248),(-262,243),(-272,238),(-298,203),(-294,197)]
QUARTER[2]=(-145,249)
def lamp(x,ay,z):
    """how far inside a headlamp's rim each point is: an upright oval, leaning back with the bonnet"""
    n=np.array([.72,.5,.48]);n/=np.linalg.norm(n);u=np.cross([0,0,1.],n);u/=np.linalg.norm(u);v=np.cross(n,u);p=np.stack([x,ay,z],-1)-LAMP;a,b=p@u,p@v
    return np.where((x>270)&(abs(p@n)<34),(np.hypot(a/33.,b/39.)-1)*34,99),a,b
def regions(x,y,z,EX,EY):
    """how far inside a window, a hole or a dark opening each point is (- is in)"""
    ay=abs(y)
    base=pchip([0,60,100,130,150,165],[172,168,160,149,137,126],ay);topx=pchip([0,60,120],[79,77,69],ay);eY=np.interp(x,EX,EY)
    ws=np.maximum.reduce([x-base,topx-x,ay-eY+5]);ws=np.where((z>172)&(x>30),ws,99)
    side=(ay>90)&(z>170);dw=np.where(side,inpoly(DOOR,x,z)-2,99);qw=np.where(side&(x>-312),inpoly(QUARTER,x,z)-2,99)
    rb=lambda u,v,x0,x1,y0,y1,r:(lambda a,b:np.hypot(np.maximum(a,0),np.maximum(b,0))+np.minimum(np.maximum(a,b),0)-r)(abs(u-(x0+x1)/2)-(x1-x0)/2+r,abs(v-(y0+y1)/2)-(y1-y0)/2+r)
    rw=np.where(x<-300,rb(y,z,-96,96,200,247,12),99)
    glass=np.minimum.reduce([ws,dw,qw,rw]);hole=np.minimum(dw+8,qw+8)                                 # (racers cut the side windows out to let the heat go)
    f=x>300;grille=np.where(f&(z<138),inpoly(GRILLE,y,z),99);mouth=np.where(f&(z<90),inpoly(MOUTH,y,z)-4,99);cheek=np.where(f&(z<90),inpoly(CHEEK,ay,z),99);scoop=np.where((z>140)&(x>300),inpoly(SCOOP,x,y),99)
    dark=np.minimum.reduce([grille,mouth,cheek,scoop]);return glass,hole,dark
