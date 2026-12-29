"""The Sports coupe's openings and pressings, measured from Joe's photos: shared by shell2.py, asm.py (through regions.py) and paint.py. mm."""
import numpy as np
from sport import inpoly,rnd,whole,at,sm
_g=[(0,132.5),(9,131.5),(17,128),(25,126),(31,122.5),(32.5,116),(30,104),(25,89),(20.5,77.5)];GRILLE=_g+[(-a,b) for a,b in _g[:0:-1]]
LOW=[(29.5,65),(87,64),(86,56),(77,48),(12,47)]                       # the low mesh grilles, tucked in beside the V's point
SPOT=(114.5,53.5,8.2)                                                # the round spotlights: y, z, radius
SIDEIN=[(127.5,60.5),(153,62),(149,50),(141,45),(130,46)]              # and the small intakes outside them
LAMP=[(176,134),(160,126.5),(140,121),(110,119),(85,120),(42,122),(39.5,109),(62,111),(84,112),(94,107),(112,105),(140,104.5),(160,108),(169,114)]
RINGS=[(146,114.5,5.),(132.5,113.,8.),(117.5,114.5,6.)];STRIP=[(105,117),(89,118),(84,111.5),(104,110.5)]
SEAM=[(30,107),(38,106),(64,104.5),(95,101.5),(119,99.5),(150,100),(172,106),(187,112),(200,117),(215,124)]     # where the bumper starts, under the lamps
TAILS=[(55,149),(62,155.5),(98,159),(150,160),(158,155),(157,136),(153,120),(146,115),(135,131),(119,142),(98,145)]
PLATE=[(-57,88),(57,88),(57,70.5),(-57,70.5)];EXH=[(90,82),(119,76.5),(137,68),(151,52),(116,56),(91,61)];PIPES=[(105.5,70,9.5),(125,65.5,9.5)]
FRONT_W=[(147,166),(-46,170),(-52,196),(-62,249),(-38,253),(16,246),(56,230),(102,202)];REAR_W=[(-85,174),(-170,181),(-252,188.5),(-258,196),(-229,214),(-196,238),(-164,250),(-133,253.5),(-88,250),(-93,214)]
SCREEN=[(218,0),(216,40),(206,98),(184,143),(157,167),(140,166),(100,150),(60,128),(43,120),(50,60),(52,0)];BACK=[(-257,0),(-255,55),(-250,100),(-262,124),(-294,135),(-318,134),(-331,122),(-337,60),(-338,0)]
def windows(x,ay,z):
    s=(z>150)&(ay>95);side=lambda P,r:at(s,x,z,P,r);t=z>160
    return at(t&(x>30),x,ay,whole(SCREEN),12),at(t&(x<-240),x,ay,whole(BACK),14),side(FRONT_W,8),side(REAR_W,9)
def front(x,y,z):
    f=x>335;ay=abs(y);return dict(grille=at(f&(z<150),y,z,GRILLE,3),low=at(f&(z<80),ay,z,LOW,4),spot=np.where(f,np.hypot(ay-SPOT[0],z-SPOT[1])-SPOT[2],99.),side=at(f&(z<80),ay,z,SIDEIN,3),lamp=at(f,ay,z,LAMP,2))
def back(x,y,z):
    b=x<-340;ay=abs(y);return dict(tails=at(b,ay,z,TAILS,4),plate=at(b,y,z,PLATE,1.5),exh=at(b,ay,z,EXH,3),pipes=np.where(b,np.minimum.reduce([np.hypot(ay-a,z-c)-r for a,c,r in PIPES]),99.))
def sculpt(d,X,Y,Z):
    """what's pressed into the shell, or stands out from it"""
    import vee_body as VB;f4=lambda a:a.astype("f4");ramp=lambda s,w:np.clip(-s/w,0,1);yz=np.meshgrid(Y,Z,indexing='ij');xz=np.meshgrid(X,Z,indexing='ij');xy=np.meshgrid(X,Y,indexing='ij');xx,yy,zz=X[:,None,None],Y[None,:,None],Z[None,None,:];y,z=yz;ay=abs(y)
    q=front(np.full(y.shape,440.),y,z);v=np.interp(z,*zip(*VB.PROW));out=np.clip((ay-v)/2.5,0,1)      # (nothing cuts into the V)
    c=11*ramp(q['grille'],1.6)-1.6*ramp(q['grille']-4.5,2.5)*(1-ramp(q['grille'],.6))                     # the grille, with a raised rim round it
    seam=np.interp(ay,*zip(*SEAM));under=np.clip((seam-z)/1.6+.5,0,1);c=c-2.4*under*np.exp(-np.maximum(seam-z,0)/26)*out*(z>40)                       # the bumper stands out from the skin above it
    c=c+(2.2*ramp(q['lamp'],1.8)+1.3*np.exp(-((z-seam-1.5)/2.2)**2)*(ay>38))*out
    # the hollow the low grilles, the spotlights and the side intakes lie in
    top=np.interp(ay,[0,30,88,104,114,126,150,160],[66,68,68,66,67.5,64,65,58]);low=np.interp(ay,[0,12,80,100,140,152,160],[43,43.5,44,41,41,44,50]);hol=np.clip((top-z)/3.2,0,1)*np.clip((z-low)/4,0,1)*np.clip((160-ay)/9,0,1);c=c+3.6*hol*out
    
    c=c+(5*ramp(q['low'],1.6)+4.5*ramp(q['side'],1.6))*out;d=d+f4(c)[None]*(xx>330)
    r=np.hypot(ay-SPOT[0],z-SPOT[1]);x0=423.5-.42*(ay-SPOT[0]);mx=lambda a,b:np.maximum(a,b);cyl=lambda R,f:mx(f4(r-R)[None],f4(xx-(x0+f)[None])*.92)     # a spotlight: a round housing standing out, a deep hole, and a domed lens in it
    d=np.where((xx>385),mx(np.minimum(d,cyl(12.6,0.)),-mx(f4(r-SPOT[2]-1.)[None],f4((x0-9)[None]-xx))),d);d=np.where(xx>385,np.minimum(d,mx(f4(r-SPOT[2]-1.4)[None],f4(xx-(x0-9+4.5*np.clip(1-(r/8.4)**2,0,1))[None]))),d)
    b=back(np.full(y.shape,-410.),y,z);c=1.1*ramp(b['tails'],1.8)+3.*ramp(b['plate'],1.6)+1.6*ramp(b['exh'],1.6);r=np.minimum.reduce([abs(np.hypot(ay-a,z-k)-w+1.2)-1.2 for a,k,w in PIPES]);c=c-3.6*np.clip(-r/1.2+.6,0,1)+5*ramp(b['pipes']+2.6,1.8);d=d+f4(c)[None]*(xx<-335)
    ws,bw,_,_=windows(xy[0],abs(xy[1]),np.full(xy[0].shape,230.));_,_,s,t=windows(xz[0],np.full(xz[0].shape,140.),xz[1]);d=d+f4(1.1*ramp(np.minimum(ws,bw),1.6))[:,:,None]*(zz>160);d=d+f4(1.2*ramp(np.minimum(s,t),1.6))[:,None,:]*(abs(yy)>95)
    return d
def regions(x,y,z,EX=None,EY=None):
    ay=abs(y);ws,rw,f,s=windows(x,ay,z);q=front(x,y,z);b=back(x,y,z);return np.minimum.reduce([ws,rw,f,s]),np.minimum(f,s)+6.5,np.minimum.reduce([q['grille'],q['low'],q['side'],b['pipes']+2.4])
