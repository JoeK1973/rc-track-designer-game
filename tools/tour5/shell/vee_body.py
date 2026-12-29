"""The Sports coupe's surfaces, from points measured in Joe's photos. mm: x forward (0 half way between the axles), y left, z up from the road."""
import numpy as np
from scipy.interpolate import RectBivariateSpline,PchipInterpolator
UP=0.                                                       # the photos' shell lies on the ground; on the car it sits this much higher
def pch(P,q): a=np.array(sorted(P),float);return PchipInterpolator(a[:,0],a[:,1],extrapolate=False)(np.clip(q,a[0,0],a[-1,0]))
def table(xs,ys,rows):
    """a smooth surface through a table: pchip both ways on a fine grid, softened a little, then a spline"""
    xs,ys,A=np.array(xs,float),np.array(ys,float),np.array(rows,float);o=np.argsort(xs);xs,A=xs[o],A[o];o=np.argsort(ys);ys,A=ys[o],A[:,o]
    X=np.arange(xs[0],xs[-1]+3,3.);Y=np.arange(ys[0],ys[-1]+3,3.);B=PchipInterpolator(xs,A,axis=0)(np.minimum(X,xs[-1]));B=PchipInterpolator(ys,B,axis=1)(np.minimum(Y,ys[-1]))
    def soft(B,ax,s):
        k=np.exp(-.5*(np.arange(-24,25)*3/s)**2);k/=k.sum();p=[(0,0),(0,0)];p[ax]=(24,24);return np.apply_along_axis(lambda v:np.convolve(v,k,'valid'),ax,np.pad(B,p,mode='reflect',reflect_type='odd'))
    B=soft(soft(B,0,9),1,7);S=RectBivariateSpline(X,Y,B,kx=3,ky=3)
    return lambda a,b,dx=0,dy=0:S(np.clip(a,X[0],X[-1]),np.clip(b,Y[0],Y[-1]),dx=dx,dy=dy,grid=False)
def even(xs,ys,rows): return table(xs,[-y for y in ys[:0:-1]]+list(ys),[list(r[:0:-1])+list(r) for r in rows])   # mirrored, so level across the middle
# the top either side of the V (the V itself is added on top of this), waist and boot
YS=[0,40,80,110,140,165,185,210]
TOP=even([480,440,425,400,361,316,284,240,207,150,80,0,-100,-220,-300,-350,-385,-408,-440,-480],YS,[
 [100,99,97,95,94,92,90,86],[112,111,108,106,106,105,101,95],[119,118,114,112,113,113,109,102],[130,129,124,120,120,122,119,110],[141,141,137,133,133,137,135,125],[153,153,150,146,145,148,146,135],[160,160,158,155,153,154,151,140],[166,166,166,165,163,161,156,145],[169,169,169,169,167,163,156,146],
 [172,172,172,172,170,164,156,146],[176,176,176,176,173,166,158,147],[182,182,182,182,178,169,161,150],[190,190,190,190,186,176,166,154],[196,196,196,196,193,186,173,158],[197,197,197,196,194,187,173,158],[193,193,193,192,190,182,169,154],[190,190,189.5,188.5,186,177,164,150],[190,190,189,187.5,184,174,161,147],[190,190,189,187.5,184,174,161,147],[190,190,189,187.5,184,174,161,147]])
INNER=lambda x:np.maximum(37+(404-x)*.637,30);OUTER=lambda x:np.maximum(46+(405-x)*.66,41)       # the V's two edges along the bonnet: its flat top ends at the first, its bevel's foot is the second
VUP=[(120,0),(180,0),(215,3.5),(240,6),(284,9),(316,10.5),(361,12),(400,13),(425,13),(470,13)]
PROW=[(0,-9),(41,-4),(43,1),(62,27),(76,31),(90,35),(108,40),(120,44),(140,52),(175,75),(240,110)]                # ... and down the front: its half width at each height, to the point under the grille
NY=[0,40,75,94,120,145,165,185,205,216]
NOSE=even([-10,14,27,36,43,52,62,80,100,112,125,145,175,215],NY,[[453,450,445,441,432,420,400,375,342,319],[453,450,445,441,432,420,400,375,342,319],[453,450,445,441,432,420,400,375,342,319],[450,447,442,438,429,417,398,374,341,318],[439,437,433,428,420,408,393,374,347,322],[434,432,428,423,415,404,391,374,350,326],[434,432,428,423,415,405,392,376,354,330],[434,432,428,423,416,406,393,378,357,333],
 [431,429,425,420,413,403,391,376,356,332],[428,426,421,416,407,397,385,370,351,326],[424,421,414,408,399,388,376,361,342,316],[408,405,397,390,380,368,356,341,322,297],[388,385,376,368,357,345,332,317,297,275],[360,357,347,339,328,315,302,286,266,245]])
