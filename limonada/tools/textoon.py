import numpy as np, cv2, math
from PIL import Image, ImageDraw
import importlib.util,sys
N=512; rng=np.random.default_rng(4); yy,xx=np.mgrid[0:N,0:N]
def noise(n,beta,seed): r=np.random.default_rng(seed); f=np.fft.fft2(r.normal(size=(n,n))); k=np.hypot(*np.meshgrid(np.fft.fftfreq(n)*n,np.fft.fftfreq(n)*n)); k[0,0]=1; x=np.fft.ifft2(f/k**(beta/2)).real; x-=x.mean(); return x/x.std()
def blot(seed,a=.05): return 1+a*np.clip(np.round(noise(N,3.4,seed)*1.5)/1.5,-1.6,1.6)  # manchas suaves, como pintadas
def save(n,rgb,h=None,s=1.0):
    Image.fromarray(np.clip(rgb,0,255).astype('uint8')).save(f'tt/{n}_col.webp',quality=92)
    h=np.zeros((N,N)) if h is None else h; h=cv2.GaussianBlur(h.astype('float32'),(0,0),1.1); gx=(np.roll(h,-1,1)-np.roll(h,1,1))*s; gy=(np.roll(h,-1,0)-np.roll(h,1,0))*s; v=np.stack([-gx,gy,np.ones_like(h)],-1); v/=np.linalg.norm(v,axis=-1,keepdims=True); Image.fromarray(((v*.5+.5)*255).astype('uint8')).save(f'tt/{n}_nrm.webp',quality=92)
