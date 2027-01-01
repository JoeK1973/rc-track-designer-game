"""The shape of the Mad Mini Max, Phat Bodies' 1:12 Mini shell, used with their permission (Jon's, 1 Jan 2027).

Measured from 114 photos taken all the way round a real one on its car, with a tape measure in them: the
photos' places were solved together, 49,000 points on its surface were measured between neighbouring ones, and the numbers
below are read off those and off flat views made from the photos. The two halves are averaged, as a real shell
sits a little twisted. Half of it lies within about 0.5 mm of what was measured.

    python tools/mini/mad_mini_max_shape.py      (needs numpy, scipy, scikit-image, trimesh and pymeshlab; run from the project)

Writes mad_mini_max_shell.npz, one half of it (hundredths of a millimetre: x along the car from half way between its axles, y up from
them and z out to its side), which mad_mini_max.py makes the model from.
"""
from pathlib import Path
import numpy as np
from scipy.interpolate import PchipInterpolator, RegularGridInterpolator
from scipy import ndimage as nd
from skimage import measure


def c(p, x):
    """A smooth line through points."""
    a = np.array(p, float); a = a[np.argsort(a[:, 0])]
    return PchipInterpolator(a[:, 0], a[:, 1])(np.clip(x, a[0, 0], a[-1, 0]))


def smax(a, b, k):
    """Where both are: k mm of rounding along the edge."""
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.maximum(a, b) + h * h * k / 4


def smin(a, b, k):
    """Either: k mm of fillet where they meet."""
    return -smax(-a, -b, k)


def table(xs, zs, T, s=(0, 0)):
    """A smooth surface through a table of heights, smoothed by s mm."""
    T = np.array(T, float); X = np.linspace(xs[0], xs[-1], int(abs(xs[-1] - xs[0])) + 1); Z = np.linspace(zs[0], zs[-1], int(zs[-1] - zs[0]) + 1)
    A = PchipInterpolator(np.array(xs, float), PchipInterpolator(np.array(zs, float), T, axis=1)(Z), axis=0)(X)
    f = RegularGridInterpolator((X, Z), nd.gaussian_filter(A, s, mode="nearest"))
    return lambda x, z: f(np.stack([np.clip(x, X[0], X[-1]), np.clip(z, Z[0], Z[-1])], -1))


# The bonnet and front wings from above: heights at each x and distance from the middle.
BON=table([40,52,60,70,80,90,100,110,118,126,134,140],[0,8,14,20,28,36,44,50,55,60,66,72,78,84],[
 [47.5,47.5,47.3,47,46,45,43.5,42,40,37,34,31,28.5,27],[47.3,47.3,47.1,46.7,45.8,44.8,43.3,41.5,39.3,36.6,33,30.3,28,26.5],[46.6,46.6,46.4,46,45.1,44,42.5,40.8,38.6,35.8,32.2,30,28.2,26.5],[45.4,45.4,45.1,44.6,43.5,42.2,40.6,39.2,37.5,35.2,32.6,31,29.5,28],[43.9,43.9,43.5,42.9,41.6,40.1,38.7,37.9,36.8,35.2,33.3,32,30.6,29],
 [42,42,41.5,40.8,39.3,37.6,36.5,36.4,35.9,34.8,33.2,31.8,30.1,28.5],[39.6,39.5,39.2,38.4,36.6,34.9,34.8,35.5,35.6,33.8,31,29,27.1,25],[37,36.9,36.3,35.2,33.5,32.2,33.2,33.6,32.8,30.4,25,22.3,20.6,18.5],[34.7,34.5,33.6,32.2,30.3,30.2,31.9,31.9,30.8,27.2,19.5,16.5,14,11],[29.8,29.6,29,27.6,26,25.8,29,29.2,27,22,13,8,4,0],[20,20,19.5,18.5,17,17,18,18,16,10,2,-4,-8,-12],[8,8,7,6,5,4,4,2,0,-4,-10,-16,-20,-24]],(1.5,.8))
