"""The livery sheet: a 480 mm square, every panel a straight-on view at the same scale (as on the other cars).
panel: (left, top, width, height, how a point goes on to it)"""
S=480.
F=217.5;TOPZ=99.
P={
 'left':  (10,10,370,97,lambda x,y,z:(F+1-x,TOPZ-z)),
 'right': (10,113,370,97,lambda x,y,z:(x+151.5,TOPZ-z)),
 'top':   (10,216,370,146,lambda x,y,z:(F+1-x,73+y)),
 'fwing': (8,374,174,76,lambda x,y,z:(87-y,241-x)),
 'rwing': (190,369,120,48,lambda x,y,z:(60-y,-160.5-x)),
 'rback': (190,417,120,53,lambda x,y,z:(60-y,101-z)),
 'front': (322,374,146,97,lambda x,y,z:(73+y,TOPZ-z)),
 'fendl': (390,16,48,40,lambda x,y,z:(218-x,44-z)),
 'fendr': (390,65,48,40,lambda x,y,z:(x-170,44-z)),
 'rendl': (390,114,48,52,lambda x,y,z:(-160-x,101-z)),
 'rendr': (390,172,48,52,lambda x,y,z:(x+207.5,101-z)),
 'hleft': (390,232,34,32,lambda x,y,z:(42-x,81-z)),
 'hright':(430,232,34,32,lambda x,y,z:(x-8,81-z)),
 'hfront':(390,271,32,32,lambda x,y,z:(16+y,81-z)),
 'hback': (430,271,32,32,lambda x,y,z:(16-y,81-z)),
 'htop':  (390,310,34,32,lambda x,y,z:(42-x,16+y)),
 'driver':(425,310,52,32,lambda x,y,z:(68-x,16+y)),
}
NAMES={'left':'LEFT SIDE','right':'RIGHT SIDE','top':'TOP','fwing':'FRONT WING','rwing':'REAR WING','rback':'REAR WING FROM BEHIND','front':'FRONT','fendl':'FRONT WING END, LEFT','fendr':'FRONT WING END, RIGHT',
 'rendl':'REAR WING END, LEFT','rendr':'REAR WING END, RIGHT','hleft':'HELMET LEFT','hright':'HELMET RIGHT','hfront':'HELMET FRONT','hback':'HELMET BACK','htop':'HELMET TOP','driver':'DRIVER'}
def uv(panel,x,y,z):
    l,t,w,h,f=P[panel];u,v=f(x,y,z);return (l+u)/S,(t+v)/S
