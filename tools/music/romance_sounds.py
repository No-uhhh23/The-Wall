"""Makes the few sounds of the romance scenes, all original (audio/romance/):
knock, paper, glass, heart, gift, and Thessaly's tune and song on a small harp.
  python tools/music/romance_sounds.py audio/romance     (numpy, scipy, soundfile)"""
import numpy as np, soundfile as sf, sys
SR=44100
rng=np.random.default_rng(4)
def env(n,a,d): 
    t=np.arange(n)/SR; return np.minimum(t/a,1)*np.exp(-t/d)
def reverb(x,secs=2.2,mix=0.25,dark=0.35):
    n=int(SR*secs); ir=rng.normal(size=(n,2))*np.exp(-np.arange(n)/SR/(secs/5))[:,None]
    # darken with time: one-pole
    out=np.zeros_like(ir); a=dark
    for c in range(2):
        y=0.0
        k=np.exp(-2*np.pi*4200/SR)
        from scipy.signal import lfilter
        out[:,c]=lfilter([1-k],[1,-k],ir[:,c])
    out/=np.sqrt((out**2).sum(0))
    from scipy.signal import fftconvolve
    if x.ndim==1: x=np.stack([x,x],1)
    wet=np.stack([fftconvolve(x[:,c],out[:,c]) for c in range(2)],1)
    dry=np.zeros_like(wet); dry[:len(x)]=x
    return dry*(1-mix)+wet*mix*1.6
def save(name,x,peak=0.7):
    x=x/np.abs(x).max()*peak
    n=int(0.02*SR); x[-n:]*=np.linspace(1,0,n)[:,None] if x.ndim>1 else np.linspace(1,0,n)
    sf.write(f'{OUT}/{name}.ogg',x.astype(np.float32),SR,format='OGG',subtype='VORBIS')
OUT=sys.argv[1]
from scipy.signal import lfilter, butter, sosfilt
# --- knock: three raps on an oak door
def rap(g):
    n=int(.28*SR); t=np.arange(n)/SR
    x=sum(a*np.sin(2*np.pi*f*t+p)*np.exp(-t/d) for f,a,d,p in [(138,1,.045,0),(231,.7,.035,1),(402,.45,.022,2),(690,.25,.014,0),(1150,.14,.008,1)])
    x+=rng.normal(size=n)*np.exp(-t/.004)*.5
    return x*g
x=np.zeros(int(1.3*SR))
for t0,g in [(0.0,.8),(.24,1),(.5,.85)]:
    r=rap(g); i=int(t0*SR); x[i:i+len(r)]+=r
save('knock',reverb(x,.7,.18),.75)
# --- paper sliding over a floor
n=int(.75*SR); t=np.arange(n)/SR
b=sosfilt(butter(2,[1800,7500],'band',fs=SR,output='sos'),rng.normal(size=n))
e=np.interp(t,[0,.05,.3,.42,.5,.6,.75],[0,.7,1,.25,.5,.12,0])*(0.75+.25*np.sin(2*np.pi*23*t))
save('paper',reverb(b*e,.4,.1),.32)
# --- a small bottle breaking, then its light leaving
n=int(2.6*SR); x=np.zeros((n,2)); 
for k in range(70):
    t0=abs(rng.normal(0,.05)) if k<36 else .05+rng.exponential(.22)
    f=rng.uniform(2300,9500); d=rng.uniform(.02,.16); m=int(d*7*SR); i=int(t0*SR)
    if i+m>=n: m=n-i-1
    tt=np.arange(m)/SR; s=np.sin(2*np.pi*f*tt+rng.uniform(0,6))*np.exp(-tt/d)*rng.uniform(.1,.5)*(1 if k<36 else .5)
    p=rng.uniform(.2,.8); x[i:i+m,0]+=s*p; x[i:i+m,1]+=s*(1-p)
m=int(.05*SR); x[:m]+=(rng.normal(size=(m,2))*np.exp(-np.arange(m)/SR/.01)[:,None])*.8
for j,f in enumerate([1046.5,1318.5,1568,2093]):
    i=int((.9+.13*j)*SR); m=n-i; tt=np.arange(m)/SR
    s=np.sin(2*np.pi*f*tt)*np.exp(-tt/.5)*.22*np.minimum(tt/.02,1); x[i:,0]+=s; x[i:,1]+=s*.8
save('glass',reverb(x,1.6,.25),.55)
# --- harp (Karplus-Strong with a soft pluck and a wooden body)
def pluck(f,secs,g=1.0,bright=.5):
    n=int(secs*SR); per=SR/f; N=int(per); frac=per-N
    ex=rng.normal(size=N); k=np.exp(-2*np.pi*(900+bright*3600)/SR); ex=lfilter([1-k],[1,-k],ex); ex-=ex.mean(); ex/=np.abs(ex).max()
    # pluck position comb
    pp=int(N*.28); ex=ex-np.roll(ex,pp)*.6
    b=np.zeros(n); b[:N]=ex
    loss=.9985-.0009*(f/440)
    # y[n]=x[n]+loss*((1-s)*y[n-N]+s*y[n-N-1])
    s=.5*frac+.22
    a=np.zeros(N+2); a[0]=1; a[N]=-loss*(1-s); a[N+1]=-loss*s
    y=lfilter([1],a,b)
    body=y+.35*sosfilt(butter(2,[180,420],'band',fs=SR,output='sos'),y)
    return body*g*np.exp(-np.arange(n)/SR/(1.9*(330/f)**.4))
