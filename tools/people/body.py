from forge import *
import pickle
src={'top':join([2,1]),'jeans':join([3]),'shoes':join([0])}
src['top']=outer(*src['top']); src['jeans']=outer(*src['jeans'],rays=60); print({k:len(v[1]) for k,v in src.items()})
WANT=dict(top=4200,jeans=2200,shoes=700)
LOW={k:low(*src[k],WANT[k]) for k in src}
# the hands and the transmitter: the game's own (tools/make_people.py)
parts,_,_=mp.person(pose='drive',sleeves='long')
tx=V(.315,1.135,0.); tx=V(.315*np.cos(.031)+.205*np.sin(.031),.93-.315*np.sin(.031)+.205*np.cos(.031),0)
W={-1:(tx+V(-.062,-.028,-.036),V(.55,.28,.62),V(.5,-.45,.75),.80,V(-.35,-.75,-.55)),1:(tx+V(-.075,.025,.118),V(.85,.12,-.42),V(-.05,-.15,-1),.45,V(-.35,-.75,.6))}
def sdf(f,lo_,hi_,step,n):
    v,t=mp.solid(f,lo_,hi_,step); v,t=fs.simplify(v.astype(np.float32),t.astype(np.int32),target_count=n,agg=3); v=v.astype(float)
    for _ in range(2): v=v-mp.slope(f,v)*np.clip(f(v),-.004,.004)[:,None]
    N=mp.slope(f,v); w=(np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]])*N[t].mean(1)).sum(1)<0; t=t.copy(); t[w]=t[w][:,::-1]; return v,t.astype(int)
def arm_stub(s):
    w,way,palm,curl,out=W[s]; h=mp.hand(w,way,palm,curl,1.0); el=mp.elbow(V(-.02,1.43,s*.185),w,.285,.262,out); return mp.melt(.02,h,mp.limb(w+(el-w)*.10,w,.024,.0255))
hl,hr=arm_stub(-1),arm_stub(1)
LOW['hands']=sdf(lambda p:np.minimum(hl(p),hr(p)),(0,.9,-.3),(.5,1.35,.3),.0026,2400)
LOW['kit']=sdf(parts['kit'],(.1,.9,-.2),(.5,1.4,.2),.0026,450); LOW['wheel']=sdf(parts['wheel'],(.1,.9,-.2),(.5,1.4,.2),.0022,180)
RED=np.array([.70,.075,.095]); 
_t=src['top'][0]; _t=_t[(np.hypot(_t[:,0]+.05,_t[:,2])<.12)&(_t[:,1]>1.46)]; _a=np.arctan2(_t[:,2],_t[:,0]+.05); _k=((_a+np.pi)/(2*np.pi)*60).astype(int)%60
NECKLINE=cKDTree(np.array([_t[_k==i][np.argmax(_t[_k==i][:,1]-1.2*np.hypot(_t[_k==i][:,0]+.05,_t[_k==i][:,2]))] for i in range(60) if (_k==i).any()]).repeat(1,0)); print('neckline',NECKLINE.data.min(0).round(3),NECKLINE.data.max(0).round(3))

# ---- the Christmas jumper, laid out flat from its picture (distances in the picture's pixels)
pic=cv2.cvtColor(cv2.imread('/tmp/ch/jumper.png'),4).astype(np.float32)/255
GREY,WHITE,REDC,GREEN=[np.array(c)/255. for c in ((160,163,168),(236,232,226),(190,10,22),(14,104,62))]
def motif(x0,x1,y0,y1,base,turn=0):
    c=cv2.resize(pic[y0:y1,x0:x1],None,fx=4,fy=4,interpolation=cv2.INTER_CUBIC); e=np.concatenate([c[:5].reshape(-1,3),c[-5:].reshape(-1,3),c[:,:5].reshape(-1,3),c[:,-5:].reshape(-1,3)]); b=np.median(e,0); d=np.linalg.norm((c-b)*(1.2,1,1),axis=2); a=sm(.13,.30,d); a=cv2.GaussianBlur(a.astype(np.float32),(0,0),1.2)
    w=np.minimum.outer(np.minimum(np.arange(a.shape[0]),np.arange(a.shape[0])[::-1])/8.,np.ones(a.shape[1]))*np.minimum(1,np.minimum(np.arange(a.shape[1]),np.arange(a.shape[1])[::-1])/8.); return c*(1-0)+(0),a*np.clip(w,0,1),(x1-x0,y1-y0)