# The nose: how far forward it comes at each height.
NOSE=table([-4,2,6,10,14,18,22,26,30,34,40],[0,10,20,30,40,47,54,62,70,78],[
 [132,132,131.6,131,130.2,129.6,128.9,127.6,124,113],[133.2,133.2,132.5,131.6,130,129.2,128.6,127.2,123,112],[134,134,133,131.8,129.7,128.6,127.8,126,121,110],[134.3,134.2,133.1,131.3,128.9,127.6,126.6,124,118.8,108],[133.9,133.7,132.4,130.2,128.1,127,125.6,121.5,116.5,106.5],[132.8,132.6,131.1,128.9,127.4,126.5,124.6,118,113.8,104.5],[131.2,130.9,129.4,127.4,126.6,126,123.6,114,110.6,102],[129,128.6,127.1,125.3,125.3,125.2,122,110,106.8,99],[125.6,125,123.8,121.9,123,123.6,119,106,102,94],[121,120,119,117,118,120,113,100,96,88],[104,103,102,100,98,96,94,90,86,80]],(1,1))
LIP=[(0,143.5),(8,143.3),(20,141.7),(30,140.3),(40,138.7),(47,137.2),(54,134.9),(62,131.9),(70,126.6),(75.3,121),(78,114),(79.3,106),(80,90)]
WINGS=[(52,77.2),(60,78),(70,79.5),(86,80.2),(100,79.3),(108,78.6),(114,78.1),(121,75.4),(128,69.6),(135,61.5),(140,45)]
DOOR=[(-18,72.3),(-12,72.2),(-8,71.8),(-5,70.3),(0,70.1),(5,69.9),(10,69.4),(15,68.6),(20,67.5),(25,66.2),(30,64.7),(35,62.7),(39,60.6),(44,57)]
# The cabin.
ROOF=[(48,69.3),(40,71.3),(30,72.7),(20,73.8),(10,74.7),(0,75.4),(-10,75.9),(-20,76.3),(-30,76.6),(-40,76.9),(-50,77.1),(-60,77.1),(-70,76.9),(-80,76.4),(-88,75.5),(-96,74)]
CROWN=[(0,0),(20,-.4),(36,-1.3),(44,-2.3),(50,-4.2),(56,-7.5)]
CABIN=[(30,62),(36,60.5),(40,58.3),(46,57.1),(52,56.2),(58,55.4),(64,54.7),(70,54),(78,53)]
def body(x,y,z):
    az=np.sqrt(z*z+.04); seam=.55*np.exp(-(az/1.1)**2)*np.clip((x-70)/8,0,1)*np.clip((126-x)/8,0,1)
    # bonnet, wings and nose
    nose=NOSE(y,az); lipx=np.interp(az,*np.array(LIP).T); dip=np.interp(az,[0,40,62,78],[-2.2,-1.6,1,5]); t=np.clip((dip+3-y)/6.5,0,1); t=t*t*(3-2*t)
    front=np.where(nose<lipx,nose+(lipx-nose)*t,np.minimum(nose,lipx)); wing=c(WINGS,x)-.12*np.maximum(0,y-16)
    f=smax((y-BON(x,az)-seam)*.93,(az-wing),7); f=smax(f,(x-front)*.95,3.5); low=np.interp(az,[0,42,60,72,80],[-15,-15.3,-16.2,-17.8,-18.5]); low=np.where(x<90,-18.8,low)
    f=np.maximum(f,low-y); rear=np.interp(az,[0,56,65,70],[30,38,51,52.3])+np.interp(y,[-20,24,34],[0,-.3,-2]); f=smax(f,rear-x,1.5)
    # the lamps' round housings
    r=np.hypot(y-18.7,az-47.2); lamp=smax(r-12.4,x-(129.3-.13*(y-10))-np.where(r<10.3,-.7,0),1.2); f=smin(f,np.maximum(lamp,100-x),6)
    # between the wheels
    top=np.interp(x,[-105,-80,-55,-35,40,52],[33,36,38.5,39.6,40.2,41]); door=c(DOOR,y); g=smax(az-door,y-top,2.5); g=np.maximum(g,-17-y); g=np.maximum(g,np.maximum(x-58,-100-x)); f=smin(f,g,3)
    # the back wings
    fwd=c([(-20,-25),(-8,-27.5),(0,-30.3),(8.6,-34),(20,-38),(27,-39.6),(31,-48),(36,-60)],y); in_=np.maximum(fwd-x,0); edge=c(DOOR,y)+.3+np.where(in_<10.5,in_*.9,9.45+(in_-10.5)*.25)
    rear_side=np.minimum(edge,c([(-126,74),(-116,76.3),(-105,77.8),(-85,78.3),(-60,78),(-45,77)],x))
    h=smax((az-rear_side)*.8,(y-DECK(x,az))*.95,2.2)
    # its back: a step under the glass, and the panels pressed into it
    box=lambda a0,a1,b0,b1,r: np.clip(.5+np.minimum(np.minimum(az-a0,a1-az),np.minimum(y-b0,b1-y))/r,0,1)
    press=1.3*box(-1,28,-4,14.5,1.6)+1.0*box(61,73.5,-14,21,1.4)+.8*box(47.5,57.5,-5,19,1.4)
    h=smax(h,(TAIL(y,az)+press-x)*.95,1.8); h=np.maximum(h,(x-fwd)*.8); h=np.maximum(h,np.interp(az,[0,33,40,44,46,60,80],[-5.5,-7,-10,-16,-18.8,-18,-17.5])-np.where(x>-75,1.3,0)*np.clip((az-44)/3,0,1)-y); f=smin(f,h,1.0)
    # roof, pillars and glass
    chan=np.interp(x,[-95,-72,-50,-25],[2.5,2.5,1.5,0])*(1-np.clip((az-10)/3.6,0,1)**2*(3-2*np.clip((az-10)/3.6,0,1)))
    roof=c(ROOF,x)+np.interp(az,*np.array(CROWN).T)-chan; side=c(CABIN,y)-np.interp(x,[-95,-60,20,45,60],[1.2,.2,0,2.2,4.5])
    bow=c([(0,0),(20,1.3),(30,3),(40,5.7),(50,10),(56,15)],az); ws=c([(36,71),(42,66.3),(52,58.2),(59,52.9),(69,45.3),(76,40)],y)-bow
    rw=c([(30,-111),(40,-106.3),(50,-101),(58,-96.7),(66,-92.6),(72,-90.5),(80,-88)],y)+c([(0,0),(35,.4),(44,1.5),(50,4),(56,9)],az)
    k=smax(y-roof,az-side,9); k=smax(k,(x-ws)*.8,4); k=smax(k,(rw-x)*.88,3.5); k=np.maximum(k,30-y); f=smin(f,k,2.2)
    return f
