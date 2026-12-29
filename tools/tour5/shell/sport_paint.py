"""The Sports saloon's painted details and its liveries (used by paint.py). The flames' outlines (flames.json) were traced from the paint on Joe's own shell; no maker's names."""
import os,json,numpy as np,sport as R
from scipy.spatial import cKDTree
G={}
def designs(g):
    G.update(g);f=G;base,number,bonnet,below,bars,shards,lay=(f[k] for k in('base','number','bonnet','below','bars','shards','lay'))
    return {'wildfire':('Wildfire',wildfire),
     'glacier':('Glacier',lambda:number(bars(below(base('#eef4f8'),'#0e2c52',[(-480,70),(-200,70),(60,60),(480,56)],'#25b4e8',5.),['#25b4e8','#0e2c52','#25b4e8'],-60,22,-.55,5.,(f['ay']>158)*~f['WING']*1.),'12',plate=None,ink='#0e2c52',cx=70,cz=140,h=34)),
     'copper':('Copper',lambda:number(bonnet(below(base('#1b1d21'),'#c46a2b',[(-480,78),(-200,78),(60,70),(480,58)],'#f1e4d2',3.),['#c46a2b','#1b1d21','#c46a2b'],[26,5,4],0.),'48',plate='#f1e4d2',ink='#1b1d21',shape='disc',cx=60,cz=140,h=28)),
     'jade':('Jade',lambda:number(shards(base('#0c8a5c'),['#0c8a5c','#0a6e4a','#12a870','#085a3d','#1cc98a','#f2f5f0'],17),'31',plate='#f2f5f0',ink='#085a3d',cx=60,cz=140,h=28)),
     'crimson':('Crimson',lambda:number(bonnet(below(base('#c70f22'),'#f6f7f8',[(-480,96),(-200,84),(60,62),(480,52)],'#17181c',4.),['#c70f22','#f6f7f8','#c70f22','#f6f7f8'],[40,10,5,3],0.),'7',plate='#f6f7f8',shape='disc',cx=60,cz=142,h=28)),
     'solar':('Solar',lambda:number(f['bolt'](base('#ffd018'),'#17181c'),'40',plate='#ffffff',cx=60,cz=150,h=26))}
def ln(q,w=.45): return np.where(abs(q)<4,abs(q)-w,99.)
def trim(c):
    x,y,z,ay,aa,lay,SIDE,TOP,isp,K,mesh_,GLASS,WING,LP=(G[k] for k in('x','y','z','ay','aa','lay','SIDE','TOP','isp','K_','mesh_','GLASS','WING','inpoly'));car=~WING
    q=R.front(x,y,z);nw=lambda P:np.interp(x,*zip(*P))
    # panel lines
    sd=SIDE&(ay>120);L=[np.where(sd&(z<198)&(z>98),ln(x+58-.0*z),99.),np.where(sd&(z<200)&(z>112),ln(x+242-.32*(z-197)),99.),np.where(TOP&(z>160)&(ay<160)&(x>150),ln(x-np.interp(ay,[0,67,106,144,163],[227,226,210,200,172])),99.)]
    L+=[np.where(TOP&(z>250),ln(x-60+.0012*y*y),99.),np.where(TOP&(z>250),ln(x+247-.0016*y*y),99.),np.where(TOP&(x<-352)&(x>-446),ln(ay-124+.0*x),99.)]
    bk=isp('back')&(ay<150);L+=[np.where(bk,ln(z-146),99.),np.where(bk,ln(z-122-.0006*ay*ay),99.)]
    for l in L: c=lay(c,c*.42,car*aa(l,.5))
    # windows' frames, 
    c=lay(c,K,aa(np.minimum(GLASS,99)-3.6,.6));
    # grille, the mouth under it, the corner blocks
    for k,e in(('grille',.6),('band',.6),('cheek',.6)): c=lay(c,K,aa(q[k]-e,.5))
    ln_=(.33,.35,.36);c=mesh_(c,aa(q['mesh']+3,3.),y,z,6.2,.62,ln_);c=mesh_(c,aa(q['band']+4,3.),y,z,6.2,.62,ln_);c=mesh_(c,aa(q['cheek_in']+5,4.),np.sign(y)*ay,z,6.2,.62,ln_)
    # lamps: smoky, with two bright hooks, and a strip of lens showing below
    lens=R.at(x>335,ay,z,[(135,124),(135,120),(150,119.5),(163,122),(170,132),(164,126),(148,123.8)],1);c=lay(c,(.62,.66,.68),aa(lens-.3,.5));l=np.where((z>np.interp(ay,*zip(*R.BROW))-.6)|isp('top'),99.,q['lamp']);c=lay(c,K,aa(l-.5,.5));c=lay(c,(.20,.215,.21),aa(l+2.6,2.4)*.9)
    for H in R.HOOKS:
        d=np.full(len(x),99.)
        for a,b in zip(H,H[1:]): a,b=np.array(a),np.array(b);t=np.clip(((ay-a[0])*(b-a)[0]+(z-a[1])*(b-a)[1])/((b-a)**2).sum(),0,1);d=np.minimum(d,np.hypot(ay-a[0]-t*(b-a)[0],z-a[1]-t*(b-a)[1]))
        c=lay(c,(.93,1.,.72),(x>335)*aa(d-.95,.5))
    # tail lamps
    t=R.tails(x,ay,z);c=lay(c,K,aa(t-.6,.5))
    for k in(0,1,2): mid=np.interp(ay,[54,79,108,132,154],[172.5,172,172,175,178])-6+k*6;c=lay(c,(.55,.05,.07) if k!=1 else (.9,.12,.12),aa(np.maximum(t+2.2,abs(z-mid)-(.9 if k!=1 else 1.3)),.6))
    return c
