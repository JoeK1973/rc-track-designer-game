"""The Sports coupe's painted details and its liveries (used by paint.py). The daggers follow the paint on Joe's own shell, measured from his photos; no maker's names."""
import numpy as np,vee as R
from sport_paint import poly,ln
G={}
def designs(g):
    G.update(g);f=G;base,number,bonnet,below,bars,shards=(f[k] for k in('base','number','bonnet','below','bars','shards'))
    return {'venom':('Venom',lambda:daggers('#f1f3f4','#d9f205','#0aa53c','#0c0d0f')),
     'riptide':('Riptide',lambda:daggers('#f1f3f4','#19c3f0','#12308f','#0c0d0f')),
     'magma':('Magma',lambda:daggers('#24262b','#ff8a12','#c4121f','#f4f1ea')),
     'orchid':('Orchid',lambda:daggers('#f1f3f4','#ff4fa3','#5a1e9c','#0c0d0f')),
     'gunmetal':('Gunmetal',lambda:number(bonnet(below(base('#3c434b'),'#f0b21a',[(-480,92),(-200,84),(60,62),(480,52)],'#15171b',4.),['#f0b21a','#15171b','#f0b21a'],[22,5,4],0.),'64',plate='#f4f1ea',ink='#15171b',shape='disc',cx=60,cz=126,h=26)),
     'racer':('Racer',lambda:number(bonnet(base('#0b4a2e'),['#f2efe2','#0b4a2e','#f2efe2'],[20,6,4],0.),'18',plate='#f2efe2',ink='#0b4a2e',shape='disc',cx=60,cz=126,h=28))}
# outlines in (x, y - z): that runs on over the edge of the wings and of the roof. The colour that covers the middle of the car, from the bonnet's point round to the sill
FIELD=[(258,-200),(260,-166),(284,-160),(300,-150),(347,-138),(359,-124),(409,-108),(356,-107),(300,-101),(262,-88),(236,-50),(214,-15),(268,-24),(346,-6),(280,6),(231,14),(192,32),(212,44),(240,66),(222,88),(200,118),(194,150),(230,215),(-420,215),(-420,-320),(258,-320)]
REAR=[(-600,-320),(-300,-320),(-300,-140),(-24,-140),(-28,-60),(-42,-3),(8,3),(76,21),(15,16),(-32,7),(-119,5),(-94,34),(-190,21),(-312,10),(-250,30),(-190,42),(-140,55),(-130,92),(-116,108),(-94,114),(-72,130),(-24,155),(-4,166),(-4,215),(-600,215)]
PANEL=[(-104,93),(-41,94),(74,86),(154,81),(128,127),(51,134),(-62,132),(-84,118)]
def dag(P,u,v): return poly(P,u,v)
def daggers(front,mid,rear,edge):
    x,y,z,ay,aa,lay,C,isp,WING,SIDE,TOP=(G[k] for k in('x','y','z','ay','aa','lay','C','isp','WING','SIDE','TOP'));q=ay-z;car=~WING;n=len(x);c=np.repeat(C(front)[None],n,0);E,M,B,F=C(edge),C(mid),C(rear),C(front)
    def put(c,d,col,w,on=1.): c=lay(c,E,on*aa(d-w,.5)) if w else c;return lay(c,col,on*aa(d,.5))
    body=car*(x<440)*1.
    for T in([(300,-26),(394,-3),(290,13)],[(340,-122),(350,-98),(431,-97),(408,-112)]): c=lay(c,E,body*aa(dag(T,x,q),.5))          # the daggers' long black points
    c=put(c,dag(FIELD,x,q),M,7.5,body);roof=z>228
    d=dag(REAR,x,q);c=put(c,np.where(roof&(ay<128),99.,d),B,6.,body*(1-roof*1.));c=lay(c,E,body*(1-roof)*aa(dag(PANEL,x,q)-6,.5));c=lay(c,F,body*(1-roof)*aa(dag(PANEL,x,q),.5))
    c=lay(c,B,body*(x>-98)*(x<-26)*(ay>104)*(z>172)*1.)
    # the roof: pale points at the front, stripes running back
    r=roof*(x<75)*(x>-300)*car*1.
    for P in([(-300,160),(-300,46),(-250,50),(-140,78),(-43,97),(6,106),(-60,110),(-122,122),(-130,150)],[(-300,44),(-300,26),(-111,20),(-11,26),(4,33),(-60,40)]): c=put(c,dag(P,x,ay),B,5.,r)
    for P in([(-14,0),(50,37),(50,-37)],[(-58,48),(-15,76),(-8,91),(26,102),(60,100),(60,49)]): c=put(c,dag(P,x,ay),F,6.5,r*(x<70))
    c=lay(c,B,body*np.maximum((x<-300)*(ay<150)*(z>150),(x<-225)*(ay>98)*(z>170))*(z<=228)*1.);bt=body*(x<-325)*(z>175)*(ay<120)*1.          # the boot, with its three fangs
    for P in([(-392,0),(-338,22),(-300,24),(-300,-24),(-338,-22)],[(-390,61),(-338,60),(-300,56),(-300,92),(-338,88)]): c=put(c,dag(P,x,ay),M,7.,bt)
    return lay(c,B,(isp('back')&car)*(x<-330)*(z<184)*1.)
