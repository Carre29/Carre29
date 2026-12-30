"""Efectos y música, todo sintetizado. Uso: python3 audio.py carpeta_destino (necesita ffmpeg)"""
import numpy as np, subprocess, sys, os
SR=44100; OUT=sys.argv[1]; R=np.random.default_rng(7)
T=lambda s:np.arange(int(s*SR))/SR
def bq(x,f,q,kind='bp'):
    from math import sin,cos,pi
    w=2*pi*f/SR; a=sin(w)/(2*q); c=cos(w)
    b={'bp':(a,0,-a),'lp':((1-c)/2,1-c,(1-c)/2),'hp':((1+c)/2,-(1+c),(1+c)/2)}[kind]; a0,a1,a2=1+a,-2*c,1-a
    try:
        from scipy.signal import lfilter; return lfilter(np.array(b)/a0,[1,a1/a0,a2/a0],x)
    except ImportError: pass
    n=len(x)*2; z=np.exp(-2j*np.pi*np.fft.rfftfreq(n)); H=(b[0]+b[1]*z+b[2]*z*z)/(a0+a1*z+a2*z*z); return np.fft.irfft(np.fft.rfft(x,n)*H,n)[:len(x)]
def env(n,a=.005,d=None,p=2): t=np.linspace(0,1,n); e=np.minimum(1,np.arange(n)/(a*SR)); return e*(1-t)**p
def put(buf,x,t,g=1.0):
    i=int(t*SR); j=min(len(buf),i+len(x)); 
    if j>i: buf[i:j]+=x[:j-i]*g
def nz(s): return R.normal(size=int(s*SR))
def save(n,x,peak=.8,q=4):
    x=x/np.abs(x).max()*peak; p=f'/tmp/_{n}.raw'; (x*32767).astype('<i2').tofile(p); subprocess.run(['ffmpeg','-y','-loglevel','error','-f','s16le','-ar',str(SR),'-ac','1','-i',p,'-q:a',str(q),f'{OUT}/{n}.ogg'],check=True); os.remove(p)
