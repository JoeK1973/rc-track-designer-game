"""The livery sheet: a square 1345 mm across, every panel a straight-on view at the same scale (as on the other cars).
panel: (left, top, width, height, how a point goes on to it)"""
S=1345.
P={
 'left':  (10,10,905,262,lambda x,y,z:(457-x,263-z)),
 'right': (10,282,905,262,lambda x,y,z:(x+447,263-z)),
 'top':   (10,554,905,416,lambda x,y,z:(457-x,208+y)),
 'front': (925,10,412,262,lambda x,y,z:(206+y,263-z)),
 'back':  (925,282,412,262,lambda x,y,z:(206-y,263-z)),
}
NAMES={'left':'LEFT SIDE','right':'RIGHT SIDE','top':'TOP','front':'FRONT','back':'BACK'}
def uv(panel,x,y,z):
    l,t,w,h,f=P[panel];u,v=f(x,y,z);return (l+u)/S,(t+v)/S
