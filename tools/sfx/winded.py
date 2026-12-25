# The quiet breath when a blow or a roll is refused (audio/combat/winded_*.wav): noise through three throat resonances.
# Run from the project folder: python3 tools/sfx/winded.py
import numpy as np, wave
R=44100
def res(x,f,q):
    w=2*np.pi*f/R; r=np.exp(-w/(2*q)); a1=-2*r*np.cos(w); a2=r*r
    y=np.zeros_like(x); p1=p2=0.
    for i in range(len(x)):
        v=x[i]-a1*p1-a2*p2; y[i]=v; p2=p1; p1=v
    return y/np.abs(y).max()
for k in range(3):
    g=np.random.default_rng(7+k); n=int(R*(.62+.05*k)); t=np.arange(n)/n
    x=g.standard_normal(n)
    y=.55*res(x,620+40*k,2.2)+.8*res(x,1450-60*k,2.6)+.35*res(x,2700+90*k,2.5)
    env=np.minimum(t/.12,1)**1.5*np.exp(-3.2*np.maximum(t-.14,0))*np.minimum((1-t)/.15,1)
    env*=1+.12*np.sin(2*np.pi*(7+k)*t)      # not perfectly even
    y=y*env; y=y/np.abs(y).max()*.5
    f=wave.open(f'audio/combat/winded_{k+1}.wav','wb'); f.setnchannels(1);f.setsampwidth(2);f.setframerate(R);f.writeframes((y*32767).astype('<i2').tobytes());f.close()