# period, then each motif and where its middle is: (across, down)
BANDS=[(138,[(motif(283,344,163,228,GREY),0,195),(motif(214,277,150,229,GREY),69,190)]),
 (120,[(motif(257,306,274,333,WHITE),0,304),(motif(320,364,276,336,WHITE),61,306)]),
 (78,[(motif(270,337,361,428,REDC),0,394),(motif(332,352,385,406,REDC),39,395)]),
 (84,[(motif(282,322,484,523,WHITE),0,503),(motif(323,374,473,528,WHITE),42,501)]),
 (102,[(motif(263,316,531,586,WHITE),0,559),(motif(330,351,550,571,WHITE),51,560)])]
def zig(s,L,per,amp): n=max(1,round(L/per)); t=(s/L*n)%1; return amp*(np.abs(t*2-1)*2-1)
def pattern(s,y,L):
    """The colour s along and y down, on a tube L round."""
    z1=251+zig(s,L,46,8); z2=349+zig(s,L,42,7); z3=440+zig(s,L,42,8); z4=612+zig(s,L,45,8)
    c=np.tile(GREY,(len(s),1)); 
    def put(m,col): m=np.clip(m,0,1)[:,None]; c[:]=c*(1-m)+col*m
    step=lambda d: d/1.2+.5
    put(step(y-(z1-9)),REDC); put(step(y-(z1+8)),WHITE); put(step(y-(z2-6)),GREEN); put(step(y-(z2+5)),REDC); put(step(y-z3),WHITE); put(step(y-(z3+13)),GREEN); put(step(y-(z3+22)),WHITE); put(step(y-(z4-8)),REDC); put(step(y-(z4+5)),GREEN); put(step(y-(z4+10)),GREY)
    for per,ms in BANDS:
        n=max(1,round(L/per)); p=L/n; k=per/p
        for (im,al,(w,h)),cx,cy in ms:
            dx=((s-cx/k+p/2)%p-p/2)*k; dy=y-cy; m=(np.abs(dx)<w/2)&(np.abs(dy)<h/2)
            if not m.any(): continue
            U=((dx[m]+w/2)*4-.5).astype(np.float32); Vv=((dy[m]+h/2)*4-.5).astype(np.float32); g=lambda t:np.concatenate([cv2.remap(t.astype(np.float32),U[i:i+30000,None],Vv[i:i+30000,None],1,borderMode=cv2.BORDER_REPLICATE).reshape(len(U[i:i+30000]),-1) for i in range(0,len(U),30000)]); a=g(al); c[m]=c[m]*(1-a)+g(im)*a
    return c
K=.00102; SLEEVE=np.array([(115,115),(150,150),(195,192),(243,251),(285,305),(328,349),(366,394),(404,442),(440,501),(464,531),(465,594),(483,612),(500,632),(999,640)],float)
def dress(P):
    arm=is_arm(P); y=115+(1.497-P[:,1])/K; sd=np.sign(P[:,2])
    L=np.where(arm,430.,1120.); cx=-.066+(1.43-P[:,1])/.505*.010; cz=.186+(1.43-P[:,1])/.505*.090
    tA=np.arctan2(P[:,0]-cx,np.abs(P[:,2])-cz); tT=np.arctan2(P[:,2]/.17,(P[:,0]-MID)/.135); th=np.where(arm,tA,tT); s=th/(2*np.pi)*L
    col=np.zeros((len(P),3))
    if arm.any(): col[arm]=pattern(s[arm]%430,np.interp(y[arm],*SLEEVE.T),430.)
    if (~arm).any(): col[~arm]=pattern(s[~arm]%1120,y[~arm],1120.)
    knit=.95+.05*np.sin(P[:,1]*2*np.pi/.0042)*np.sin(s*K*2*np.pi/.0042); nl=NECKLINE.query(P)[0]
    rib=(arm&(P[:,1]<.975))|(~arm&(P[:,1]<.957)); neck=(nl<.030)&~arm; r=.88+.12*np.sin(s*K*2*np.pi/.0062); r=np.where(neck,.92+.08*np.sin(np.arctan2(P[:,2],P[:,0]+.05)*95),r); band=rib|neck
    plain=np.where(band,.74*r,.92*knit)
    # a marshal's hi-vis vest over a dark jumper
    v=np.array([.20,.22,.27])*np.where(band,.8*r,knit)[:,None]; z=np.abs(P[:,2]); hl_=hole_line(P[:,1])-z; fr=P[:,0]>MID; vee=np.where(fr,.062+np.clip((P[:,1]-1.30)/.20,0,1)*0,0)
    open_=fr&(z<np.clip((P[:,1]-1.27)/.24,0,1)*.088); d=np.minimum(hl_-np.interp(P[:,1],[1.0,1.15,1.3,1.5],[-.2,.008,.022,.030]),np.where(nl<.06,nl-.034,1.)); vest=(~arm|(P[:,1]<1.15))&~arm&(d>0)&~open_
    wv=.96+.04*np.sin(P[:,1]*2*np.pi/.0025)*np.sin(s*K*2*np.pi/.0025); yel=np.array([.80,.95,.10])*wv[:,None]; tape=(np.abs(P[:,1]-1.015)<.023)|(np.abs(P[:,1]-1.125)<.023)|((np.abs(z-.105)<.022)&(P[:,1]>1.125)); edge=(d<.007)|(fr&(np.abs(z-np.clip((P[:,1]-1.27)/.24,0,1)*.088)<.0045)&(P[:,1]>1.27))|(fr&(z<.0035))
    yel=np.where(tape[:,None],np.array([.80,.82,.83])*(.97+.03*np.sin((P[:,1]+s*K)*2*np.pi/.006))[:,None],yel); yel=np.where(edge[:,None],np.array([.34,.37,.12]),yel); v=np.where(vest[:,None],yel,v)
    x=np.where(band[:,None],np.array([.72,.04,.085])*r[:,None],col*(knit[:,None]+.04)); return plain,x,v
