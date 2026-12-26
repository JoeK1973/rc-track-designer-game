"""The livery sheet: a 480 mm square, every panel a straight-on view at the same scale (as on the other cars).
panel: (left, top, width, height, how a point goes on to it)"""
S=480.
F=197.5;TOPZ=97.
P={
 'left':  (10,10,370,97,lambda x,y,z:(F+1-x,TOPZ-z)),
 'right': (10,113,370,97,lambda x,y,z:(x+153.5,TOPZ-z)),
 'top':   (10,216,370,136,lambda x,y,z:(F+1-x,68+y)),
 'fwing': (10,374,136,60,lambda x,y,z:(68-y,202-x)),
 'rwing': (190,369,108,38,lambda x,y,z:(54-y,-148-x)),
 'rback': (190,417,108,44,lambda x,y,z:(54-y,94-z)),
 'front': (330,374,136,97,lambda x,y,z:(68+y,TOPZ-z)),
 'fendl': (390,16,60,35,lambda x,y,z:(202-x,49-z)),
 'fendr': (390,62,60,35,lambda x,y,z:(x-142,49-z)),
 'rendl': (390,110,40,68,lambda x,y,z:(-144.5-x,94-z)),
 'rendr': (437,110,40,68,lambda x,y,z:(x+184.5,94-z)),
 'hleft': (390,232,34,32,lambda x,y,z:(18-x,83-z)),
 'hright':(430,232,34,32,lambda x,y,z:(x+16,83-z)),
 'hfront':(390,271,32,32,lambda x,y,z:(16+y,83-z)),
 'hback': (430,271,32,32,lambda x,y,z:(16-y,83-z)),
 'htop':  (390,310,34,32,lambda x,y,z:(18-x,16+y)),
 'driver':(425,310,52,32,lambda x,y,z:(44-x,16+y)),
}
NAMES={'left':'LEFT SIDE','right':'RIGHT SIDE','top':'TOP','fwing':'FRONT WING','rwing':'REAR WING','rback':'REAR WING FROM BEHIND','front':'FRONT','fendl':'FRONT WING END, LEFT','fendr':'FRONT WING END, RIGHT',
 'rendl':'REAR WING END, LEFT','rendr':'REAR WING END, RIGHT','hleft':'HELMET LEFT','hright':'HELMET RIGHT','hfront':'HELMET FRONT','hback':'HELMET BACK','htop':'HELMET TOP','driver':'DRIVER'}
def uv(panel,x,y,z):
    l,t,w,h,f=P[panel];u,v=f(x,y,z);return (l+u)/S,(t+v)/S
