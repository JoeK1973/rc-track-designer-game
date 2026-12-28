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
    OUT.clear();W=158.
    # ------------------------------------------------ the wing: one curved plane, ribs across it, plates at its ends, two stands
    s=np.linspace(0,1,17 if hi else 6);y=np.linspace(-W,W,25 if hi else 2);xs=-394-81*s;zs=212+2*s+22*s**2.4;c=np.stack([xs,zs],-1);t=np.interp(s,[0,.08,.3,.8,1],[1.2,3.4,4.2,2.4,1.4])/2
    up=np.array([[(xs[i],yy,zs[i]+t[i]) for i in range(len(s))] for yy in y]);dn=np.array([[(xs[i],yy,zs[i]-t[i]) for i in range(len(s))] for yy in y]);v,f=solid(up,dn);add('wing',v,f,'Underside',50)
    for k in range(1,6):                                   # ribs on top
        yy=-W+2*W*k/6;q=[(xs[i],zs[i]+.5) for i in range(len(s))]+[(xs[i],zs[i]+.8+7.5*np.sin(np.pi*min(1,s[i]*1.04))**.8) for i in range(len(s)-1,-1,-1)];v,f=plate(q,yy-.8,yy+.8);add(f'rib{k}',v,f,'Underside')
    ed=[(-390,221),(-398,190),(-458,206),(-480,238),(-478,243)];ed=rnd(ed,4,4 if hi else 1)
    for sg in(1,-1): v,f=plate(ed,sg*W,sg*(W+2));add(f'end{sg}',v,f,'Underside')
    for sg in(1,-1):
        q=[(-392,176),(-418,169),(-446,214),(-436,221),(-420,214)];v,f=plate(rnd(q,3,3 if hi else 1),sg*55-1.5,sg*55+1.5);add(f'stand{sg}',v,f,'Underside');v,f=plate([(-388,180),(-424,170),(-424,167),(-388,177)],sg*55-6,sg*55+6);add(f'foot{sg}',v,f,'Underside')
    # ------------------------------------------------ body posts
    def cyl(c,r,z0,z1,n): return [(c[0]+r*cos(2*pi*i/n),c[1]+r*sin(2*pi*i/n),z) for z in(z0,z1) for i in range(n)],[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)]+[tuple(range(n,2*n))]
    for k,(x,y,z0,z1) in enumerate([(333,66,120,157),(333,-66,120,157),(-372,66,160,197),(-372,-66,160,197)]):
        v,f=cyl((x,y),3.2,z0,z1,7 if not hi else 18);add(f'post{k}',v,f,'Clip')
        if hi:
            v,f=[],[];z=z1-7
            for a,b in(((-14,-4.2),(6,-4.2)),((-14,4.2),(6,4.2)),((6,-4.2),(10,0)),((6,4.2),(10,0))):
                p=np.array([x+a[0],y+a[1],z]);q=np.array([x+b[0],y+b[1],z]);d=(q-p)/np.linalg.norm(q-p);u=np.cross(d,[0,0,1]);o=len(v)
                for e in(p,q): v+=[tuple(e+.8*(u*cos(2*pi*i/6)+np.array([0,0,1])*sin(2*pi*i/6))) for i in range(6)]
                f+=[(o+i,o+(i+1)%6,o+6+(i+1)%6,o+6+i) for i in range(6)]
            add(f'pin{k}',v,f,'Bolt')
    if hi:                                                 # screws along the skirts
        for sg in(1,-1):
            for k,x in enumerate((152,126,46,-25,-63)):
                yy=np.interp(x,[-63,0,46,126,152],[178.6,178.2,178.6,182.5,185]);v=[(x+2.6*cos(2*pi*i/10),sg*(yy+e),30+2.6*sin(2*pi*i/10)) for e in(-2,1.2) for i in range(10)];f=[(i,(i+1)%10,10+(i+1)%10,10+i)[::-sg] for i in range(10)]+[tuple(range(10,20))[::-sg]];add(f'scr{sg}{k}',v,f,'Clip')
    return dict(OUT)
def wheel(R,half,rim,hi,rear):
    """a treaded rubber tyre on a white wheel with fifteen thin spokes; its outer face towards +z here, axle z, z = 0 half way across the tyre"""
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
    v,f=[],[];N=15
    for q in range(N):
        a=2*pi*q/N;o=len(v);st=(0,.5,1) if hi else(0,1)
        for t in st:
            r=12.5+(rim-4-12.5)*t;w=1.5+.5*(1-t)+.5*t*t;tw=.16*sin(pi*t*.5);e=np.array([cos(a+tw),sin(a+tw),0]);u=np.array([-e[1],e[0],0]);z1=face-.6+2.2*t;z0=z1-6-2*(1-t);v+=[tuple(e*r+u*g+np.array([0,0,z])) for g,z in((-w,z0),(w,z0),(w*.7,z1),(-w*.7,z1))]
        for m in range(len(st)-1): f+=[(o+4*m+i,o+4*m+(i+1)%4,o+4*m+4+(i+1)%4,o+4*m+4+i) for i in range(4)]
    W['spokes']=dict(v=np.array(v),f=f,mat='Rim',smooth=20)
    if not hi: lathe('back',[(rim-5,face-11),(0,face-11)],'Dark',14);lathe('back2',[(0,-half+6),(rim-5,-half+6)],'Dark',14)
    return W
