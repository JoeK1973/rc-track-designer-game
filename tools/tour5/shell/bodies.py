"""The bodies of the 1:5 four-wheel drive touring car, as numbers: our own generic shapes, from Joe's
pictures. Millimetres: x forward (0 half way between the axles, 530 apart), y left, z up from the ground.
C: height along the middle; F, YF: the wings' crest (height, half width); W, ZW: the widest line; cab: windscreen foot x, z;
roof front x, z; roof back x, z; back window foot x, z; half widths at the waist, the roof and the back."""
import numpy as np
B={}
def body(k,up=0,**d):
    """up: how much blunter and higher the nose stands than the lines below say (mm)"""
    if up:
        g=lambda x,p:up*float(np.interp(x,*zip(*p)));hi=lambda P,q=1.:[(a,b+up*q) for a,b in P]
        d['C']=[(x,z+g(x,[(230,0),(340,.45),(400,.78),(440,.95),(478,1.05)])) for x,z in d['C']];d['F']=[(x,z+g(x,[(290,0),(400,.42),(440,.8),(478,1.1)])) for x,z in d['F']]
        d['nprof']=[(z if z<50 else z+up,v) for z,v in d['nprof']];d['lamp']=d['lamp'] and hi(d['lamp']);d['beams']=[(a,b+up,r) for a,b,r in d['beams']];d['grille']=[[(a,b+up*(1. if b>70 else .5)) for a,b in P] for P in d['grille']]
        for k2 in('mouth','cheek'): d[k2]=d[k2] and [(a,b+up*.35*(b>45)) for a,b in d[k2]]
    B[k]=d
ZW=[(478,45),(400,72),(340,108),(265,130),(180,108),(0,96),(-180,108),(-265,130),(-350,110),(-478,80)]

# measured from photos: its surfaces are in sport_body.py and sport.py. What's here is only what parts.py needs.
body('sport',name='Sports saloon',C=[(478,128),(440,144),(400,160),(352,164),(289,185),(187,193),(20,202),(-220,209),(-343,210),(-402,210),(-478,209)],F=[(478,90),(0,199),(-478,190)],YF=[(478,110),(0,160),(-478,118)],
 W=[(478,146),(0,186),(-478,150)],ZW=ZW,tuck=0,cab=dict(xc=210,zc=194,xf=48,zf=275,xr=-240,zr=272,xb=-364,zb=206,yw=157,yr=122,yb=118),pillars=[(-62,.1,6)],quarter=-262,qs=0,qr=5,beltup=0,
 nose=[(0,462),(75,457),(120,448),(165,428),(205,371)],nprof=[(0,0),(300,100)],tail=[(0,464),(98,449),(133,434),(155,404),(205,360)],tprof=[(0,0),(300,100)],grille=[],lamp=None,beams=[],squares=[],mouth=None,cheek=None,slot=None,tl=[],
 vents=[],duct=None,gills=None,louvre=False,wing='low',split=0.,flick=0,rfin=0,edgez=9,pods=None,dome=None,crease=None,posts=(352,-402),plainnose=True,mirrors=False,measured=True)
body('vee',name='Sports coupé',C=[(478,120),(425,133),(361,151),(284,166),(207,170),(20,176),(-220,196),(-343,193),(-408,187),(-478,187)],F=[(478,90),(0,176),(-478,180)],YF=[(478,110),(0,160),(-478,118)],
 W=[(478,146),(0,186),(-478,150)],ZW=ZW,tuck=0,cab=dict(xc=217,zc=168,xf=55,zf=266,xr=-240,zr=272,xb=-346,zb=196,yw=157,yr=122,yb=118),pillars=[(-62,.1,6)],quarter=-262,qs=0,qr=5,beltup=0,
 nose=[(0,453),(75,446),(120,432),(165,400),(205,342)],nprof=[(0,0),(300,100)],tail=[(0,412),(98,403),(145,392),(165,384),(205,351)],tprof=[(0,0),(300,100)],grille=[],lamp=None,beams=[],squares=[],mouth=None,cheek=None,slot=None,tl=[],
 vents=[],duct=None,gills=None,louvre=False,wing='plates',split=0.,flick=0,rfin=0,edgez=9,pods=None,dome=None,crease=None,posts=(361,-365),posty=(54,48),screws=((424.5,74,95,.97,.22),(349,207.5,97,.25,.97)),plainnose=True,mirrors=False,measured=True)
