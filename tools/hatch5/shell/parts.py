"""Everything on the car but its shell: rear wing, posts and wheels. Each part: corners, faces, material.
Millimetres, x forward, y left, z up from the ground."""
import numpy as np
from math import cos,sin,pi
OUT={}
def add(name,v,f,mat,smooth=35): OUT[name]=dict(v=np.asarray(v,float),f=[tuple(int(i) for i in q) for q in f],mat=mat,panel=None,smooth=smooth)
def solid(P0,P1):
    """a skin between two grids of points the same shape (top, bottom), closed round its edge"""
    n,m,_=P0.shape;V=np.concatenate([P0.reshape(-1,3),P1.reshape(-1,3)]);o=n*m;F=[];I=lambda i,j:i*m+j
    for i in range(n-1):
        for j in range(m-1): q=(I(i,j),I(i+1,j),I(i+1,j+1),I(i,j+1));F.append(q[::-1]);F.append(tuple(k+o for k in q))
    ring=[I(i,0) for i in range(n)]+[I(n-1,j) for j in range(1,m)]+[I(i,m-1) for i in range(n-2,-1,-1)]+[I(0,j) for j in range(m-2,0,-1)]
    for a,b in zip(ring,ring[1:]+ring[:1]): F.append((a,b,b+o,a+o))
    return V,F
def plate(pts,y0,y1):
    """a flat outline in x,z made thick from y0 to y1"""
    p=np.array(pts,float);a=sum(p[i-1][0]*p[i][1]-p[i][0]*p[i-1][1] for i in range(len(p)));p=p[::-1] if a>0 else p;n=len(p);lo,hi=min(y0,y1),max(y0,y1)
    V=[(x,hi,z) for x,z in p]+[(x,lo,z) for x,z in p];F=[tuple(range(n)),tuple(range(2*n-1,n-1,-1))];F+=[(j,i,i+n,j+n) for i,j in((k,(k+1)%n) for k in range(n))];return V,F
def rnd(pts,r,n=4):
    out=[];P=[np.array(p,float) for p in pts]
    for i,p in enumerate(P):
        a,b=P[i-1],P[(i+1)%len(P)];u,v=a-p,b-p;k=min(r,np.linalg.norm(u)*.45,np.linalg.norm(v)*.45);q0=p+u/np.linalg.norm(u)*k;q1=p+v/np.linalg.norm(v)*k
        for t in np.linspace(0,1,n+1): out.append(tuple(q0*(1-t)**2+p*2*t*(1-t)+q1*t*t))
    return out
def make(hi):
    OUT.clear();W=136.
    # ------------------------------------------------ the wing: a curved plane level with the roof, held by a tall plate at each end
    n=17 if hi else 6;s=np.linspace(0,1,n);y=np.linspace(-W,W,17 if hi else 2);xs=-302-58*s;zs=283+1*s+11*s**2.2;t=np.interp(s,[0,.08,.3,.8,1],[1.4,4.6,5.6,3.,1.6])/2
    up=np.array([[(xs[i],yy,zs[i]+t[i]) for i in range(n)] for yy in y]);dn=np.array([[(xs[i],yy,zs[i]-t[i]) for i in range(n)] for yy in y]);v,f=solid(up,dn);add('wing',v,f,'Underside',50)
    ed=rnd([(-293,278),(-296,292),(-365,304),(-367,280),(-351,264),(-349,232),(-342,203),(-328,204),(-326,232),(-320,258)],5,4 if hi else 1)
    for sg in(1,-1): v,f=plate(ed,sg*W,sg*(W+2.4));add(f'end{sg}',v,f,'Underside')
    for sg in(1,-1):                                       # a foot from each plate in to the body's corner
        v,f=plate([(-342,204),(-330,206),(-330,220),(-345,218)],sg*(W-28),sg*W);add(f'foot{sg}',v,f,'Underside')
        if hi:
            for k,(x,z) in enumerate([(-311,287),(-345,293),(-336,213)]): v=[(x+2.8*cos(2*pi*i/10),sg*(W+e),z+2.8*sin(2*pi*i/10)) for e in(1,4) for i in range(10)];f=[(i,(i+1)%10,10+(i+1)%10,10+i)[::-sg] for i in range(10)]+[tuple(range(10,20))[::-sg]];add(f'wscr{sg}{k}',v,f,'Bolt')
    # ------------------------------------------------ the roof's thin seam along each drip rail is in the shell; the body's front posts
    def cyl(c,r,z0,z1,n): return [(c[0]+r*cos(2*pi*i/n),c[1]+r*sin(2*pi*i/n),z) for z in(z0,z1) for i in range(n)],[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)]+[tuple(range(n,2*n))]
    def pin(name,p,d,u):
        """an R clip: p where it goes through, d along it, u the way it opens"""
        p,d,u=(np.array(q,float) for q in(p,d,u));k=np.cross(d,u);L=[p-d*7,p+d*8,p+d*13+u*3,p+d*18+u*3.6,p+d*21,p+d*18-u*3.6,p+d*13-u*2.4,p+d*8-u*3.4,p+d*2-u*2,p-d*5-u*3.4];v,f=[],[]
        for i,q in enumerate(L):
            g=L[min(i+1,len(L)-1)]-L[max(i-1,0)];g/=np.linalg.norm(g);h=np.cross(k,g);v+=[tuple(q+.85*(h*cos(2*pi*j/6)+k*sin(2*pi*j/6))) for j in range(6)]
        for i in range(len(L)-1): f+=[(6*i+j,6*i+(j+1)%6,6*i+6+(j+1)%6,6*i+6+j) for j in range(6)]
        add(name,v,f,'Bolt',60)
    for sg in(1,-1):
        v,f=cyl((270,sg*42),3.3,120,199,8 if not hi else 18);add(f'post{sg}',v,f,'Clip')
        if hi: pin(f'pin{sg}',(270,sg*42,172),(.8,sg*.6,0),(-sg*.6,.8,0))
        for k,(x,yy) in enumerate([(128,175),(-128,176.4)]):  # and the pegs through each sill
            v=[(x+3.*cos(2*pi*i/10),sg*(yy+e),26+3.*sin(2*pi*i/10)) for e in(-6,9) for i in range(10)];f=[(i,(i+1)%10,10+(i+1)%10,10+i)[::-sg] for i in range(10)]+[tuple(range(10,20))[::-sg]];add(f'peg{sg}{k}',v,f,'Clip')
            if hi: pin(f'spin{sg}{k}',(x,sg*(yy+5),26),(1,0,0),(0,0,1))
        if hi:                                             # screws that hold the bumper, arches and sills on
            for k,(c,d) in enumerate([((371,133,95),(.72,.66,.2)),((331,188,90),(.35,.93,.1)),((62,174.8,24),(0,1,0)),((0,174.8,24),(0,1,0)),((-62,175.4,24),(0,1,0))]):
                c=np.array([c[0],sg*c[1],c[2]],float);d=np.array([d[0],sg*d[1],d[2]],float);d/=np.linalg.norm(d);u=np.cross(d,[0,0,1.]);u/=np.linalg.norm(u);w=np.cross(d,u)
                v=[tuple(c+d*e+3.*(u*cos(2*pi*i/10)+w*sin(2*pi*i/10))) for e in(-4,2.2) for i in range(10)];f=[(i,(i+1)%10,10+(i+1)%10,10+i) for i in range(10)]+[tuple(range(10,20))];add(f'scr{sg}{k}',v,f,'Bolt')
    return dict(OUT)
