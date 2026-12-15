# Draws the perimeter's downpipe texture (4 m of it, once round) and the pine of
# its corner pieces. Run from the repository root; needs numpy and Pillow. The
# website has copies in public/textures/downpipe.
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
rng=np.random.default_rng(7)
H,Wd=2560,256   # along 4 m, round 0.4 m
def noise(h,w,sy,sx):
    a=rng.random((max(2,int(h/sy)),max(2,int(w/sx))))
    a=np.concatenate([a,a[:1]],0); a=np.concatenate([a,a[:,:1]],1)
    im=Image.fromarray((a*255).astype('uint8')).resize((w+int(w/(a.shape[1]-1)),h+int(h/(a.shape[0]-1))),Image.BICUBIC)
    return np.asarray(im,float)[:h,:w]/255
u=(np.arange(Wd)+.5)/Wd
# round the pipe: 0-.25 one side (upwards), .25-.5 top, .5-.75 other side (down), .75-1 underneath
low=np.where(u<.25,1-u/.25,np.where(u<.5,0,np.where(u<.75,(u-.5)/.25,1)))
top=((u>.25)&(u<.5)).astype(float)
img=np.ones((H,Wd,3))*np.array([214,215,209])/255.
grime=noise(H,Wd,150,60)*.5+noise(H,Wd,50,30)*.3+noise(H,Wd,14,10)*.2
dust=np.clip((grime-.42)*2.2,0,1)
k=dust*(.22+.16*low[None,:]**1.5)+.16*low[None,:]**5
brown=np.array([150,141,124])/255.
img=img*(1-k[...,None])+brown*k[...,None]
fine=rng.normal(0,.006,(H,Wd,1)); img+=fine
# scuffs: dark rubber off the cars' bumpers and tyres, mostly low on the sides; light scratches
layer=Image.new('L',(Wd,H),0)
d=ImageDraw.Draw(layer)
for _ in range(80):
    side=rng.integers(2); low_=abs(rng.normal(0,.35)); low_=min(low_,.95)
    x=(low_*.25 if side==0 else .75-low_*.25)*Wd; y=rng.random()*H; L=rng.gamma(2,22); s=rng.normal(0,.08)*L
    d.line([(x,y),(x+s,y+L)],fill=int(rng.integers(40,135)),width=int(rng.choice([1,1,2,3])))
for _ in range(30):
    x=rng.random()*Wd; y=rng.random()*H; L=rng.gamma(2,14)
    d.line([(x,y),(x+rng.normal(0,.4)*L,y+L)],fill=int(rng.integers(20,60)),width=1)
m=np.asarray(layer.filter(ImageFilter.GaussianBlur(.9)),float)[...,None]/255*.75
img=img*(1-m)+np.array([62,61,60])/255.*m
Image.fromarray((np.clip(img,0,1)*255).astype('uint8')).save('assets/textures/downpipe/pipe_diff.jpg',quality=88)
# the L-pieces: planed softwood, grain along y
n=256
gx=np.arange(n)/n
wob=noise(n,n,120,90)*.12
g=np.sin((gx[None,:]+wob)*2*np.pi*9)*.5+.5
g=g**3*.55+noise(n,n,128,3)*.45
c=np.array([214,176,124])/255.; e=np.array([166,118,70])/255.
w=c*(1-g[...,None]*.6)+e*g[...,None]*.6
Image.fromarray((np.clip(w,0,1)*255).astype('uint8')).save('assets/textures/downpipe/pine_diff.jpg',quality=88)
