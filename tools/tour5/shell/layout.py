"""The livery sheet: a square 1400 mm across, every panel a straight-on view at the same scale. The same for all six bodies.
panel: (left, top, width, height, how a point goes on to it)"""
S=1400.
P={
 'left':  (10,10,960,290,lambda x,y,z:(480-x,290-z)),
 'right': (10,310,960,290,lambda x,y,z:(x+480,290-z)),
 'top':   (10,610,960,420,lambda x,y,z:(480-x,210+y)),
 'front': (980,10,412,290,lambda x,y,z:(206+y,290-z)),
 'back':  (980,310,412,290,lambda x,y,z:(206-y,290-z)),
 'wing':  (980,610,412,110,lambda x,y,z:(206+y,-x-390)),
}
NAMES={'left':'LEFT SIDE','right':'RIGHT SIDE','top':'TOP','front':'FRONT','back':'BACK','wing':'WING'}
def uv(panel,x,y,z):
    l,t,w,h,f=P[panel];u,v=f(x,y,z);return (l+u)/S,(t+v)/S