def wheel(R,half,rim,hi,rear):
    """a treaded rubber tyre on a white wheel with nine pairs of thin spokes; its outer face towards +z here, axle z, z = 0 half way across the tyre"""
    W={};n=26 if not hi else 90
    def lathe(nm,prof,mat,n=n,sm=45):
        v=[(r*cos(2*pi*i/n),r*sin(2*pi*i/n),z) for r,z in prof for i in range(n)];f=[(a*n+i,(a+1)*n+i,(a+1)*n+(i+1)%n,a*n+(i+1)%n) for a in range(len(prof)-1) for i in range(n)];W[nm]=dict(v=np.array(v),f=f,mat=mat,smooth=sm)
    k=5.5;c=[(rim,half-2),(rim+1.5,half-.4),(rim+5,half),(R-k,half-.8)]+[(R-k+k*sin(t),half-.8-k+k*cos(t)) for t in np.linspace(0,pi/2,3 if not hi else 8)[1:]]
    gr=[]
    if hi:                                                 # three grooves round the tread
        for g in(half*.45,0,-half*.45): gr+=[(R,g+1.6),(R-1.8,g+1.2),(R-1.8,g-1.2),(R,g-1.6)]
    lathe('tyre',c+gr+[(r,-z) for r,z in c[::-1]],'Rubber',sm=38);face=half-9.
    lathe('rim',[(rim,half-2.2),(rim-.6,half-1.2),(rim-3.2,half-1.4),(rim-4.2,half-4.5)][::-1],'Rim',sm=30);lathe('barrel',[(rim-4.2,half-4.5),(rim-5,face-3),(rim-5,-half+2),(rim,-half+2)][::-1],'Rim',sm=30)
    lathe('hub',[(0,face+1),(11,face+1),(14.5,face-1),(14.5,face-8)][:],'Rim',14 if not hi else 40,30)
    lathe('nut',[(0,face+9),(6,face+9),(8.6,face+8),(8.6,face+1)],'Nut',6,30);lathe('nut2',[(8.6,face+3),(11,face+3),(11,face+.9)],'Nut',14 if not hi else 40,30)
    if hi: lathe('stub',[(0,face+13),(3,face+13),(3,face+9)],'Bolt',16)
    v,f=[],[];N=9
    for q in range(2*N):                                    # in pairs, together at the hub and apart at the rim
        a=2*pi*(q//2)/N;sd=1 if q%2 else -1;o=len(v);st=(0,.35,.7,1) if hi else(0,1)
        for t in st:
            r=12.5+(rim-4-12.5)*t;w=1.7-.35*t;tw=sd*(.13+.055*t);e=np.array([cos(a+tw),sin(a+tw),0]);u=np.array([-e[1],e[0],0]);z1=face-.6+3.4*t*t;z0=z1-6-2*(1-t);v+=[tuple(e*r+u*g+np.array([0,0,z])) for g,z in((-w,z0),(w,z0),(w*.65,z1),(-w*.65,z1))]
        for m in range(len(st)-1): f+=[(o+4*m+i,o+4*m+(i+1)%4,o+4*m+4+(i+1)%4,o+4*m+4+i) for i in range(4)]
    W['spokes']=dict(v=np.array(v),f=f,mat='Rim',smooth=20)
    if not hi: lathe('back',[(rim-5,face-11),(0,face-11)],'Dark',14);lathe('back2',[(0,-half+6),(rim-5,-half+6)],'Dark',14)
    return W