def tone(f,s,h=(1,.3,.12),p=3,a=.004): t=T(s); return sum(g*np.sin(2*np.pi*f*(k+1)*t) for k,g in enumerate(h))*env(len(t),a,p=p)
def thud(f,s,n=.3): t=T(s); return np.sin(2*np.pi*(f*t+f*.35*np.exp(-t*18)/18*4))*env(len(t),p=4)+n*bq(nz(s),f*5,.8)*env(len(t),p=8)
# --- efectos
b=np.zeros(int(.34*SR)); put(b,bq(nz(.03),3500,1)*env(int(.03*SR)),0,.9); put(b,thud(170,.14,.5),.02,.9); put(b,bq(nz(.16),900,2)*env(int(.16*SR),p=2),.03,.25); save('cortar',b,.55)
n=int(.5*SR); x=bq(nz(.5),700,3)*(.5+.5*np.sin(2*np.pi*23*T(.5)))*env(n,.06,p=1.2)+.35*bq(nz(.5),260,2)*env(n,.05,p=1.5); save('exprimir',x,.4)
x=np.zeros(int(.75*SR)); g=np.zeros(len(x))
for i in range(26): t0=.02+i*.018; put(x,tone(420+i*17+R.uniform(-40,40),.06,(1,.2)),t0,.5)
x+=.12*bq(nz(.75),1800,1)*env(len(x),.05,p=1); put(x,tone(2350,.30,(1,.4,.2),p=4),.50,.35); save('servir',x,.4)
x=np.zeros(int(.3*SR)); put(x,tone(1900,.25,(1,.35,.15),p=5),0,.6); put(x,thud(300,.05),0,.4); save('vaso',x,.28)
x=bq(nz(.9),1500,.7)*env(int(.9*SR),.12,p=.9)
for i in range(30): put(x,tone(R.uniform(700,1700),.05,(1,)),R.uniform(0,.8),.25)
save('regar',x,.35)
save('spray',bq(nz(.35),5200,.8)*env(int(.35*SR),.02,p=1.4),.35)
x=np.zeros(int(.2*SR)); put(x,thud(330,.09,.3),0); put(x,bq(nz(.12),2600,1)*env(int(.12*SR),p=3),.02,.4); save('recoger',x,.45)
x=np.zeros(int(.5*SR)); [put(x,thud(R.uniform(140,230),.09,.4),i*.055+R.uniform(0,.02),R.uniform(.5,1)) for i in range(6)]; save('soltar',x,.5)
x=np.zeros(int(.35*SR)); put(x,thud(85,.28,.6),0); put(x,bq(nz(.08),600,1)*env(int(.08*SR)),0,.8); save('caja',x,.7)
x=bq(nz(.45),2900,1.2)*env(int(.45*SR),.01,p=.7)*(.6+.4*np.sin(2*np.pi*38*T(.45))); put(x,thud(130,.16,.8),.30,1.5); save('abrir_caja',x,.5)
x=np.zeros(int(.3*SR)); put(x,thud(95,.22,1.2),.02,1.3); put(x,bq(nz(.05),1500,.8)*env(int(.05*SR)),.02,1.2); save('patada',x,.85)
x=np.zeros(int(.6*SR)); put(x,thud(70,.3,.8),0); put(x,thud(90,.2,.8),.16,.6); save('caer',x,.7)
x=np.zeros(int(.55*SR)); [put(x,tone(f,.4,(1,.5,.25,.12),p=4),t,g) for f,t,g in((1318,0,.6),(1760,.07,.8),(2637,.07,.25))]; save('dinero',x,.45)
x=np.zeros(int(.5*SR)); [put(x,tone(f,.22,(1,.2)),t) for f,t in((880,0),(1175,.12))]; save('mensaje',x,.4)
x=np.zeros(int(.3*SR)); [put(x,tone(f,.14,(1,.5,.3)),t) for f,t in((233,0),(196,.10))]; save('no',x,.4)
x=np.zeros(int(1.3*SR)); [put(x,tone(f,.7,(1,.3,.12)),i*.11) for i,f in enumerate((523,659,784,1047))]; put(x,tone(1319,.8),.44,.5); save('logro',x,.5)
x=np.zeros(int(.6*SR)); t=T(.6); x=bq(np.sin(2*np.pi*np.cumsum(2500+150*np.sin(2*np.pi*28*t))/SR)+.3*nz(.6),2600,2)*env(len(t),.02,p=.8); save('silbato',x,.35)
x=np.zeros(int(.7*SR)); put(x,bq(nz(.35),420,6)*env(int(.35*SR),.1,p=1),0,.5); put(x,thud(110,.2,.9),.38); save('puerta',x,.55)
x=np.zeros(int(.35*SR)); put(x,bq(nz(.12),500,1)*env(int(.12*SR)),0,.5); save('salto',x,.25)
x=np.zeros(int(.09*SR)); put(x,thud(120,.07,.8),0); save('paso',x,.25)
n=int(4*SR); t=T(4); f=46+3*np.sin(2*np.pi*.5*t); ph=np.cumsum(f)/SR; m=sum(np.sin(2*np.pi*ph*k+k)/k**.8 for k in range(1,12)); m=bq(m+.25*nz(4),260,.7,'lp')*(1+.25*np.sin(2*np.pi*ph*.5)); fd=int(.2*SR); m[:fd]=m[:fd]*np.linspace(0,1,fd)+m[-fd:]*np.linspace(1,0,fd); save('camion',m[:-fd],.5)
def voice(name,pts,vow,male,breath=.12,peak=.6):
    s=pts[-1][0]; t=T(s); f=np.interp(t,[p[0] for p in pts],[p[1] for p in pts])*(1 if male else 1.75)*(1+.012*np.sin(2*np.pi*5.5*t)); ph=np.cumsum(f)/SR; g=((ph%1)*-2+1)+breath*nz(s); o=np.zeros(len(t))
    k=1 if male else 1.15
    for (ta,fa) in vow: w=np.interp(t,ta,[1]*len(ta)) if False else np.clip(1-np.abs(t-ta)/(s*.45),0,1); o+=w*sum(a*bq(g,F*k,q) for F,q,a in fa)
    a=np.interp(t,[p[0] for p in pts],[p[2] for p in pts]); save(name,bq(o*a,3800,.7,'lp'),peak)
A=[(700,7,1),(1150,8,.6),(2500,9,.2)]; U=[(330,7,1),(850,8,.4),(2300,9,.08)]; E_=[(480,7,1),(1850,9,.5),(2500,9,.25)]; MM=[(270,5,1),(1000,9,.12),(2200,9,.05)]
for s,male in(('h',1),('m',0)):
    voice('enfado_'+s,[(0,118,0),(.05,128,1),(.22,104,.9),(.30,96,.25),(.36,122,1),(.62,88,.7),(.80,78,0)],[(.12,U),(.32,E_),(.60,A)],male,.35)
    voice('feliz_'+s,[(0,118,0),(.06,126,1),(.28,175,1),(.42,150,.8),(.62,140,0)],[(.10,MM),(.34,MM),(.50,A)],male,.06)
    voice('ay_'+s,[(0,190,0),(.03,235,1),(.22,190,1),(.45,120,0)],[(.05,A),(.34,E_)],male,.2)
# --- música
def pluck(f,s,br=.5):
    n=int(SR/f); buf=R.uniform(-1,1,n); buf=(buf+np.roll(buf,1))/2; N=int(s*SR); out=np.empty(N); i=0
    while i<N: k=min(n,N-i); out[i:i+k]=buf[:k]; buf=(buf*br+np.roll(buf,1)*(1-br))*.994; i+=k
    return out*env(N,.002,p=1.2)
