"""The shell's surfaces, from measured points. mm: x forward (0 half way between the axles), y left, z up from the road."""
import numpy as np
from scipy.interpolate import RectBivariateSpline,PchipInterpolator
UP=14.                                                      # the photos' shell lies on the ground; on the car it sits this much higher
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
# the top: bonnet, waist and boot
TOP=even([480,440,400,352,316,289,240,187,117,20,-80,-220,-280,-343,-388,-422,-452,-480],[0,40,80,110,140,165,185,210],[
 [128,127,122,115,105,96,88,80],[145,144,138.5,131,122,113,106,98],[160.5,159.5,154.5,148,140,132,125,116],[174,173,169,163.5,155,147,139,130],[181.5,180.5,177,172,164.5,156,149,142],[185.5,184.5,182,178,171,163,155,148],
 [190,189,186.5,183,176.5,168,158,150],[193,192,190.5,188.5,184,177,168,160],[197,197,197,196,194,187,178,168],[202,202,202,201,199,191,182,172],[205,205,205,204,202,193,184,174],[208,208,208,207,204,193,184,174],[209,209,208,207,202,190,181,170],
 [210,210,209,206,199,187,178,168],[210,209.5,207.5,203.5,195,183,174,164],[209,208,205.5,201,192,180,171,161],[210,209,206,200,189,177,168,158],[210,209,206,200,189,177,168,158]])
# the nose and the tail: how far they reach at each width and height
NY=[0,40,75,94,120,145,165,185,205,216]
NOSE=even([-10,14,35,60,90,115,135,150,175,215],NY,[[462,462,460,457,449,438,427,405,370,338],[463,463,461,458,450,439,428,406,371,340],[465,464,460,457,449,439,428,408,375,346],[460,459,455,452,444,433,420,402,373,350],[456,455,450,446,436,424,410,390,361,341],[452,451,445,440.5,430,415,397,374,345,327],
 [447,445,434,425,408,388,365,341,318,300],[440,437,424,413,394,372,347,322,298,280],[422,418,403,390,368,345,320,295,270,252],[390,386,370,355,332,308,283,258,233,215]])
TAIL=even([-10,40,72,100,125,150,172,188,206,240],[0,40,67,98,120,133,146,155,170,200],[[446,444,440,432,424,416,406,396,372,330],[455,453,449,441,431,423,411,400,376,330],[464,462,457,449,441,434,421,404,378,330],[468,466,462,454,445,438,425,407,380,330],[467,465,461,453,443,436,424,406,380,330],[460,458,454,446,437,430,419,403,378,330],
 [452,450,446,439,430,423,412,398,374,330],[446,444,440,433.5,425,417.5,406,394,370,330],[450,448.5,444.5,437.5,428,419,406,393,369,330],[445,443,439,430,420,410,395,380,350,320]])
# the sides, by length and height: doors and rear quarters; the front wings; the sills
SIDE=table([400,330,289,240,178,117,20,-95,-170,-242,-300,-388,-440],[0,60,87,98,112,140,165,180,200],[
 [140]*9,[150,150,150,149,149,147,145,142,138],[166,166,166,165,165,163,160,157,150],[178,178,178,177,177,175,172,169,162],[181,180,179.5,184.2,183.4,181,178,176,170],[182,181,180.5,185.2,184.4,182.5,179.5,177.5,171],[183,182,181.5,186.2,185.4,183,180,178,172],[183,182,181.5,186.2,185.4,183,179.5,177,170],[179.5,179,178.75,180.6,180.2,178,174,171,164],
 [174,174,174,173,173,171,168,165,158],[168,168,168,167,167,165,163,160,154],[161,161,161,160,160,159.5,158.5,157,152],[160,160,160,160,160,159,158,156,150]])
