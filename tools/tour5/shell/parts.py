"""Everything on the car but its shell: wings, splitter, mirrors, posts and wheels. Each part: corners, faces, material.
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
    from regions import D,KEY,CAB,pchip
    OUT.clear();SG=(1,-1)
    def cyl(p,q,r,n):
        p,q=np.array(p,float),np.array(q,float);d=(q-p)/np.linalg.norm(q-p);u=np.cross(d,[0,0,1.] if abs(d[2])<.9 else [1.,0,0]);u/=np.linalg.norm(u);w=np.cross(d,u)
        return [tuple(e+r*(u*cos(2*pi*i/n)+w*sin(2*pi*i/n))) for e in(p,q) for i in range(n)],[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)]+[tuple(range(n))[::-1],tuple(range(n,2*n))]
    def slab(pts,z0,z1):
        n=len(pts);A=sum(pts[i-1][0]*pts[i][1]-pts[i][0]*pts[i-1][1] for i in range(n));pts=pts if A>0 else pts[::-1]
        return [(x,y,z1) for x,y in pts]+[(x,y,z0) for x,y in pts],[tuple(range(n)),tuple(range(2*n-1,n-1,-1))]+[(i,i+n,(i+1)%n+n,(i+1)%n) for i in range(n)]
    def nose(y): a=np.array(D['nose'],float);return float(pchip(a[:,0],a[:,1],abs(y)))
    def tail(y): a=np.array(D['tail'],float);return -float(pchip(a[:,0],a[:,1],abs(y)))
    def plane(name,W,x0,ch,z0,rise,th,mat='Underside',panel=None,sweep=0.):
        """a curved wing plane from x0 back"""
        n=15 if hi else 6;s=np.linspace(0,1,n);ys=np.linspace(-W,W,15 if hi else 3);t=np.interp(s,[0,.08,.3,.8,1],[.3,.85,1,.55,.3])*th/2;zs=z0+rise*s**2
        up=np.array([[(x0-ch*s[i]-sweep*abs(yy/W)**2,yy,zs[i]+t[i]) for i in range(n)] for yy in ys]);dn=up.copy();dn[...,2]-=2*t[None];v,f=solid(up,dn);add(name,v,f,mat,50)
        if panel: OUT[name]['panel']=panel
    k=D['wing'];zt=CAB['zr']
    if k in('high','low','swan','swan2'):
        W={'gt':158.,'saloon':176.,'sport':176.}.get(KEY,182.);x0=-404.;z={'gt':262.,'coupe':246.,'saloon':248.,'fastback':258.,'sport':262.}[KEY];plane('wing',W,x0,46,z,9,6)
        if k in('low','swan2'): plane('wing2',W,x0-30,24,z-24,8,4)
        SP={'saloon':84,'gt':50,'sport':75}.get(KEY,62)
        for sg in SG:
            v,f=plate(rnd([(x0+4,z-22),(x0+4,z+8),(x0-50,z+15),(x0-52,z-24)],5,4 if hi else 1),sg*W,sg*(W+2.6));add(f'end{sg}',v,f,'Underside')
            if k[:4]=='swan': pts=[(x0+22,184),(x0+4,184),(x0+16,z+10),(x0-4,z+17),(x0-30,z+15),(x0-30,z+4),(x0-8,z+6),(x0+2,z-2)];pts=[(x0+30,183),(x0+26,z),(x0+12,z+16),(x0-14,z+19),(x0-30,z+14),(x0-30,z+4),(x0-10,z+8),(x0+4,z+4),(x0+12,z-8),(x0+8,183)]
            else: g=208. if KEY=='sport' else 182.;pts=[(x0+4,g),(x0-6,z-6),(x0-12,z+1),(x0-34,z+3),(x0-34,z-8),(x0-30,z-24),(x0-30,g)]
            v,f=plate(rnd(pts,5,3 if hi else 1),sg*SP-1.8,sg*SP+1.8);add(f'stand{sg}',v,f,'Underside')
    elif k=='plates':                                      # a broad curved plane between two tall end plates that stand on the boot
        plane('wing',127.,-347.,58,226,19,6)
        for sg in SG:
            v,f=plate(rnd([(-341,194),(-341,232),(-346,252),(-360,258),(-393,258),(-410,250),(-407,234),(-383,212),(-376,194)],6,4 if hi else 1),sg*127,sg*130);add(f'end{sg}',v,f,'Underside')
            v,f=slab([(-341,sg*130),(-341,sg*110),(-376,sg*110),(-376,sg*130)],191.,194.4);add(f'foot{sg}',v,f,'Underside')
            if hi:
                for i,x in enumerate((-349,-367)): v,f=cyl((x,sg*118,194),(x,sg*118,196.8),3.6,10);add(f'fb{sg}{i}',v,f,'Bolt')
                for i,(x,z) in enumerate(((-356,233),(-388,240))): v,f=cyl((x,sg*129.8,z),(x,sg*132,z),3.2,10);add(f'pb{sg}{i}',v,f,'Bolt')
    elif k=='box':                                         # a plane on two uprights and a middle one, painted with the car
        plane('wing',150.,-404,58,232,9,9,'Paint','wing',-10.)
        for sg in SG:
            v,f=plate(rnd([(-412,198),(-404,234),(-410,239),(-462,246),(-464,236),(-458,198)],4,3 if hi else 1),sg*140,sg*152);add(f'end{sg}',v,f,'Paint',50);OUT[f'end{sg}']['panel']='left' if sg>0 else 'right'
        v,f=plate([(-420,200),(-414,234),(-452,240),(-450,200)],-3,3);add('stand',v,f,'Paint');OUT['stand']['panel']='left'
    if hi:                                                 # the screws that hold the bumper on
        for i,(x,y,z,dx,dy) in enumerate(D.get('screws',())):
            for sg in SG: v,f=cyl((x-3*dx,sg*(y-3*dy),z),(x+1.4*dx,sg*(y+1.4*dy),z),3.4,12);add(f'scr{sg}{i}',v,f,'Bolt',30)
    # ------------------------------------------------ the splitter follows the nose; a diffuser under the tail; blades along the sills
    q=D['split'];ys=np.linspace(-1,1,25 if hi else 11)
    def lip(y): return nose(y)-2+q*(1-.35*(abs(y)/196)**3)
    YS=[196*t for t in ys];pts=[(max(lip(y),338.) if abs(y)<190 else 340.,y) for y in YS]
    if not D.get('plainnose'): v,f=slab(pts,6,10.5);add('splitter',v,f,'Underside',30)
    if q>8:
        for sg in SG: v,f=slab([(188,sg*176),(188,sg*202),(-188,sg*203),(-188,sg*176)],6,10);add(f'sill{sg}',v,f,'Underside')
        W=150;v,f=slab([(-380,-W),(-380,W)]+[(tail(y)-3,y) for y in np.linspace(W,-W,9)],30,34);add('diff',v,f,'Underside')
        for i,y in enumerate((-120,-72,-24,24,72,120)): v,f=plate([(-384,32),(tail(y)-4,34),(tail(y)-4,54),(-400,50)],y-1.2,y+1.2);add(f'fin{i}',v,f,'Underside')
    for sg in SG:                                          # little wings on the corners of the bumpers
        for i in range(D['flick']):
            big_=KEY=='fastback' and i==0
            z=48+i*19;a,b=172.-i*3,196.;x=nose(172)-6-i*9;P=np.array([[(x+t*0+4,a+(b-a)*t,z+5*t) for t in(0,1)],[(x-34,a+(b-a)*t,z+7+13*t) for t in(0,1)]])
            P[1,:,2]+=22*big_;P[...,1]*=sg;Q=P.copy();Q[...,2]-=2;v,f=solid(P,Q) if sg>0 else solid(P[:,::-1],Q[:,::-1]);add(f'flick{sg}{i}',v,f,'Underside')
            if i==0: v,f=plate([(x+5,44),(x+3,62),(x-33,72),(x-33,46)],sg*b,sg*(b+2));add(f'fend{sg}',v,f,'Underside')
        if D['rfin']:
            for i in range(D['rfin']):
                z=60+i*24;x=-372.;P=np.array([[(x,186+18*t,z+3*t) for t in(0,1)],[(x-46,166+40*t,z+15+8*t) for t in(0,1)]]);P[...,1]*=sg;Q=P.copy();Q[...,2]-=2;v,f=solid(P,Q) if sg>0 else solid(P[:,::-1],Q[:,::-1]);add(f'rflick{sg}{i}',v,f,'Underside')
        # ------------------------------------------------ mirrors
        if D.get('mirrors',True):
         m=np.array([CAB['xc']-84,sg*(CAB['yw']+25),CAB['zc']+24.]);n,o=(12,8) if hi else (7,4);v=[];sq=KEY=='eighties'
         for i in range(o+1):
             a=pi*i/o
             for j in range(n): b=2*pi*j/n;e=np.array([cos(a),sin(a)*cos(b),sin(a)*sin(b)]);e=np.sign(e)*abs(e)**(.55 if sq else .8);v.append(tuple(m+e*[9,15,9]))
         f=[(i*n+j,(i+1)*n+j,(i+1)*n+(j+1)%n,i*n+(j+1)%n) for i in range(o) for j in range(n)];add(f'mirror{sg}',v,f,'Underside',60)
         v,f=cyl(m+[2,-sg*8,-4],(m[0]+2,sg*(CAB['yw']-8),CAB['zc']+12),2.6,8 if hi else 5);add(f'stalk{sg}',v,f,'Underside')
        # ------------------------------------------------ posts, clips and screws
        for i,(x,zz) in enumerate([(q_,float(pchip(*np.array(D['C']).T,q_))) for q_ in D.get('posts',(338,-378))]):
            py=D.get('posty',(60,60))[i];v,f=cyl((x,sg*py,zz-34),(x,sg*py,zz+13),3.3,18 if hi else 7);add(f'post{sg}{i}',v,f,'Clip')
            if hi:
                c=np.array([x,sg*py,zz+7.]);u=np.array([.8,sg*.6,0]);w=np.array([-sg*.6,.8,0]);L=[c-u*7,c+u*8,c+u*13+w*3,c+u*18+w*3.6,c+u*21,c+u*18-w*3.6,c+u*13-w*2.4,c+u*8-w*3.4,c+u*2-w*2,c-u*5-w*3.4];v,f=[],[]
                for r,q_ in enumerate(L):
                    g=L[min(r+1,9)]-L[max(r-1,0)];g/=np.linalg.norm(g);h=np.cross([0,0,1.],g);v+=[tuple(q_+.85*(h*cos(2*pi*j/6)+np.array([0,0,1.])*sin(2*pi*j/6))) for j in range(6)]
                for r in range(9): f+=[(6*r+j,6*r+(j+1)%6,6*r+6+(j+1)%6,6*r+6+j) for j in range(6)]
                add(f'pin{sg}{i}',v,f,'Bolt',60)
    return dict(OUT)
def wheel(R,half,rim,hi,rear):
    """a treaded rubber tyre on a white wheel with seven pairs of spokes; its outer face towards +z here, axle z, z = 0 half way across the tyre"""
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
    v,f=[],[];N=7
    for q in range(2*N):                                    # in pairs, together at the hub and apart at the rim
        a=2*pi*(q//2)/N;sd=1 if q%2 else -1;o=len(v);st=(0,.35,.7,1) if hi else(0,1)
        for t in st:
            r=12.5+(rim-4-12.5)*t;w=2.7-.5*t;tw=sd*(.17+.03*t);e=np.array([cos(a+tw),sin(a+tw),0]);u=np.array([-e[1],e[0],0]);z1=face-.6+3.4*t*t;z0=z1-6-2*(1-t);v+=[tuple(e*r+u*g+np.array([0,0,z])) for g,z in((-w,z0),(w,z0),(w*.65,z1),(-w*.65,z1))]
        for m in range(len(st)-1): f+=[(o+4*m+i,o+4*m+(i+1)%4,o+4*m+4+(i+1)%4,o+4*m+4+i) for i in range(4)]
    W['spokes']=dict(v=np.array(v),f=f,mat='Rim',smooth=20)
    if not hi: lathe('back',[(rim-5,face-11),(0,face-11)],'Dark',14);lathe('back2',[(0,-half+6),(rim-5,-half+6)],'Dark',14)
    return W
