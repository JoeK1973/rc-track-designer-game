"""The Sports saloon's openings and pressings, read from Joe's photos: shared by shell2.py, asm.py (through regions.py) and paint.py. mm."""
import numpy as np
GRILLE=[(-74,135),(74,135),(94,116),(81,60),(-81,60),(-94,116)];MESH=[(-66,124),(66,124),(83,112),(73,70),(-73,70),(-83,112)]
BAND=[(-81,53),(81,53),(114,28),(104,18),(-104,18),(-114,28)]
CHEEK=[(95,81),(152,87.5),(163,82),(172,72),(174,31),(121,35),(86,60)];CHEEK_IN=[(101,71),(151,73),(161,66),(164,38),(123,42),(94,59)]
LAMP=[(89,132),(109,122.5),(132,123),(164,126),(170,132),(170,140),(166,144),(158,144.5),(128,141)]
HOOKS=[[(113,127.5),(135,129),(140,136.5)],[(145,131),(160,132.5),(163,139)]]
TAILS=[(54,178),(79,178.5),(108,184),(132,191),(152,192),(154,172),(149,151),(136,152),(106,157),(75,167)]
FRONT_W=[(118,206),(117,192),(-40,201.5),(-54,261),(-19,259.5),(21,249.5),(62,235),(97,219)];REAR_W=[(-80,203),(-220,205),(-195,250),(-147,258),(-85,261)];QUARTER_W=[(-220,241),(-238,205),(-277,203.5),(-254,226)]
SCREEN=[(207,0),(207,30),(201,74),(191,112),(177,142),(98,124),(105,96),(107,41),(107,0)];BACK=[(-284,0),(-283,58),(-282,106),(-345,116),(-361,68),(-367,0)]
def inpoly(P,u,v):
    P=np.asarray(P,float);D=np.full(np.shape(u),1e9);s=np.ones(np.shape(u))
    for a,b in zip(np.roll(P,1,0),P):
        ex,ey=a-b;wx,wy=u-b[0],v-b[1];t=np.clip((wx*ex+wy*ey)/(ex*ex+ey*ey+1e-9),0,1);D=np.minimum(D,(wx-ex*t)**2+(wy-ey*t)**2);c=np.stack([v>=b[1],v<a[1],ex*wy>ey*wx]);s=np.where(c.all(0)|(~c).all(0),-s,s)
    return s*np.sqrt(D)
def rnd(P,r=4,n=6):
    o=[];P=[np.array(p,float) for p in P]
    for i,p in enumerate(P):
        a,b=P[i-1],P[(i+1)%len(P)];u,v=a-p,b-p;lu,lv=np.linalg.norm(u),np.linalg.norm(v);k=min(r,lu*.45,lv*.45);q0=p+u/lu*k;q1=p+v/lv*k
        for t in np.linspace(0,1,n): o.append(q0*(1-t)**2+p*2*t*(1-t)+q1*t*t)
    return np.array(o)
def whole(P): return P+[(x,-y) for x,y in P[::-1] if y>0]
def at(m,u,v,P,r): return np.where(m,inpoly(rnd(P,r),u,v),99.)
def windows(x,ay,z):
    s=(z>186)&(ay>95);side=lambda P,r:at(s,x,z,P,r)
    t=z>180;return at(t&(x>60),x,ay,whole(SCREEN),7),at(t&(x<-250),x,ay,whole(BACK),7),side(FRONT_W,6),np.minimum(side(REAR_W,6),side(QUARTER_W,5))
def front(x,y,z):
    f=x>335;ay=abs(y);return dict(grille=at(f&(z<150),y,z,GRILLE,4),mesh=at(f&(z<150),y,z,MESH,3),band=at(f&(z<70),y,z,BAND,3),cheek=at(f&(z<105),ay,z,CHEEK,4),cheek_in=at(f&(z<105),ay,z,CHEEK_IN,4),lamp=at(f,ay,z,LAMP,3))
