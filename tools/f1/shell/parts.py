"""Everything on the car but its shell: wings, driver, posts and wheels. Each part: corners, faces, material, panels.
Millimetres, x forward, y left, z up."""
import numpy as np
from math import cos,sin,pi
OUT={}
def add(name,v,f,mat,panel=None,smooth=35): OUT[name]=dict(v=np.asarray(v,float),f=[tuple(int(i) for i in q) for q in f],mat=mat,panel=panel,smooth=smooth)
def pc(x,y,q): return np.interp(q,x,y)
def sheet(P,t,flip=False):
    """a skin: P[i,j] points, given a thickness t downwards; returns corners, faces, which side each face is on"""
    n,m,_=P.shape;du=np.gradient(P,axis=0);dv=np.gradient(P,axis=1);N=np.cross(du,dv);N/=np.linalg.norm(N,axis=2)[...,None]
    if flip: N=-N
    V=np.concatenate([P.reshape(-1,3),(P-N*t).reshape(-1,3)]);o=n*m;F=[];S=[];I=lambda i,j:i*m+j
    for i in range(n-1):
        for j in range(m-1):
            q=(I(i,j),I(i+1,j),I(i+1,j+1),I(i,j+1));q=q[::-1] if flip else q;F.append(q);S.append(0);F.append(tuple(k+o for k in q[::-1]));S.append(1)
    ring=[I(i,0) for i in range(n)]+[I(n-1,j) for j in range(1,m)]+[I(i,m-1) for i in range(n-2,-1,-1)]+[I(0,j) for j in range(m-2,0,-1)]
    for a,b in zip(ring,ring[1:]+ring[:1]): q=(b,a,a+o,b+o);F.append(q[::-1] if flip else q);S.append(2)
    return V,F,S
def plate(pts,y0,y1,yf=None):
    """a flat outline in x,z made thick from y0 to y1 (yf: how far it leans at a height)"""
    p=np.array(pts,float);a=sum(p[i-1][0]*p[i][1]-p[i][0]*p[i-1][1] for i in range(len(p)))
    if a>0: p=p[::-1]
    n=len(p);g=(lambda z:0) if yf is None else yf;lo,hi=min(y0,y1),max(y0,y1)
    V=[(x,hi+g(z),z) for x,z in p]+[(x,lo+g(z),z) for x,z in p];F=[tuple(range(n)),tuple(range(2*n-1,n-1,-1))];F+=[(j,i,i+n,j+n) for i,j in((k,(k+1)%n) for k in range(n))];return V,F
def rnd(pts,r,n=4):
    out=[];P=[np.array(p,float) for p in pts]
    for i,p in enumerate(P):
        a,b=P[i-1],P[(i+1)%len(P)];u,v=a-p,b-p;k=min(r,np.linalg.norm(u)*.45,np.linalg.norm(v)*.45);q0=p+u/np.linalg.norm(u)*k;q1=p+v/np.linalg.norm(v)*k
        for t in np.linspace(0,1,n+1): out.append(tuple(q0*(1-t)**2+p*2*t*(1-t)+q1*t*t))
    return out
