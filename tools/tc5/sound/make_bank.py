"""Cuts the 1:5 car's engine sound out of recordings of the real engine (Joe's own videos):
single turns of the engine, in runs of five, at ten speeds, pulling and slowing. The game and
the website play them end to end at whatever speed the engine is turning (petrol_voice.gd,
petrolVoice.ts).
  python make_bank.py <video0.wav> <video1.wav> <out.bin>
File: int16, [load: pulling, slowing][band][run][sample]: five turns of 512 samples, and TAIL more
to fade out under the next run (see the numbers below)."""
import numpy as np,scipy.io.wavfile as w,scipy.signal as sg,sys
BANDS=[56,100,122,148,176,206,238,274,314,360];RUNS,TURNS,N,TAIL=4,5,512,96;CUT=TURNS+2
src=[]
for k,f in enumerate(sys.argv[1:3]):
    r,x=w.read(f);x=x.astype('f8');x/=32768;x=x if x.ndim==1 else x.mean(1);x=sg.sosfiltfilt(sg.butter(2,45,'hp',fs=r,output='sos'),x)
    lo=sg.sosfiltfilt(sg.butter(4,[45,1400],'bp',fs=r,output='sos'),x);src.append((r,x,lo))
def pitch(lo,r,c,near=None):
    """the engine's turn (samples) round sample c"""
    M=2400;s=lo[c-M//2:c+M//2]*np.hanning(M);a=np.fft.irfft(abs(np.fft.rfft(s,8192))**2)[:1000];a/=a[0]+1e-12;l,h=int(r/430),int(r/95);q=a[l:h]/(1-np.arange(l,h)/M)
    p=sg.find_peaks(q)[0]
    if near: p=p[abs(np.log((p+l)/near))<.12]
    if not len(p):return 0,0
    m=q[p].max()
    if m<=0:return 0,0
    j=next(i for i in p if q[i]>.9*m);y0,y1,y2=q[j-1:j+2];return j+l+.5*(y0-y2)/(y0-2*y1+y2),q[j]
# every run of five turns in the clean parts: (speed, rate of change, how clean, turns)
def cut(k,t0,t1,half=False,least=.8):
    r,x,lo=src[k];out=[];c=int(t0*r)
    while c<t1*r:
        T,q=pitch(lo,r,c)
        if q>least and T>0:
            T1,_=pitch(lo,r,min(len(lo)-2000,c+int(6*T)),T);slope=(T-T1)/T if T1 else 0
            if abs(slope)<.12:
                T2=T*(2 if half else 1);a=c-2*T2;st=[a]
                for i in range(CUT): Ti=T2*(1-slope*(i-2)/6*(2 if half else 1));st.append(st[-1]+Ti)
                if st[0]>8 and st[-1]<len(x)-8:
                    tt=np.concatenate([np.linspace(st[i],st[i+1],N,endpoint=False) for i in range(CUT)])
                    y=np.interp(tt,np.arange(int(st[0])-4,int(st[-1])+6),x[int(st[0])-4:int(st[-1])+6])
                    out.append((r/T2,slope,q,y))
        c+=int(.02*r)
    return out
C=cut(0,8.7,14.1)+cut(1,6.0,13.0);I=cut(0,14.4,17.0,True,.5)+cut(1,12.7,15.2,True,.5)
print(len(C),'runs; idle',len(I),np.percentile([c[0] for c in I],[10,50,90]))
bank=np.zeros((2,len(BANDS),RUNS,TURNS*N+TAIL))
mid=lambda y:y[:CUT*N].reshape(CUT,N)[1:-1].mean(0)
def off(y,ref):
    """how far into it the beat falls where the others' does"""
    return int(np.fft.irfft(np.conj(np.fft.rfft(ref))*np.fft.rfft(mid(y)),N).argmax())
order=[5,4,3,2,1,0,6,7,8,9];means={}
for bi in order:
    f=BANDS[bi]
    for load in (0,1):
        P=I if bi==0 else C;s=1 if load==0 else -1
        # (near in speed first; then rising or falling, and clean)
        sc=[abs(np.log(p[0]/f))*(6 if bi else 1)-min(.04,s*p[1])*14*(bi>0)-p[2]*.6 for p in P];pick=[];
        for i in np.argsort(sc):
            if all(abs(i-j)>4 for j in pick): pick.append(i)
            if len(pick)==RUNS: break
        near=means.get(bi+1 if bi<5 else bi-1)
        if load==1: near=means[bi]
        got=[P[i][3]/np.sqrt((P[i][3]**2).mean()) for i in pick]
        if near is None: near=mid(got[0])
        for t in range(2):
            o=[off(g,near) for g in got];lined=[np.roll(mid(g),-k) for g,k in zip(got,o)]
            if bi==order[0] and load==0: near=np.mean(lined,0)
        for j,(g,k) in enumerate(zip(got,o)): bank[load,bi,j]=g[k:k+TURNS*N+TAIL]
        if load==0: means[bi]=np.mean(lined,0)
        print(f,'pull' if load==0 else 'slow','%.0f'%np.mean([P[i][0] for i in pick]),['%.3f'%P[i][1] for i in pick],'%.2f'%np.mean([P[i][2] for i in pick]))
bank/=abs(bank).max(-1,keepdims=True)**.35;bank/=np.sqrt((bank**2).mean(-1,keepdims=True))
g=.98/np.percentile(abs(bank),99.97);print('scale',g);np.round(np.clip(bank*g,-1,1)*32767).astype('<i2').tofile(sys.argv[3])