def ep(f,s): t=T(s); return (np.sin(2*np.pi*f*t+1.1*np.exp(-t*5)*np.sin(2*np.pi*f*2*t))+.25*np.sin(2*np.pi*f*4*t)*np.exp(-t*9))*env(len(t),.006,p=1.6)*(1+.12*np.sin(2*np.pi*4.2*t))
def bass(f,s): t=T(s); return (np.sin(2*np.pi*f*t)+.3*np.sin(4*np.pi*f*t))*env(len(t),.008,p=1.3)
N_=lambda m:440*2**((m-69)/12)
def song(name,bpm,chords,mel,dark):
    q=60/bpm; bars=len(chords); L=int(bars*4*q*SR); tail=int(3*SR); x=np.zeros(L+tail); sw=.10*q
    for b_,(root,ch) in enumerate(chords):
        t0=b_*4*q
        if dark:
            for k,nn in enumerate(ch): put(x,ep(N_(nn),3.6*q),t0+k*.018,.20); put(x,ep(N_(nn),1.4*q),t0+2.5*q+k*.012,.10)
            for bt,g in((0,.55),(1.5,.35),(2.75,.40)): put(x,bass(N_(root-12),1.3*q),t0+bt*q,g)
            for bt in(0,2.5): put(x,thud(52,.28,.2),t0+bt*q,.55)
            for bt in(1,3): put(x,bq(nz(.16),1500,.6)*env(int(.16*SR),p=4),t0+bt*q,.30)
            for i in range(8): put(x,bq(nz(.04),7500,1)*env(int(.04*SR),p=4),t0+i*q/2+(sw if i%2 else 0),.10)
        else:
            for bt,d in((0,1),(1,0),(1.5,1),(2,0),(2.5,1),(3,0),(3.5,1)):
                o=ch if d else ch[::-1]
                for k,nn in enumerate(o): put(x,pluck(N_(nn+12),.7*q),t0+bt*q+(sw if bt%1 else 0)+k*.013,.16 if bt%1 else .22)
            for bt,nn in((0,root),(2,root+7),(3.5,root+5)): put(x,bass(N_(nn-12),.9*q),t0+bt*q,.42)
            for i in range(8): put(x,bq(nz(.05),6500,.8)*env(int(.05*SR),.01,p=3),t0+i*q/2+(sw if i%2 else 0),.07 if i%2 else .13)
            for bt in(0,2): put(x,thud(62,.18,.1),t0+bt*q,.35)
        for bt,nn,d in mel[b_%len(mel)]: put(x,(ep if dark else (lambda f,s:tone(f,s,(1,.0,.25,.08),p=3)))(N_(nn+(0 if dark else 12)),d*q*1.6),t0+bt*q+(sw if bt%1 else 0),.17 if dark else .15)
    if dark: x+=.006*bq(nz(len(x)/SR),3000,.5)[:len(x)]
    d=int(.27*SR); y=x.copy(); y[d:]+=.18*x[:-d]; y[2*d:]+=.07*x[:-2*d]; y=bq(y,3000 if dark else 9000,.7,'lp'); y[:tail]+=y[L:L+tail]; save(name,y[:L],.6,3)
C=(48,[60,64,67,71]);Am=(45,[57,60,64,67]);Dm=(50,[62,65,69,72]);G=(43,[59,62,65,67]);F=(41,[60,65,69,72]);Em=(40,[59,64,67,71])
M1=[[(0,67,1),(1.5,69,.5),(2,71,1)],[(0,72,1.5),(2.5,71,.5),(3,69,1)],[(.5,69,.5),(1,72,1),(2.5,74,.5),(3,72,1)],[(0,71,2)],[(0,76,1),(1.5,74,.5),(2,72,1)],[(.5,71,.5),(1,69,1),(3,67,.5)],[(0,69,1),(1.5,72,.5),(2,77,1),(3,76,.5)],[(0,74,2)]]
song('musica_dia',96,[C,Am,Dm,G,C,Em,F,G,Am,Em,F,C,Dm,F,G,G],M1,False)
A9=(45,[60,64,67,71]);F7=(41,[57,60,64,67]);D9=(38,[60,65,69,76]);E7=(40,[56,62,64,71])
M2=[[(1,76,1),(2.5,74,.5)],[(0,72,1.5),(3,71,.5)],[(1.5,69,1)],[(0,68,1),(2,71,1)],[],[(.5,79,.5),(1,76,1)],[(2,74,1),(3.5,72,.5)],[(0,71,2)]]
song('musica_noche',74,[A9,F7,D9,E7,A9,F7,D9,E7,F7,A9,D9,E7],M2,True)