WTOP=table([420,352,320,289,265,239,210,187,170],[130,150,168,185,200,216],[[138,133,127,121,115,108],[153,150,146,140,133,124],[163,161,157.5,152,146,137],[169,167,164,158.5,152.5,143],[171,169.5,166.5,161,155,146],[171,170,166,160,155,147],[168,166,161,156,153,146],[164,161,157,152.5,149.5,144],[162,159,155,151,149,144]])
WSIDE=table([420,370,345,325,300,270,230,178,160],[0,22,60,90,120,150],[[222,222,221,220,219,217],[209,210,213,214,213,210],[206,208,211.5,212.5,212,209.5],[206,207,209.5,210.5,210,208],[207,207,207,208,208,207],[208.5,208,206.5,206.5,207,206.5],[210,209.5,206.5,205.5,205,204],[212,211.5,207.5,204.5,202.5,201],[212,211.5,207.5,204.5,202.5,201]])
SILL=[(0,215),(17,214),(34,211.5),(47,208.5),(60,207.5),(120,206.5)]
LEDGE=[(160,96),(171,80),(178,66),(184,56.5),(190,51),(197,48.5),(206,47.5),(214,47)];RISE=[(182,86),(177,60),(171,33),(163,13),(151,3),(130,0),(-80,0),(-120,8),(-160,27),(-205,57)]   # the sill's top: hollow, then a flat ledge; it sweeps up into both arches
# the rear arches: a flat-topped box each side that ramps up over the wheel and is cut off square behind
ATOP=[(-150,74),(-174,85),(-199,101),(-225,126),(-250,146.5),(-275,155),(-320,157.5),(-390,153)]
AOUT=[(-160,179),(-174,186),(-199,196),(-225,203),(-255,206.5),(-300,208),(-350,204),(-390,197)]
ACUT=-388.
BOTTOM=[(-480,62),(-389.5,58),(-386,52),(-334,36),(-200,17),(200,17),(330,17),(470,16)];BUMPER=[(0,61),(100,62),(150,64),(170,68)];ARCH=[(265,69.5,68.),(-265,69.5,71.)];POSTS=(352.,-402.)
# the cabin: windscreen, roof, back window and sides
SCREEN=[(0,210),(40,208.5),(75,203),(113,192),(148,176),(175,158)];BACK=[(0,-364),(60,-360.5),(99,-352),(120,-343),(150,-326)]
CROWN=[(240,180),(180,223),(110,257),(48,275),(0,284),(-74,289.5),(-147,287.5),(-200,281),(-253,269.5),(-300,253),(-360,226)]
CSIDE=[(230,138),(178,148.5),(117,154),(44,157),(-40,158.5),(-100,157.5),(-170,154.5),(-220,151),(-278,142.5),(-343,127),(-380,118)]
def smax(a,b,r): h=np.maximum(r-abs(a-b),0)/r;return np.maximum(a,b)+h*h*h*r/4
def smin(a,b,r): return -smax(-a,-b,r)
def field(X,Y,Z,blurred=False):
    """signed distance (nearly) on the grid X x Y x Z, y >= 0"""
    XY=np.meshgrid(X,Y,indexing='ij');YZ=np.meshgrid(Y,Z,indexing='ij');XZ=np.meshgrid(X,Z,indexing='ij');xx,yy,zz=X[:,None,None],Y[None,:,None],Z[None,None,:]
    f4=lambda a:a.astype('f4')
    def up(S,g=XY): a,b=g;h=S(a.ravel(),b.ravel()).reshape(a.shape);k=1/np.sqrt(1+S(a.ravel(),b.ravel(),1,0)**2+S(a.ravel(),b.ravel(),0,1)**2).reshape(a.shape);return f4((zz-h[:,:,None])*k[:,:,None])
    def out(S): a,b=XZ;h=S(a.ravel(),b.ravel()).reshape(a.shape);k=1/np.sqrt(1+S(a.ravel(),b.ravel(),1,0)**2+S(a.ravel(),b.ravel(),0,1)**2).reshape(a.shape);return f4((yy-h[:,None,:])*k[:,None,:])
    def end(S,s): b,a=YZ;h=S(a.ravel(),b.ravel()).reshape(a.shape);k=1/np.sqrt(1+S(a.ravel(),b.ravel(),1,0)**2+S(a.ravel(),b.ravel(),0,1)**2).reshape(a.shape);return f4((s*xx-h[None])*k[None])
    lip=3.2*np.clip((333-XY[0])/-9+1,0,1)*0;top=up(TOP);no=end(NOSE,1);ta=end(TAIL,-1)
    zc=pch([(-215,130),(-199,125),(-149,109),(-98,100),(-50,96),(60,97),(110,103),(150,113)],X)[:,None,None];on=(np.clip((X-ACUT-160)/40,0,1)*np.clip((172-X)/14,0,1))[:,None,None]
    door=out(SIDE)+f4(on*np.clip((zc-zz)*.5,-1.2*np.exp(-((zz-zc)/9.)**2),6.5))   # a crease along the doors, and they tuck in under it
    main=smax(top,door,13.)
    wing=smax(smax(up(WTOP),out(WSIDE),7.),f4(178.-xx+0*yy),2.5);d=smax(smax(smin(main,wing,7.),no,12.),ta,6.)
    sz=pch(SILL,Z)[None,:];sl=f4(yy-sz[:,:,None].transpose(0,2,1)+1.5*np.clip((-60-xx)/140,0,1));lt=pch(LEDGE,Y);kk=1/np.sqrt(1+np.gradient(lt,Y)**2);rs=pch(RISE,X);kr=1/np.sqrt(1+np.gradient(rs,X)**2)
    sl=smax(sl,f4((zz-lt[None,:,None]-rs[:,None,None])*kk[None,:,None]*kr[:,None,None]),3.);sl=smax(sl,f4(abs(xx+13)-192.),4.);d=smin(d,sl,3.)
    arch=smax(f4((zz-(pch(ATOP,X)[:,None]+(196-Y[None,:])*.03)[:,:,None])*(1/np.sqrt(1+np.gradient(pch(ATOP,X),X)**2))[:,None,None]),f4((yy-pch(AOUT,X)[:,None,None]-np.clip((60-zz)*.02,0,2))*1.),3.5)
    arch=smax(smax(arch,f4(xx+160+0*yy),4.),f4(ACUT-xx+0*yy),2.);d=smin(d,arch,4.)
    # cabin
    ys=pch(SCREEN,Y);yb=pch(BACK,Y);roof=pch(CROWN,X)[:,None]-8*(abs(Y)[None,:]/86.)**2.3;gr=np.gradient(pch(CROWN,X),X)[:,None]
    ro=f4((zz-roof[:,:,None])/np.sqrt(1+gr**2)[:,:,None]);t=(ys[None,:]-X[:,None])/160;sc=194+76*t+7*np.clip(4*t*(1-t),-1,1)*(1-.4*(Y/150)**2);sc=f4((zz-sc[:,:,None])*.905)
    t=(X[:,None]-yb[None,:])/110;ba=206+56*t+7*np.clip(4*t*(1-t),-1,1)*(1-.8*(Y/120)**2);ba=f4((zz-ba[:,:,None])*.89)
    h=(Z-199)/62;si=(pch(CSIDE,X)[:,None]-34*h[None]+2.5*np.clip(4*h*(1-h),-1,1)[None]);si=f4((yy-si[:,None,:])*.877)
    cab=smax(smax(smax(sc,ro,15.),ba,22.),si,11.);cab=smax(cab,f4(150.-zz+0*yy),2.);d=smin(d,cab,3.)
    return d