TX=dict(hands=1.5,top=1.45,kit=.9,wheel=.8,shoes=1,jeans=.95); jeans=Src(raw[3][0],raw[3][1],raw[3][2],tex[1]); ns={k:Src(*src[k]) for k in src}
sp=src['shoes'][0]; ZC=np.array([(x_,np.abs(sp[np.abs(sp[:,0]-x_)<.012][:,2]).mean()) for x_ in np.linspace(-.15,.16,16)]).T
def paint(k,p,n):
    # orm: how much the jumper's (1) or trousers' (.5) colour counts, how rough, how much the skin's does
    g=lambda v: np.tile(v,(len(p),1)).astype(float); orm=g((0,.85,0)); alb=g((.075,.078,.085))
    if k=='top': v,x,h=dress(p); orm[:,0]=1; return dict(albedo=np.repeat(v[:,None],3,1),xmas=x,vest=h,orm=orm)
    if k=='jeans': alb=jeans.colour(p); orm[:,0]=.5
    elif k=='hands': alb=g((1,1,1))*(.95+.05*np.sin(p[:,[0]]*90)*np.sin(p[:,[1]]*110)*np.sin(p[:,[2]]*70)); orm[:]=(0,.6,1)
    elif k=='shoes':
        alb=g((.17,.18,.20)); off=np.abs(np.abs(p[:,2])-np.interp(p[:,0],*ZC)); tongue=(n[:,1]>.35)&(p[:,1]>.05)&(p[:,0]<.105)&(off<.026); alb[tongue]=(.11,.115,.13); alb[tongue&(off<.019)&(np.sin(p[:,0]*2*np.pi/.017)>.45)]=.82; alb[p[:,1]<.024]=.86; alb[(p[:,1]>=.024)&(p[:,1]<.0265)]=.35; orm[:,1]=.7
    else: orm[:,1]=.5
    return dict(albedo=alb,xmas=alb,vest=alb,orm=orm)
OUT,M=bake(LOW,TX,2048,paint,lambda k,p: ns[k].normal(p) if k in ns else None,('albedo','xmas','vest','orm'),soft=('top',),flat=lambda k,p: (1-sm(.05,.10,np.abs(np.abs(p[:,2])-hole_line(p[:,1]))))*sm(1.00,1.12,p[:,1]) if k=='top' else np.zeros(len(p)))
for l in M: save(f'out/body_{l}.jpg',M[l],94)
pickle.dump((OUT,W,NECKLINE.data),open('out/body.pkl','wb'))
t=np.linspace(0,1120,2240,endpoint=False); yy=np.arange(115,660,.5); g=np.stack([pattern(t,np.full(len(t),v),1120.) for v in yy]); save('/tmp/s/flat.jpg',g)
