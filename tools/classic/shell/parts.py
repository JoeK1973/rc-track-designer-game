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
    # ------------------------------------------------ front wing: a flat plane right across, and a flap each side that sweeps up and back at its end
    Y=np.r_[0,7,12.5,14.5,20,28,36,43,49,54,58,63.4] if not hi else np.r_[0,4,8,12,13.4,14.6,17,21,26,31,36,40,44,47,50,53,55.5,58,60.5,63.4]
    s=np.r_[0,.12,.4,.41,.55,.7,.85,1] if not hi else np.r_[0,.03,.07,.14,.25,.385,.4,.41,.45,np.linspace(.5,1,14)];Y=np.r_[-Y[:0:-1],Y]
    P=np.zeros((len(Y),len(s),3))
    for i,y in enumerate(Y):
        a=abs(y);le=pc([0,63.4],[199.4,197.4],a);te=pc([0,13.4,14.5,26,34,40,46,51,55,58,63.4],[180,180,169,168.4,166.4,163.4,158.6,153.4,149.6,148.4,148],a);on=ss(12.5,14.6,a);hinge=178.6
        x=np.where(s<=.4,le+(hinge-le)*s/.4,hinge+(te-hinge)*(s-.4)/.6) if a>13 else le+(te-le)*s
        k=np.clip((hinge-x)/30,0,1.1);z=19.4+1.1*np.clip((le-x)/20,0,1)+on*((s>.405)*1.5+25*k**1.25);z[0]-=.7;P[i]=np.stack([x,0*s+y,z],-1)
    V,F,S=sheet(P,1.4);S=np.array(S);F=np.array(F,object)
    add('fwing',V,[f for f,k in zip(F,S) if k!=1],'Paint','fwing');add('fwing_under',V,[f for f,k in zip(F,S) if k==1],'Underside')
    ep=[(199.6,17),(199,20.4),(186,26.4),(170,35),(158,42),(148.6,46.6),(144.4,46),(148.6,37),(154.6,28),(164,20),(172,17)]
    if hi: ep=rnd(ep,2,3)
    for sg,n in((1,'fendl'),(-1,'fendr')): v,f=plate(ep,sg*63.4,sg*64.9,lambda z:sg*(z-17)*.045);add(n,v,f,'Paint',n)
    if hi:      # the flap's slot, seen as a dark line
        for sg in(1,-1): v,f=plate([(179.6,21),(177.8,21.4),(177.8,21.8),(179.6,21.4)],sg*15,sg*63);add(f'slot{sg}',v,f,'Underside')
    for sg in(1,-1): v,f=plate([(186,20),(170,20),(170,41),(178,42),(181,32)],sg*4-.9,sg*4+.9);add(f'web{sg}',v,f,'Underside')
    # ------------------------------------------------ rear wing
    W=50.;y=np.linspace(-W,W,9 if not hi else 25);s=np.linspace(0,1,8 if not hi else 21)
    def upper(q): return pc([0,.2,.4,.6,.78,.9,1],[-150.6,-157,-163.4,-169.6,-175,-178.4,-181.4],q),pc([0,.2,.4,.6,.78,.9,1],[79.4,77.6,77,78,81.4,85.4,90.6],q)
    if hi: b_=upper;upper=lambda q:tuple(sum(b_(np.clip(q+k,0,1)-0)[a]*w for k,w in((-.05,.25),(0,.5),(.05,.25))) if a else b_(q)[0] for a in(0,1))
    P=np.zeros((len(y),len(s),3))
    for i,yy in enumerate(y): xx,zz=upper(s);P[i]=np.stack([xx,0*s+yy,zz],-1)
    V,F,S=sheet(P,1.4);add('rwing',V,[f for f,k in zip(F,S) if k!=1],'Paint','rwing');add('rwing_under',V,[f for f,k in zip(F,S) if k==1],'Paint','rback')
    s=np.linspace(0,1,4 if not hi else 9);P=np.zeros((len(y),len(s),3))
    for i,yy in enumerate(y): P[i]=np.stack([-154.4-26*s,0*s+yy,57.4+3.4*s**1.5],-1)
    V,F,S=sheet(P,1.3);add('rlow',V,[f for f,k in zip(F,S) if k!=1],'Underside');add('rlow_under',V,[f for f,k in zip(F,S) if k==1],'Paint','rback')
    ed=rnd([(-147.4,90.4),(-149,62),(-160,29),(-178.6,29),(-181.6,91.4)],3.4,5 if hi else 2)
    for sg,n in((1,'rendl'),(-1,'rendr')): v,f=plate(ed,sg*W,sg*(W+1.5));add(n,v,f,'Paint',n)
    for sg in(1,-1):
        v,f=plate(rnd([(-160,58),(-160,41),(-155,41),(-154.4,52),(-156,60)] if 0 else [(-157,42),(-157,60),(-168,60),(-166,50),(-164,42)],2,3 if hi else 1),sg*6.4-.9,sg*6.4+.9);add(f'strut{sg}',v,f,'Underside')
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
    v,f=ball(np.array([1.6,0,67.2]),(15.2,12.9,14.4),12 if not hi else 26,16 if not hi else 40,helm);add('helmet',v,f,'Paint','helmet',60)
    # shoulders, arms and hands on the wheel, seen in the cockpit's opening
    n=9 if not hi else 25;m=9 if not hi else 25;P=np.zeros((n,m,3))
    for i,yy in enumerate(np.linspace(-11.4,11.4,n)):
        for j,xx in enumerate(np.linspace(66,18,m)):
            a=abs(yy);arm=np.exp(-((a-(8.2-.085*(xx-20)))/2.5)**2);ch=np.clip(1-((yy/7)**2),0,1);z=47.6+arm*(6.4-.05*(xx-20))*(1-ss(58,64,xx))+ch*4.2*(1-ss(38,56,xx));P[i,j]=(xx-24,yy*1.12,z+4.4)
    V,F,S=sheet(P,.8);add('driver',V,[q for q,k in zip(F,S) if k==0],'Paint','driver',50)
    v,f=ball(np.array([38,0,58.6]),(1.1,6.4,3.9),4,10 if not hi else 20);add('steerwheel',v,f,'Underside',None,60)
    v,f=plate([(-13,51),(49.4,51),(49.4,50),(-13,50)],-17.6,17.6);add('tray',v,f,'Underside')
    # ------------------------------------------------ body posts
    def cyl(c,r,z0,z1,n): return [(c[0]+r*cos(2*pi*i/n),c[1]+r*sin(2*pi*i/n),z) for z in(z0,z1) for i in range(n)],[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)]+[tuple(range(n,2*n))]
    for k,(x,y,z0,z1) in enumerate([(-6.6,46.2,36,64.6),(-6.6,-46.2,36,64.6),(181,0,30,58.4)]): v,f=cyl((x,y),2.4,z0,z1,7 if not hi else 18);add(f'post{k}',v,f,'Clip')
    if hi:
        for k,(x,y,z) in enumerate([(-6.6,46.2,59.4),(-6.6,-46.2,59.4),(181,0,53.6)]):
            v,f=[],[]
            for a,b in(((-9,-2.9),(4,-2.9)),((-9,2.9),(4,2.9)),((4,-2.9),(6.4,0)),((4,2.9),(6.4,0))):
                p=np.array([x+a[0],y+a[1],z]);q=np.array([x+b[0],y+b[1],z]);d=(q-p)/np.linalg.norm(q-p);u=np.cross(d,[0,0,1]);o=len(v)
                for e in(p,q): v+=[tuple(e+.55*(u*cos(2*pi*i/6)+np.array([0,0,1])*sin(2*pi*i/6))) for i in range(6)]
                f+=[(o+i,o+(i+1)%6,o+6+(i+1)%6,o+6+i) for i in range(6)]
            add(f'pin{k}',v,f,'Bolt')
    return dict(OUT)