DECK=table([-128,-122,-116,-110,-104,-96,-88,-80,-70,-60,-52,-44,-36],[0,20,36,44,50,55,60,66,72,78,84],[
 [20,20,20,19.5,19,19,19,18,16,12,8],[27.5,27.5,26.5,25.5,24.5,24,24,23.5,22.5,19,15],[33.4,33.4,32.5,31,29,28,27.5,27,26,23,18],[37.8,37.8,37,35,32.5,31,29.6,28,26.8,24.5,20],[40,40,40,38.5,36.5,35,33,30.5,28.6,26.5,23],[43,43,43,42,39.5,37.3,35,32,29.8,28.3,26],[44,44,44,44,41.5,38.5,35.7,33.2,31,29.4,27],[44,44,44,44,42,39,36.3,34.3,31.8,30,28],[43,43,43,43,41.5,39,36.8,35,32.6,30,28],[41,41,41,41,40,38.4,36.4,34.4,31.8,29,27],[40,40,40,40,39,37.5,35.3,32.8,29.8,27,25],[39,39,39,39,38,36.5,34,30.5,27.5,25,23],[38,38,38,38,37,35,32,28,25,23,21]],(1.2,.8))
TAIL=table([-22,-12,-6,0,4,8,12,16,22,26,30,34,38,44],[0,20,30,36,42,48,54,62,70,78],[
 [-118,-118,-118,-118,-117,-116,-114.5,-113,-112,-110],[-118,-118,-118,-118.5,-118.8,-118.5,-117.2,-115.2,-113.6,-111],[-118.6,-118.6,-118.6,-119.5,-120.3,-119.8,-118.2,-116,-114.4,-112],[-121,-121,-121,-121.5,-121.8,-121,-119.2,-116.6,-115,-112.6],[-123.3,-123.3,-123.3,-123.3,-123,-121.8,-119.6,-116.8,-115.2,-112.8],[-124,-124,-124,-124,-123.5,-122,-119.5,-116.7,-115.2,-113],[-125.3,-125.3,-125,-124.6,-123.5,-121.6,-119,-116.4,-115,-112.8],[-125.3,-125.2,-124.7,-124,-122.9,-121,-118.5,-115.8,-114.6,-112.4],[-122.9,-122.8,-122.2,-121.5,-120.6,-119.2,-117.3,-114.6,-113.6,-111.2],[-120.3,-120.2,-119.6,-118.8,-117.8,-116.6,-115.2,-113.2,-112,-109.5],[-117.6,-117.4,-116.8,-115.9,-114.7,-113.5,-112.4,-111,-109.5,-107],[-114.6,-114.4,-113.6,-112.5,-111,-109.5,-108.5,-107.5,-106,-104],[-110.9,-110.7,-109.8,-108.8,-107,-105,-104,-103,-102,-100],[-106,-106,-105,-104,-102.5,-100,-98,-97,-96,-95]],(1,1))