ss=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
def make(hi):
    OUT.clear()
    # ------------------------------------------------ front wing: flat in the middle, a scooped blade each side
    Y=np.r_[0,6,12,14.5,17,20,23,27,32,38,45,53,62,72,84.6] if not hi else np.r_[0,4,8,12,13.5,15,16.5,18,20,22,24,27,30,34,38,43,48,54,60,66,72,78,84.6]
    s=np.linspace(0,1,9 if not hi else 25);Y=np.r_[-Y[:0:-1],Y]
    le=pc([0,8,18,84.6],[239.6,238.6,235.2,212.4],abs(Y));te=pc([0,14,16,19,23,28,34,40,50,60,70,84.6],[206,206,204,199.5,197.4,195.4,192.2,188.6,183.6,178.8,174.8,172],abs(Y))
    P=np.zeros((len(Y),len(s),3))
    for i,y in enumerate(Y):
        a=abs(y);c=np.clip((s-.1)/.9,0,1);h=15.5*ss(13.5,31,a);g=c**1.45;rib=sum(1.*np.exp(-((s-k)/.035)**2) for k in(.4,.68))*ss(20,34,a)*(1 if hi else 0)
        P[i]=np.stack([le[i]+(te[i]-le[i])*s,0*s+y,6.2+h*g+1.8*(1-ss(12,20,a))*ss(0,.15,s)+rib*(1-.6*ss(74,84,a))],-1)
    V,F,S=sheet(P,1.5);S=np.array(S);F=np.array(F,object)
    add('fwing',V,[f for f,k in zip(F,S) if k!=1],'Paint','fwing');add('fwing_under',V,[f for f,k in zip(F,S) if k==1],'Underside')
    ep=rnd([(171.4,41),(203,43),(211,38.5),(216.6,9),(214.6,5),(176,5),(172.2,9)],3.2,4 if hi else 1)
    for sg,n in((1,'fendl'),(-1,'fendr')): v,f=plate(ep,sg*84.6,sg*86.2);add(n,v,f,'Paint',n)
    if hi:
        for k,(x,y,l) in enumerate([(207,42,7),(196,62,7),(190,44,6),(181,66,6)]):
            for sg in(1,-1):
                zz=8.5+15.5*max(0,((pc([18,84.6],[235.2,212.4],y)-x)/(pc([18,84.6],[235.2,212.4],y)-pc([23,28,34,40,50,60,70,84.6],[197.4,195.4,192.2,188.6,183.6,178.8,174.8,172],y))-.1)/.9)**1.45
                v,f=plate([(x-l/2,zz-2),(x+l/2,zz-3),(x+l/2,zz-1.6),(x-l/2,zz+.9)],sg*y-.5,sg*y+.5);add(f'tab{k}{sg}',v,f,'Underside')
    # what holds it: two webs up to the nose, and the bar back to the chassis
    for sg in(1,-1): v,f=plate([(228,7),(204,7),(204,19.5),(212,19.5)],sg*4-.9,sg*4+.9);add(f'web{sg}',v,f,'Underside')
    # ------------------------------------------------ rear wing
    y=np.r_[-58.4,-54,-48,-40,-28,-14,0,14,28,40,48,54,58.4] if not hi else np.linspace(-58.4,58.4,35);s=np.linspace(0,1,8 if not hi else 21)
    def upper(q): return pc([0,.22,.42,.6,.78,.9,1],[-162,-171,-179,-186.5,-194,-199.4,-203.8],q),pc([0,.22,.42,.6,.78,.9,1],[82.6,81.8,82.6,85.2,90.6,96,102.4],q)
    if hi: b_=upper;upper=lambda q:tuple(sum(b_(np.clip(q+k,0,1)-0)[a]*w for k,w in((-.05,.25),(0,.5),(.05,.25))) if a else b_(q)[0] for a in(0,1))
    lim=1-.07*np.clip((abs(y)-40)/18.4,0,1)**2.2;P=np.zeros((len(y),len(s),3))
    for i,yy in enumerate(y): xx,zz=upper(s*lim[i]);P[i]=np.stack([xx,0*s+yy,zz],-1)
    V,F,S=sheet(P,1.4);add('rwing',V,[f for f,k in zip(F,S) if k!=1],'Paint','rwing');add('rwing_under',V,[f for f,k in zip(F,S) if k==1],'Paint','rback')
    ylo=48.6;lean=lambda z:-(58.4-ylo)*np.clip((82-z)/32,0,1.1)**1.25
    zl=lambda a:pc([0,10,25,38,ylo],[60.5,60,58,53.6,50],a);yy=np.linspace(-1,1,13 if not hi else 31);s=np.linspace(0,1,5 if not hi else 13);P=np.zeros((len(yy),len(s),3))
    for i,q in enumerate(yy):
        z=zl(abs(q)*ylo)+17*s**1.35*(1-.25*(1-abs(q)));wide=58.4+np.array([lean(k) for k in z]);P[i]=np.stack([-165.4-27*s,q*wide,z],-1)
    V,F,S=sheet(P,1.3);add('rlow',V,[f for f,k in zip(F,S) if k!=1],'Underside');add('rlow_under',V,[f for f,k in zip(F,S) if k==1],'Paint','rback')
    up=[upper(q) for q in np.linspace(0,.8,5 if not hi else 11)];lo=[(-165.4-27*q,50+17*q**1.35-1) for q in np.linspace(0,1,4 if not hi else 9)]
    ed=[(-162,82.4),(-163,74),(-164,62)]+lo+[(-196,79),(-199,87)]+[(float(a),float(b)) for a,b in up[:0:-1]]
    for sg,n in((1,'rendl'),(-1,'rendr')):
        v,f=plate(ed,0,1.4);v=[(a,sg*(58.4+lean(c)+(b if sg>0 else b)),c) for a,b,c in v];f=f if sg>0 else [q[::-1] for q in f]
        add(n,v,f,'Paint',n)
    for sg in(1,-1):
        v,f=plate(rnd([(-161.5,81),(-163,86.6),(-168,86.2),(-186,83),(-178,81),(-173,66),(-170,52),(-169,42),(-158,40),(-161,52),(-163.4,66)],2,3 if hi else 1),sg*6.4-.9,sg*6.4+.9);add(f'strut{sg}',v,f,'Underside')
    v,f=plate([(-162,59),(-172,59),(-172,61.4),(-162,61.4)],-6,6);add('tie',v,f,'Underside')
    # ------------------------------------------------ the driver
    def ball(c,r,n,m,shape=None):
        v=[];f=[]
        for i in range(n+1):
            t=pi*i/n
            for j in range(m):
                p=2*pi*j/m;q=np.array([sin(t)*cos(p)*r[0],sin(t)*sin(p)*r[1],cos(t)*r[2]]);v.append(shape(q)+c if shape else q+c)
        for i in range(n):
            for j in range(m): a,b=i*m+j,i*m+(j+1)%m;f.append((a,a+m,b+m,b))
        return v,f
    def helm(q):
        x,y,z=q;k=1-.13*np.clip(-z/14,0,1)*(1 if abs(y)>0 else 1);x2=x+2.4*np.clip(-z/9,0,1)*np.clip(x/8,0,1)-1.2*np.clip(z/14,0,1)*np.clip(x/14,-1,1);return np.array([x2,y*k,max(z,-12.5)])
    v,f=ball(np.array([25.4,0,65.4]),(15.2,12.9,14.4),12 if not hi else 26,16 if not hi else 40,helm);add('helmet',v,f,'Paint','helmet',60)
    # shoulders, arms and hands on the wheel, seen in the cockpit's opening
    n=9 if not hi else 25;m=9 if not hi else 25;P=np.zeros((n,m,3))
    for i,yy in enumerate(np.linspace(-11.4,11.4,n)):
        for j,xx in enumerate(np.linspace(66,18,m)):
            a=abs(yy);arm=np.exp(-((a-(8.2-.085*(xx-20)))/2.5)**2);ch=np.clip(1-((yy/7)**2),0,1);z=47.6+arm*(6.4-.05*(xx-20))*(1-ss(58,64,xx))+ch*4.2*(1-ss(38,56,xx));P[i,j]=(xx,yy,z)
    V,F,S=sheet(P,.8);add('driver',V,[q for q,k in zip(F,S) if k==0],'Paint','driver',50)
    v,f=ball(np.array([61,0,54.]),(1.1,6.4,3.9),4,10 if not hi else 20);add('steerwheel',v,f,'Underside',None,60)
    v,f=plate([(12,47),(74,47),(74,46),(12,46)],-15,15);add('tray',v,f,'Underside')
    # ------------------------------------------------ body posts
    def cyl(c,r,z0,z1,n): return [(c[0]+r*cos(2*pi*i/n),c[1]+r*sin(2*pi*i/n),z) for z in(z0,z1) for i in range(n)],[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)]+[tuple(range(n,2*n))]
    for k,(x,y,z0,z1) in enumerate([(-20.2,42.4,40,60.4),(-20.2,-42.4,40,60.4),(171,0,38,56.5)]): v,f=cyl((x,y),2.4,z0,z1,7 if not hi else 18);add(f'post{k}',v,f,'Clip')
    if hi:
        for k,(x,y,z) in enumerate([(-20.2,42.4,53.6),(-20.2,-42.4,53.6),(171,0,52)]):
            v,f=[],[]
            for a,b in(((-9,-2.9),(4,-2.9)),((-9,2.9),(4,2.9)),((4,-2.9),(6.4,0)),((4,2.9),(6.4,0))):
                p=np.array([x+a[0],y+a[1],z]);q=np.array([x+b[0],y+b[1],z]);d=(q-p)/np.linalg.norm(q-p);u=np.cross(d,[0,0,1]);o=len(v)
                for e in(p,q): v+=[tuple(e+.55*(u*cos(2*pi*i/6)+np.array([0,0,1])*sin(2*pi*i/6))) for i in range(6)]
                f+=[(o+i,o+(i+1)%6,o+6+(i+1)%6,o+6+i) for i in range(6)]
            add(f'pin{k}',v,f,'Bolt')
    return dict(OUT)