def seg(u,v,a,b): a,b=np.array(a,float),np.array(b,float);t=np.clip(((u-a[0])*(b-a)[0]+(v-a[1])*(b-a)[1])/((b-a)**2).sum(),0,1);return np.hypot(u-a[0]-t*(b-a)[0],v-a[1]-t*(b-a)[1])
def trim(c):
    x,y,z,ay,aa,lay,SIDE,TOP,isp,K,mesh_,GLASS,WING=(G[k] for k in('x','y','z','ay','aa','lay','SIDE','TOP','isp','K_','mesh_','GLASS','WING'));car=~WING;q=R.front(x,y,z);b=R.back(x,y,z);ys=np.sign(y)*ay;nose=(x>335)*1.
    # panel lines: doors, boot, the bumper's edge
    sd=SIDE&(ay>120);L=[np.where(sd&(z<166)&(z>58),ln(x+58),99.),np.where((x>300)&(ay>33)&car,ln(z-np.interp(ay,*zip(*R.SEAM))),99.),np.where(TOP&(x<-352)&(x>-405)&(z<200),ln(ay-133),99.)]
    for l in L: c=lay(c,c*.42,car*aa(l,.5))
    c=lay(c,K,aa(np.minimum(GLASS,99)-4.2,.6))
    # the grille, the low grilles, the small intakes: black, with mesh at the back of the low ones
    for k,e in(('grille',.8),('low',.7),('side',.7)): c=lay(c,K,nose*aa(q[k]-e,.5))
    g=(.36,.38,.4);c=mesh_(c,nose*aa(q['low']+2,1.5),ys,z,3.4,.5,g);c=mesh_(c,nose*aa(q['side']+2,1.5),ys,z,3.4,.5,g)
    r=np.hypot(ay-R.SPOT[0],z-R.SPOT[1]);c=lay(c,K,nose*aa(r-9.,.5));c=lay(c,(.72,.78,.82),nose*aa(r-6.2,.8));c=lay(c,(.96,.98,1.),nose*aa(r-2.6,1.2))
    # the lamps: black, three ringed lights, a bent strip, then mesh in to the grille
    l=q['lamp'];c=lay(c,(.04,.05,.075),nose*aa(l-.6,.5));c=mesh_(c,nose*aa(np.maximum(l+1.5,ay-81),1.),ys,z,2.6,.4,(.3,.32,.34));glow=(.62,.84,1.)
    for a,k,w in R.RINGS: p=np.hypot(ay-a,z-k);c=lay(c,(.10,.2,.42),nose*aa(np.maximum(p-w,l+1),.8));c=lay(c,glow,nose*aa(np.maximum(abs(p-w+.8)-.75,l+.6),.5));c=lay(c,(.82,.94,1.),nose*aa(p-w*.36,.8))
    s=np.minimum.reduce([seg(ay,z,a,k) for a,k in zip(R.STRIP,R.STRIP[1:])]);c=lay(c,glow,nose*aa(np.maximum(s-.75,l+.6),.5));c=lay(c,glow,nose*aa(np.maximum(np.minimum(seg(ay,z,(155,116.5),(168,125)),seg(ay,z,(168,125),(161,112)))-.6,l+.6),.5))
    # tail lamps: a long bar, and four hooks at the corner
    t=b['tails'];B_=(x<-340)*1.;c=lay(c,K,B_*aa(t-.7,.5));p=np.minimum.reduce([seg(ay,z,(68,151.5),(127,154.5))]+[seg(ay,z,(133+k*7,155),(139+k*4.6,123-(k==2)*2)) for k in(0,1,2)]+[seg(ay,z,(131,155.5),(150,155.5))])
    c=lay(c,(.62,.03,.03),B_*aa(np.maximum(p-2.7,t+1.2),.6));c=lay(c,(1.,.30,.14),B_*aa(np.maximum(p-.8,t+1.6),.6));c=lay(c,(.9,.92,.94),B_*aa(np.maximum(seg(ay,z,(90,146.6),(108,147.6))-1.1,t+.8),.5))
    # the plate (blank) and the exhausts
    c=lay(c,K,B_*aa(b['plate']-.6,.5));c=mesh_(c,B_*aa(b['plate']+2,1.),y,z,3.,.45,(.16,.165,.175));c=lay(c,K,B_*aa(b['exh']-.6,.5));c=mesh_(c,B_*aa(b['exh']+1.5,1.),ys,z,2.6,.42,(.2,.205,.215))
    for a,k,w in R.PIPES: p=np.hypot(ay-a,z-k)-w;c=lay(c,(.66,.68,.7),B_*aa(p,.5));c=lay(c,(.02,.02,.022),B_*aa(p+2.4,.5))
    return c