def choir(f,secs,g):
    n=int(secs*SR); t=np.arange(n)/SR; out=np.zeros((n,2))
    for v in range(7):
        det=2**(rng.normal(0,5)/1200); vib=1+.0035*np.sin(2*np.pi*rng.uniform(4.6,5.6)*t+rng.uniform(0,6))
        ph=2*np.pi*np.cumsum(f*det*vib)/SR
        s=sum(np.sin(h*ph)*(1/h**1.1)*(np.exp(-((h*f-620)/320)**2)+.55*np.exp(-((h*f-1080)/260)**2)+.1*np.exp(-((h*f-2650)/500)**2)+.06) for h in range(1,14))
        s+=.04*sosfilt(butter(2,[700,2600],'band',fs=SR,output='sos'),rng.normal(size=n))
        p=rng.uniform(.2,.8); out[:,0]+=s*p; out[:,1]+=s*(1-p)
    e=np.minimum(t/.55,1)*np.minimum((secs-t)/.9,1).clip(0)
    return out*(e*g/7)[:,None]
N=lambda s:440*2**((s-69)/12)
# eleven notes in E aeolian that stop short of home (on the 2nd)
tune=[(76,1),(79,1),(83,2),(81,1),(79,1),(78,1.5),(74,.5),(76,2),(71,1),(74,1),(78,3)]
# the answer: comes down, and lands on E
answer=[(79,1),(78,1),(76,2),(74,1),(76,1),(71,2),(72,1),(74,1),(76,1.5),(75,.5),(76,4)]
beat=.62
def play(seq,start,buf,g=1.0,low=None):
    t=start
    for m_,l in seq:
        s=pluck(N(m_),4.2,g*rng.uniform(.88,1),.45); i=int((t+rng.normal(0,.008))*SR); i=max(i,0); e=min(i+len(s),len(buf)); buf[i:e]+=s[:e-i,None]*np.array([.55,.45]); t+=l*beat
    return t
def bass(ch,start,buf):
    for k,(notes,bt) in enumerate(ch):
        for j,m_ in enumerate(notes):
            s=pluck(N(m_),4.5,.42,.25); i=int((start+bt*beat+j*.045)*SR); e=min(i+len(s),len(buf)); buf[i:e]+=s[:e-i,None]*np.array([.42,.58])
buf=np.zeros((int(13.5*SR),2)); 
end=play(tune,.05,buf); 
bass([((52,59),0),((48,55),4),((50,57),7.5)],.05,buf)
save('tune',reverb(buf,3.2,.3),.6)
L=beat*(sum(l for _,l in tune)+sum(l for _,l in answer))+1.2
buf=np.zeros((int((L+3.5)*SR),2))
end=play(tune,.05,buf); bass([((52,59,64),0),((48,55,64),4),((50,57,62),7.5),((47,54,62),12)],.05,buf)
s2=end+.25
end2=play(answer,s2,buf,1.05); bass([((48,55,64),0),((45,52,60),4),((47,54,59),8),((52,59,64),12)],s2,buf)
def add(x,t0):
    i=int(t0*SR); e=min(i+len(x),len(buf)); buf[i:e]+=x[:e-i]
for notes,bt,l in [((52,59),8,7),]:
    for m_ in notes: add(choir(N(m_),l*beat,.16),bt*beat)
for notes,bt,l in [((55,60,64),0,4.4),((52,57,60),4,4.4),((54,59,62),8,4.4),((52,59,64,68),12,6.2)]:
    for m_ in notes: add(choir(N(m_),l*beat,.2),s2+bt*beat)
save('song',reverb(buf,3.6,.32),.62)
# --- heart: two warm bells a third apart over a low hum; gift: a small rising glint
def bell(f,secs,g):
    n=int(secs*SR); t=np.arange(n)/SR
    return g*sum(a*np.sin(2*np.pi*f*r*t)*np.exp(-t/(d*secs/3)) for r,a,d in [(1,1,1),(2.0,.4,.6),(3.01,.18,.35),(4.2,.07,.2)])*np.minimum(t/.006,1)
x=np.zeros(int(4.5*SR))
for m_,t0,g in [(64,0,.7),(68,.16,.6),(71,.34,.6),(76,.6,.55),(80,1.05,.35)]:
    s=pluck(N(m_),3.2,g,.3)+bell(N(m_),3.2,g*.12); i=int(t0*SR); e=min(i+len(s),len(x)); x[i:e]+=s[:e-i]
x=np.stack([x,x],1); c=choir(N(52),3.8,.22)+choir(N(59),3.8,.18)+choir(N(64),3.8,.12); x[:len(c)]+=c
save('heart',reverb(x,3.0,.33),.5)
x=np.zeros(int(2.2*SR))
for m_,t0 in [(76,0),(80,.09),(83,.18),(88,.3)]:
    s=pluck(N(m_),1.8,.6,.6)+bell(N(m_),1.8,.16); i=int(t0*SR); e=min(i+len(s),len(x)); x[i:e]+=s[:e-i]
save('gift',reverb(x,1.8,.28),.45)