def pocket(x,y):
    """the sunk middle of the bonnet's front, where the pins stand: how deep (- is raised: the lip behind it)"""
    ay=abs(y);xs=344-.0022*y*y;w=73+np.clip((372-x)*.12,0,5);sm=lambda t:np.clip(t,0,1)**2*(3-2*np.clip(t,0,1))
    deep=(4.5*sm((387-x)/7)+10.5*np.clip((380-x)/36,0,1))*np.clip((x-xs+9)/13,0,1)*np.clip((w-ay)/4.+.5,0,1);return deep-1.2*sm((x-262)/60)*np.clip((xs-8-x)/6,0,1)*sm((86-ay)/20)   # in with a step, a floor, and a slope back up behind the pins
def sm(t): t=np.clip(t,0,1);return t*t*(3-2*t)
BROW=[(70,131),(89,132.6),(109,137),(128,141.4),(158,145),(172,146),(190,147),(205,146)]
def lampbed(ay,z):
    """the lamps' sculpted recess: deepest under the brow, which runs on past the lamp and curls down; a shelf and a channel below, in to the grille"""
    b=np.interp(ay,*zip(*BROW))-z;D=np.interp(ay,[84,92,110,150,172,186,200],[0,3.5,7,8.5,7,3.5,0]);w=np.interp(ay,[90,130,170,200],[13,19,24,18])
    q=D*np.clip(b/1.4,0,1)*(1-sm((b-w*.45)/(w*.75)));lens=at(True,ay,z,LAMP,3);q=q+2.2*np.clip(-lens/1.2,0,1)
    lo=np.interp(ay,[86,132,150],[114,121,124]);ch=np.interp(ay,[80,90,112,134,146],[3.6,4.,3.6,2.,0]);return q+ch*np.exp(-((z-lo)/3.6)**2)*np.where(z>lo,np.clip((lo+4.5-z)/2.2,0,1),1)
def muzzle(ay,z):
    """the crease along the bumper, under the lamps: how far it stands out"""
    c=np.interp(ay,[80,110,150,185,205],[106,104,103,106,112]);t=z-c;return 2.6*np.where(t>0,np.exp(-(t/9.)**2),np.exp(-(t/6.)**2))*sm((ay-82)/10)*sm((208-ay)/25)
def block(ay,z):
    """the corner intakes: blocks standing out from the bumper, further out towards the corner, with a wide sloped top"""
    def e(p,q,k): p,q=np.array(p,float),np.array(q,float);d=(q-p)/np.linalg.norm(q-p);return ((ay-p[0])*d[1]-(z-p[1])*d[0])*k
    P=CHEEK;cap=np.interp(ay,[88,100,130,160,175],[1.6,3.,7.5,11.5,12.5]);h=np.minimum.reduce([cap,e(P[0],P[1],.95),e(P[1],P[2],1.1),e(P[2],P[3],1.3),e(P[3],P[4],2.),e(P[4],P[5],3.),e(P[5],P[6],3.),e(P[6],P[0],3.)]);return np.maximum(h,0)
def hollow(x,z):
    """the scooped triangle in the sill, ahead of the rear arch: how deep"""
    top=np.interp(x,[-200,-176,-132,-93,-86],[16,23,33,37,35]);return 6.5*np.clip((top-z)/2.2,0,1)*np.clip((-84-x)/24,0,1)*np.clip((z-19)/3+.3,.3,1)*np.clip((x+200)/40,0,1)
def tails(x,ay,z): return at(x<-380,ay,z,TAILS,4)
def regions(x,y,z,EX=None,EY=None):
    ay=abs(y);ws,rw,f,s=windows(x,ay,z);q=front(x,y,z);return np.minimum.reduce([ws,rw,f,s]),f+5.5,np.minimum.reduce([q['grille'],q['band'],q['cheek']])