TAIL=even([-10,36,60,80,97,107,118,132,160,186,200,240],[0,40,67,98,120,145,165,185,205,216],[[405,404,402,396,390,383,375,363,342,324],[411,410,408,402,396,389,381,369,348,330],[412,411,409,403,398,392,384,372,351,332],[412,411,409,403,398,393,386,374,353,334],[409,408,406,401,396,390,383,372,351,333],[401,400,397,393,388,383,376,366,347,329],[399,398,396,392,388,383,376,365,345,326],
 [401,400,399,396,391,384,373,360,338,318],[406,406,405,403,399,392,378,362,337,315],[410,410,409,406,402,394,380,363,336,310],[409,409,408,405,401,393,378,360,333,306],[380,380,379,376,372,364,349,331,304,277]])
SIDE=table([400,330,289,240,178,117,20,-95,-170,-242,-300,-350,-400],[0,60,87,98,112,140,165,180,200],[[140]*9,[152,152,152,152,152,151,148,145,140],[166,166,166,166,166,165,161,157,150],[176,176,176,176,176,175,171,167,160],[181,181,181,181,181,180,174,168,160],[183,184,185,185,185,182,175,169,161],[184,186,187,187,187,184,177,172,164],[185,187,189,189,188,185,179,175,168],[186,187,188,188,187,185,180,176,169],[184,185,186,186,185,182,178,174,167],[180,181,182,182,181,178,173,169,162],[175,175,176,176,175,171,166,162,155],[168,168,168,168,167,163,158,154,147]])
WTOP=table([420,352,320,289,265,239,210,187,150],[130,150,168,185,200,216],[[113,116,117,114,108,100],[134,139,142,140,134,124],[143,149,152,150,143,132],[148,155,158,156,148,137],[151,158,161,159,151,139],[153,159,162,160,152,141],[155,160,161,158,151,141],[154,158,158,154,147,139],[150,151,150,146,140,133]])
WSIDE=table([420,370,345,300,265,230,195,150],[0,22,60,90,120,150],[[215,215,215,214,213,210],[207,207,208,210,211,209],[205,205,207,210,212,210],[206,206,209,213,214,212],[207,207,210,214,216,213],[207,207,210,213,214,210],[204,204,207,209,209,205],[196,196,198,199,198,194]])
SILL=[(0,204),(16,204),(30,201),(42,197),(60,195),(120,194)]
LEDGE=[(160,72),(171,58),(178,49),(184,43),(190,39),(197,37),(206,36),(216,35)];RISE=[(194,28),(182,19),(165,9),(140,2),(110,0),(-60,0),(-100,10),(-140,34),(-190,66)]
# the rear arches (Joe: like the Escort Cosworth's): a haunch. Its shoulder starts high by the tail lamps and runs forward into the door, with a nearly level shelf
# above it and a nearly upright face below, and the wheel's opening is a half circle cut in that face. AOUT: how far out the face is; SHOULDER: its top edge
AOUT=[(-50,183),(-90,185),(-112,188),(-132,192.2),(-147,197),(-165,202.2),(-187,207.5),(-212,211.7),(-235,213.7),(-265,215),(-290,214),(-320,209),(-350,201),(-385,192),(-430,182)]
SHOULDER=[(-50,40),(-66,48),(-90,70),(-110,98),(-124,124),(-134,135),(-147,136.6),(-165,138.7),(-187,141.4),(-212,145.6),(-235,148.5),(-260,154),(-285,158.5),(-320,162),(-360,160),(-400,152),(-430,144)]   # along the line Joe drew on his photo
BOTTOM=[(-480,36),(-342,30),(-333,28),(-197,18),(190,11),(339,13),(400,20),(430,23),(470,24)];ARCH=[(265,73.,79.),(-265,69.5,71.)];POSTS=(361.,-365.);POSTY=54.
SCREEN=[(0,217),(40,216),(80,211),(113,202),(148,186),(175,165)];BACK=[(0,-346),(60,-344),(99,-337),(120,-329),(150,-310)]
CROWN=[(240,160),(180,200),(110,235),(60,252),(0,266),(-60,276),(-110,279.5),(-160,279),(-210,274),(-260,260),(-300,241),(-345,212)]
CSIDE=[(230,136),(178,144),(117,148),(44,149),(-40,151),(-100,155),(-170,159),(-240,159),(-300,151),(-345,138),(-400,120)]
def smax(a,b,r): h=np.maximum(r-abs(a-b),0)/r;return np.maximum(a,b)+h*h*h*r/4
def smin(a,b,r): return -smax(-a,-b,r)
def field(X,Y,Z,blurred=False):
    """signed distance (nearly) on the grid X x Y x Z, y >= 0"""
    XY=np.meshgrid(X,Y,indexing='ij');YZ=np.meshgrid(Y,Z,indexing='ij');XZ=np.meshgrid(X,Z,indexing='ij');xx,yy,zz=X[:,None,None],Y[None,:,None],Z[None,None,:]
    f4=lambda a:a.astype('f4')
    def up(S,g=XY,add=0): a,b=g;h=S(a.ravel(),b.ravel()).reshape(a.shape)+add;k=1/np.sqrt(1+S(a.ravel(),b.ravel(),1,0)**2+S(a.ravel(),b.ravel(),0,1)**2).reshape(a.shape);return f4((zz-h[:,:,None])*k[:,:,None])
    def out(S): a,b=XZ;h=S(a.ravel(),b.ravel()).reshape(a.shape);k=1/np.sqrt(1+S(a.ravel(),b.ravel(),1,0)**2+S(a.ravel(),b.ravel(),0,1)**2).reshape(a.shape);return f4((yy-h[:,None,:])*k[:,None,:])
    def end(S,s,add=0): b,a=YZ;h=S(a.ravel(),b.ravel()).reshape(a.shape)+add;k=1/np.sqrt(1+S(a.ravel(),b.ravel(),1,0)**2+S(a.ravel(),b.ravel(),0,1)**2).reshape(a.shape);return f4((s*xx-h[None])*k[None])
    a,b=XY;t=np.clip((OUTER(a)-b)/np.maximum(OUTER(a)-INNER(a),1),0,1);rise=pch(VUP,X)[:,None];vee=rise*(t+.28*(1-np.clip(b/np.maximum(INNER(a),1),0,1)**2)**2)      # a flat bevel, a hard edge, then a slight rise to the middle
    pw=pch(PROW,Z);ed=np.clip((pw[None,:]-YZ[0])/4.5,0,1);prow=ed*pch([(38,0),(43,7.5),(62,8),(76,7.5),(100,8),(118,8.5),(130,9),(200,9)],Z)[None,:]
    top=up(TOP,add=vee);no=end(NOSE,1,prow);ta=end(TAIL,-1);door=out(SIDE);main=smax(top,door,14.)
    wing=smax(smax(up(WTOP),out(WSIDE),11.),f4(172.-xx+0*yy),12.);d=smin(main,wing,14.);rn=pch([(0,3),(38,3),(52,8),(76,20),(230,20)],Y)[None,:,None];d=smax(smax(d,no,f4(rn+0*zz)),ta,9.)
    sz=pch(SILL,Z)[None,:]+pch([(-200,1),(-60,-2),(60,-2),(140,1),(194,7)],X)[:,None]*np.clip((60-Z)/30,0,1)[None,:];sl=f4(yy-sz[:,None,:]);lt=pch(LEDGE,Y);kk=1/np.sqrt(1+np.gradient(lt,Y)**2);rs=pch(RISE,X);kr=1/np.sqrt(1+np.gradient(rs,X)**2)
    sl=smax(sl,f4((zz-lt[None,:,None]-rs[:,None,None])*kk[None,:,None]*kr[:,None,None]),4.);sl=smax(sl,f4(abs(xx+2)-196.),3.);d=smin(d,sl,4.)
    ey=pch(AOUT,X)[:,None,None];ao=f4(yy-ey-(140-zz)*.035);q=np.hypot((XZ[0]-ARCH[1][0])/ARCH[1][1],np.maximum(XZ[1]-63.5,0)/ARCH[1][2])*70-70;ao=ao-f4(1.8*np.clip((7-q)/2.5,0,1)*np.clip((q+6)/3,0,1))[:,None,:]   # the face, with a lip round the wheel's opening
    shelf=f4((zz-pch(SHOULDER,X)[:,None,None]-.16*np.minimum(ey-yy,45))*.98);skirt=smax(smax(shelf,ao,6.),f4(xx+46+0*yy),8.);skirt=smax(skirt,ta,30.);d=smin(d,skirt,f4(pch([(-420,24),(-360,18),(-310,8),(-250,6),(-140,5),(-120,7),(-60,14)],X)[:,None,None]))
    # cabin
    ys=pch(SCREEN,Y);yb=pch(BACK,Y);roof=pch(CROWN,X)[:,None]-8*(abs(Y)[None,:]/86.)**2.3;gr=np.gradient(pch(CROWN,X),X)[:,None]
    ro=f4((zz-roof[:,:,None])/np.sqrt(1+gr**2)[:,:,None]);t=(ys[None,:]-X[:,None])/160;sc=166+85*t+9*np.clip(4*t*(1-t),-1,1)*(1-.4*(Y/150)**2);sc=f4((zz-sc[:,:,None])*.88)
    t=(X[:,None]-yb[None,:])/85;ba=196+68*t+5*np.clip(4*t*(1-t),-1,1)*(1-.8*(Y/120)**2);ba=f4((zz-ba[:,:,None])*.78)
    h=np.maximum((Z-199)/62,-.5);si=(pch(CSIDE,X)[:,None]-37*h[None]+3*np.clip(4*h*(1-h),-1,1)[None]);si=f4((yy-si[:,None,:])*.86)
    cab=smax(smax(smax(sc,ro,16.),ba,20.),si,15.);cab=smax(cab,f4(158.-zz+0*yy),2.);d=smin(d,cab,8.)
    return d