def wheel(R,half,rim,dish,hi):
    """a foam tyre on a ten-spoke wheel; its outer face towards +z here, axle z, z = 0 half way across the tyre"""
    W={};n=20 if not hi else 56
    def lathe(nm,prof,mat,n=n,sm=45):
        v=[(r*cos(2*pi*i/n),r*sin(2*pi*i/n),z) for r,z in prof for i in range(n)];f=[(a*n+i,(a+1)*n+i,(a+1)*n+(i+1)%n,a*n+(i+1)%n) for a in range(len(prof)-1) for i in range(n)];W[nm]=dict(v=np.array(v),f=f,mat=mat,smooth=sm)
    c=[(rim,half-.6),(rim+1.5,half),(R-6,half-.2)]+[(R-6+6*sin(t),half-.2-6+6*cos(t)) for t in np.linspace(0,pi/2,3 if not hi else 8)[1:]]
    lathe('tyre',c+[(r,-z) for r,z in c[::-1]],'Foam')
    face=half-dish
    lathe('rim',[(rim+.2,half-.5),(rim+.2,half+.6),(rim-1.4,half+.6),(rim-1.5,half-2)][::-1],'Rim',sm=30);lathe('barrel',[(rim-1.5,half-2),(rim-1.6,face),(rim-2.4,face-2.4),(rim-1.8,-half),(rim+.2,-half)][::-1],'Barrel',sm=30)
    lathe('hub',[(0,face+1.2),(4.4,face+1.2),(7.6,face-.6),(7.6,face-3.6)],'Rim',12 if not hi else 32,30);lathe('nut',[(0,face+5.6),(2,face+5.6),(2,face+4),(3.4,face+3.6),(3.4,face+1.2)],'Bolt',6 if not hi else 12,30)
    v,f=[],[]
    for k in range(10):
        a=2*pi*k/10;e=np.array([cos(a),sin(a),0]);t=np.array([-sin(a),cos(a),0]);o=len(v)
        for r,w,z0,z1 in((6.6,1.9,face-3.2,face+.2),(rim-1.2,1.25,face-2.6,face-.2)): v+=[tuple(e*r+t*q+np.array([0,0,z])) for q,z in((-w,z0),(w,z0),(w*.7,z1),(-w*.7,z1))]
        f+=[(o+i,o+(i+1)%4,o+4+(i+1)%4,o+4+i) for i in range(4)]
    W['spokes']=dict(v=np.array(v),f=f,mat='Rim',smooth=20);
    for k,p in(('back',[(rim-1.8,-half+6),(0,-half+6)]),('back2',[(0,-half+6),(rim-1.8,-half+6)])): lathe(k,p,'Dark',12 if not hi else 32)
    return W
