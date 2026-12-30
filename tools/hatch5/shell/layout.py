"""The livery sheet: a square 1245 mm across, every panel a straight-on view at the same scale (as on the other cars).
panel: (left, top, width, height, how a point goes on to it)"""
S=1245.
P={
 'left':  (10,10,802,284,lambda x,y,z:(408-x,283-z)),
 'right': (10,304,802,284,lambda x,y,z:(x+393,283-z)),
 'top':   (10,598,802,410,lambda x,y,z:(408-x,205+y)),
 'front': (825,10,410,284,lambda x,y,z:(205+y,283-z)),
 'back':  (825,304,410,284,lambda x,y,z:(205-y,283-z)),
}
NAMES={'left':'LEFT SIDE','right':'RIGHT SIDE','top':'TOP','front':'FRONT','back':'BACK'}
def uv(panel,x,y,z):
    l,t,w,h,f=P[panel];u,v=f(x,y,z);return (l+u)/S,(t+v)/S