def half(step=1.0, edge=1.9):
    import pymeshlab as pl, trimesh
    gx, gy, gz = np.arange(-132, 148, step), np.arange(-24, 84, step), np.arange(-4 * step, 86, step)
    f = body(*np.stack(np.meshgrid(gx, gy, gz, indexing="ij"), -1).reshape(-1, 3).T).reshape(len(gx), len(gy), len(gz))
    V, F, _, _ = measure.marching_cubes(f.astype(np.float32), 0.0); V = V * step + [gx[0], gy[0], gz[0]]
    T = trimesh.Trimesh(V, F, process=False).slice_plane([0, 0, 0], [0, 0, 1])
    down = T.face_normals[:, 1] * (1 if T.face_normals[T.triangles_center[:, 1] > 70][:, 1].sum() > 0 else -1)
    x, y, z = T.triangles_center.T; hidden = ((z < 73) & (x > -60) & (x < -22) & (y < -16.7)) | ((z < 46) & (x > -109) & (x < -50) & (y < -4.5)) | ((z < 74) & (x > 80) & (x < 112) & (y < -14)) | ((np.abs(T.face_normals[:, 0]) > 0.5) & (np.abs(x + 100) < 1.5) & (y < 33) & (z < 73))
    T = T.submesh([~((down < -0.6) & (y < -4.5)) & ~hidden], append=True)   # (open underneath, with nothing across it)
    T.merge_vertices(); T = max(T.split(only_watertight=False), key=lambda part: len(part.faces))
    ms = pl.MeshSet(); ms.add_mesh(pl.Mesh(np.array(T.vertices), np.array(T.faces))); ms.meshing_merge_close_vertices(); ms.meshing_isotropic_explicit_remeshing(iterations=8, targetlen=pl.PureValue(edge), featuredeg=28)
    ms.apply_coord_taubin_smoothing(stepsmoothnum=3); m = ms.current_mesh(); V, F = m.vertex_matrix().copy(), m.face_matrix().copy()
    e = np.sort(F[:, [[0, 1], [1, 2], [2, 0]]].reshape(-1, 2), 1); e, k = np.unique(e, axis=0, return_counts=True); edge = np.unique(e[k == 1])
    V[edge[V[edge, 2] < 1.2], 2] = 0        # (the cut down its middle)
    V[:, 2] = np.maximum(V[:, 2], 0)
    return V, F


if __name__ == "__main__":
    V, F = half(); u, i = np.unique(np.round(V * 100).astype(np.int16), axis=0, return_inverse=True); F = i.ravel()[F]
    F = F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])]; P = u.astype(float)
    n = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]])
    if n[P[F].mean(1)[:, 1] > 7000][:, 1].sum() < 0: F = F[:, ::-1]
    np.savez_compressed(Path(__file__).with_name("mad_mini_max_shell.npz"), points=u, faces=F.astype(np.uint16)); print(len(u), "points,", len(F), "faces")