def tint(c,k): return np.array(c)[None,None]*np.broadcast_to(k,(N,N))[...,None]
def planks(n,c,rows,gap,vary,seed,joint=True,grain=.05):
    r=np.random.default_rng(seed); H=N//rows; row=yy//H; v=(yy%H)/H; k=r.uniform(1-vary,1+vary,rows)[row]; e=np.minimum(v,1-v)*H; j=np.clip(e/gap,0,1); g=np.sin((yy+6*np.sin(xx/N*2*math.pi*2+row*2))*2*math.pi*5/H)
    if joint: off=r.integers(0,N,rows)[row]; d=np.abs((xx-off+N//2)%N-N//2); j*=np.clip(d/gap,0,1); k=k*np.where((xx-off)%N<N//2,1,1+vary*.7)
    save(n,tint(c,k*(.55+.45*j)*(1+grain*(g>.55))*blot(seed)),j*2,1.3)
planks('oak',(186,134,82),4,4,.07,1); planks('darkwood',(112,78,54),4,4,.10,2); planks('timber',(236,232,220),4,3,.02,3,False,.0); planks('parquet',(166,118,78),8,3,.10,5)
# tablillas de fachada: cada una hace sombra a la de debajo
H=N//8; v=(yy%H)/H; save('siding',tint((236,232,224),(.70+.30*np.clip(v/.16,0,1))*(1.0-.05*v)*blot(7,.02)),-v*3+(v<.06)*3,1.0)
# tejas planas
R=8;C=6;H=N//R;W=N//C; row=yy//H; sx=(xx+(row%2)*W//2)%N; col=np.minimum(sx//W,C-1); v=(yy%H)/H; u=(sx%W); k=rng.uniform(.84,1.12,(R,C))[row,col]; j=np.clip(np.minimum(u,W-u)/3,0,1); save('shingle',tint((255,255,255),.78*k*(.62+.38*np.clip(v/.18,0,1))*(.6+.4*j)*blot(8,.03)),j*1.5+(1-v)*1.5,1.0)
# ladrillo
R=10;C=5;H=N/R;W=N/C; row=(yy/H).astype(int); sx=(xx+(row%2)*W/2)%N; col=np.minimum((sx/W).astype(int),C-1); u=sx%W; v=yy%H; j=np.clip(np.minimum.reduce([u,W-u,v,H-v])/3.2,0,1); k=rng.uniform(.82,1.12,(R,C))[row,col]; a=tint((172,84,62),k*blot(9,.04)); m=tint((190,172,152),np.ones((N,N))); save('brick',m*(1-j[...,None])+a*j[...,None],j*2.5,1.2)
save('plaster',tint((226,222,212),blot(10,.025))); save('grass',tint((112,138,58),blot(11,.075)*(1+.05*noise(N,2.2,12)))); save('asphalt',tint((74,76,84),blot(13,.05))); save('soil',tint((96,66,46),blot(14,.10)),noise(N,2.6,15)*1.2,.8); save('carpet',tint((168,84,70),blot(16,.03)))
c=N//2; e=np.minimum.reduce([xx%c,c-xx%c,yy%c,c-yy%c]).astype(float); j=np.clip(e/3.5,0,1); k=np.array([[1,.95],[.96,1.03]])[yy//c,xx//c]; save('paving',tint((186,180,168),k*(.66+.34*j)*blot(17,.03)),j*2,1.0)
# hojas: pocas, grandes y casi planas
def cluster(name,L,W,c0,c1,seed,tw=6):
    r=np.random.default_rng(seed); S=1024; im=Image.new('RGBA',(S,S),(0,0,0,0)); d=ImageDraw.Draw(im); it=[]
    for k in range(tw):
        a=-math.pi/2+(k-(tw-1)/2)*.42; l=S*(.72 if abs(k-(tw-1)/2)<2 else .55)
        for t in np.linspace(.25,1,6):
            p=(S/2+math.cos(a)*l*t,S*.95+math.sin(a)*l*t); it+=[(p,a+s*r.uniform(.4,1.0)) for s in(-1,1)]+([(p,a)] if t>.99 else [])
    r.shuffle(it)
    for (x,y),a in it:
        t=r.random(); c=np.array(c0)*(1-t)+np.array(c1)*t; l=L*r.uniform(.8,1.15); w=W*r.uniform(.85,1.1); P=[];Q=[];Mx=[]
        for i in range(13): q=i/12; rr=w*math.sin(math.pi*q**.85); px,py=x+math.cos(a)*l*q,y+math.sin(a)*l*q; P.append((px-math.sin(a)*rr,py+math.cos(a)*rr)); Q.append((px+math.sin(a)*rr,py-math.cos(a)*rr)); Mx.append((px,py))
        d.polygon(P+Mx[::-1],fill=tuple(int(min(255,z*1.07)) for z in c)+(255,)); d.polygon(Q+Mx[::-1],fill=tuple(int(z*.92) for z in c)+(255,))
    a=np.asarray(im).copy(); m=a[...,3]>0; f=a[...,:3].reshape(-1,3); lab=cv2.distanceTransformWithLabels((~m).astype('uint8'),cv2.DIST_L2,3,labelType=cv2.DIST_LABEL_PIXEL)[1]; ix=np.zeros(lab.max()+1,int); ix[lab[m]]=np.flatnonzero(m); a[...,:3]=f[ix[lab]]; Image.fromarray(a).resize((512,512),Image.LANCZOS).save(f'tt/{name}.png')
cluster('leaf_lemon',230,64,(58,104,44),(92,140,58),1); cluster('leaf_tree',200,82,(84,112,46),(126,146,60),2); cluster('leaf_hedge',170,62,(58,92,44),(86,120,54),3)
S=512; im=Image.new('RGBA',(S,S),(120,144,62,0)); d=ImageDraw.Draw(im); r=np.random.default_rng(9)
for i in range(11):
    x=60+i*39; tip=x+(x-S/2)*.35+r.uniform(-20,20); h=r.uniform(.5,.95)*S; w=17; L=[(x-w*(1-t),S-h*t) if 0 else (x+(tip-x)*t*t-w*(1-t),S-h*t) for t in np.linspace(0,1,8)]; Rr=[(x+(tip-x)*t*t+w*(1-t),S-h*t) for t in np.linspace(0,1,8)]; k=r.uniform(.9,1.12); d.polygon(L+Rr[::-1],fill=(int(120*k),int(146*k),int(62*k),255))
im.resize((256,256),Image.LANCZOS).save('tt/grass_blades.png')