def wheel(R,half,rim,dish,hi):
    """a foam tyre on its wheel; its outer face towards +z here, axle z, z = 0 half way across the tyre. In front a pale one with
    ten thin spokes in pairs; at the back a black, deep one with slots in its face"""
    W={};n=20 if not hi else 56;back=dish>12;RIM='Barrel' if back else 'Rim'
    def lathe(nm,prof,mat,n=n,sm=45):
        v=[(r*cos(2*pi*i/n),r*sin(2*pi*i/n),z) for r,z in prof for i in range(n)];f=[(a*n+i,(a+1)*n+i,(a+1)*n+(i+1)%n,a*n+(i+1)%n) for a in range(len(prof)-1) for i in range(n)];W[nm]=dict(v=np.array(v),f=f,mat=mat,smooth=sm)
    k=4.5 if back else 3.6;c=[(rim,half-.6),(rim+1.2,half),(R-k,half-.2)]+[(R-k+k*sin(t),half-.2-k+k*cos(t)) for t in np.linspace(0,pi/2,3 if not hi else 8)[1:]]
    lathe('tyre',c+[(r,-z) for r,z in c[::-1]],'Foam')
    face=half-dish
    lathe('rim',[(rim+.2,half-.5),(rim+.2,half+.6),(rim-1.2,half+.6),(rim-1.3,half-2)][::-1],RIM,sm=30);lathe('barrel',[(rim-1.3,half-2),(rim-2.2,face+.6),(rim-3.,face-2.4),(rim-1.8,-half),(rim+.2,-half)][::-1],RIM,sm=30)
    lathe('hub',[(0,face+1.2),(4.2,face+1.2),(6.6,face-.6),(6.6,face-3.6)],RIM,12 if not hi else 32,30);lathe('nut',[(0,face+4.6),(1.6,face+4.6),(1.6,face+3.6),(3.2,face+3.4),(3.2,face+1.2)],'Nut',6 if not hi else 12,30)
    v,f=[],[];N=6 if back else 10
    for k in range(N):
        a=2*pi*k/N if back else 2*pi*(k//2)/5+(.2 if k%2 else -.2);e=np.array([cos(a),sin(a),0]);t=np.array([-sin(a),cos(a),0]);o=len(v)
        for r,w,z0,z1 in((5.6,2.6 if back else 1.3,face-3.2,face+.2),(rim-2,5.4 if back else 1.05,face-2.6,face-.2)): v+=[tuple(e*r+t*q+np.array([0,0,z])) for q,z in((-w,z0),(w,z0),(w*.8,z1),(-w*.8,z1))]
        f+=[(o+i,o+(i+1)%4,o+4+(i+1)%4,o+4+i) for i in range(4)]
    W['spokes']=dict(v=np.array(v),f=f,mat=RIM,smooth=20)
    for k,p in(('back',[(rim-1.8,-half+6),(0,-half+6)]),('back2',[(0,-half+6),(rim-1.8,-half+6)])): lathe(k,p,'Dark',12 if not hi else 32)
    return W