def poly(P,u,v):
    """signed distance to a many-cornered outline"""
    from PIL import Image,ImageDraw
    P=np.asarray(P,float);k=4.;o=P.min(0)-30;w,h=((P.max(0)+30-o)*k).astype(int)+1;im=Image.new('L',(int(w),int(h)));ImageDraw.Draw(im).polygon([tuple((p-o)*k) for p in P],fill=1);I=np.asarray(im)
    D=[];
    for a,b in zip(P,np.roll(P,-1,0)): n=max(int(np.hypot(*(b-a))/.4),1);D.append(a+(b-a)*np.linspace(0,1,n,endpoint=False)[:,None])
    d,_=cKDTree(np.concatenate(D)).query(np.c_[u,v],workers=-1);i=((u-o[0])*k).astype(int);j=((v-o[1])*k).astype(int);ok=(i>=0)&(j>=0)&(i<w)&(j<h);ins=np.zeros(len(u),bool);ins[ok]=I[j[ok],i[ok]]>0;return np.where(ins,-d,d)
def wildfire():
    x,y,z,ay,aa,lay,C,SIDE,TOP,isp,noise,specks,WING,XYZ,mesh_=(G[k] for k in('x','y','z','ay','aa','lay','C','SIDE','TOP','isp','noise','specks','WING','XYZ','mesh_'));F=json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'flames.json')))
    c=np.repeat(C('#121317')[None],len(x),0);white=C('#e3e9f0');wob=noise(XYZ,26.,3,2);streak=noise((x*.35,y,z),13.,9,2)
    for seed,col in((3,'#3fd04a'),(8,'#e8542a')): c=lay(c,C(col),specks(420,seed,.35,2.3)*.9)
    def fire(c,d,kind,edge,on):
        """white round the outside, then the colours"""
        e=-d;c=lay(c,white,on*aa(d,.5));m=on*aa(d+edge,.8);t=np.clip((e-edge)/(15 if kind=='y' else 13)+(streak-.5)*1.1,0,1)
        if kind=='y': k=C('#ff9a00')+(C('#e2ff00')-C('#ff9a00'))*(t*t*(3-2*t))[:,None]
        else: k=C('#ff2b33')+(C('#ff6a00')-C('#ff2b33'))*(t*t*(3-2*t))[:,None]
        return lay(c,k,m)
    # the nose, bonnet and front wings
    P=[tuple(p[:2]) for p in F['bonnet']];n=[(-abs(0),0)]
    P=[(210,214),(215,207)]+P+[(231,-168),(240,-168),(200,-175),(187,-178),(215,-207),(210,-214)]+[(300,-240),(520,-240),(520,240),(300,240)]
    v=np.where(ay>200,np.sign(y)*200.,y);front=(x>170)&~WING;c=fire(c,poly(P,x,v)+0,'y',np.interp(ay,[0,60,140,200],[3.4,3.4,3.2,3.6]),front*1.)
    # the bands behind the front wheel, along the doors and the sill
    s=[(p[0],p[2]) for p in F['side']];i=int(np.argmax([p[0] for p in s]));S=[(180,96)]+s+[(-73,-30),(230,-30),(230,58),(196,70)];sd=((ay>158)&(x<196)&(x>-260)&~WING&~isp('front','back'))*1.;c=fire(c,poly(S,x,z),'y',2.3,sd)
    # the roof, down to the back window
    c=fire(c,poly([p[:2] for p in F['roof']],x,y),'r',3.4,(z>225)*(x<80)*1.);h=mesh_(np.repeat(C('#ff2b33')[None]*0,len(x),0),np.ones(len(x)),x,y,5.,.55,(1,1,1))[:,0]
    c=lay(c,C('#ff7a3a'),(poly([p[:2] for p in F['roof']],x,y)<-5)*(x<-85)*(x>-240)*(z>225)*h*.55)
    # the boot and the tail
    B=[p[:2] for p in F['boot']];B=B+[(-420,-230),(-520,-230),(-520,230),(-420,230)];b=(x<-320)&(z<222)&~WING;d=poly(B,x,y);low=np.where(ay>165,np.maximum(d,z-(70+4*np.sin(x/5.))),d);c=fire(c,np.where((ay>158)&(x<-300)&(z<150),z-(72+5*abs(((x+ay)/14)%2-1)),low),'r',3.4,b*1.)
    # the bands over the two screens
    for (x0,x1),A,Bc in(((90,130),'#e2ff00','#ff5a00'),((-300,-262),'#ff6a00','#ff2b33')):
        g=R.windows(x,ay,np.full(len(x),230.))[0 if x0>0 else 1];t=np.clip(ay/95,0,1)**2;k=C(Bc)+(C(A)-C(Bc))*t[:,None];edge=(x<np.interp(ay,[0,41,96,124],[108,108.5,106.5,99])) if x0>0 else (x>np.interp(ay,[0,58,106],[-284.5,-283.5,-282.5]));c=lay(c,k,(z>215)*(ay<np.interp(x,[-300,-262,90,130],[106,108,127,130]))*edge*aa(g-7.5,.6)*(g>3.2))
    return c
