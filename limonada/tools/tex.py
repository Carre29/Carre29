import numpy as np, cv2, math
from PIL import Image, ImageDraw, ImageFilter
rng=np.random.default_rng(5); N=1024
def noise(n,beta,seed=0,sx=1,sy=1):
    r=np.random.default_rng(seed); f=np.fft.fft2(r.normal(size=(n,n))); fx=np.fft.fftfreq(n)*n
    k=np.sqrt((fx[None,:]*sx)**2+(fx[:,None]*sy)**2); k[0,0]=1; x=np.fft.ifft2(f/k**(beta/2)).real; x-=x.mean(); return x/x.std()
def lerp(a,b,t): t=np.clip(t,0,1)[...,None]; return np.array(a)*(1-t)+np.array(b)*t
def save(n,rgb,h,strength,rough):
    Image.fromarray(np.clip(rgb,0,255).astype('uint8')).save(f'texs/{n}_col.webp',quality=88)
    gx=(np.roll(h,-1,1)-np.roll(h,1,1))*strength; gy=(np.roll(h,-1,0)-np.roll(h,1,0))*strength; v=np.stack([-gx,gy,np.ones_like(h)],-1); v/=np.linalg.norm(v,axis=-1,keepdims=True)
    Image.fromarray(((v*.5+.5)*255).astype('uint8')).save(f'texs/{n}_nrm.webp',quality=90)
    o=np.zeros(h.shape+(3,),'uint8'); o[...,0]=255; o[...,1]=np.clip(rough*255 if np.ndim(rough) else np.full(h.shape,rough*255),0,255); Image.fromarray(o).save(f'texs/{n}_orm.webp',quality=80)
# césped
im=Image.new('RGB',(N,N),(58,72,30)); d=ImageDraw.Draw(im); hh=np.zeros((N,N),'float32')
for i in range(26000):
    x,y=rng.uniform(0,N,2); a=rng.uniform(0,2*math.pi); l=rng.uniform(10,30); t=i/26000; c=np.array([66,88,30])*(1-t)+np.array([118,138,62])*t; c=c*rng.uniform(.8,1.15)+(np.array([40,22,6]) if rng.random()<.1 else 0)
    for ox in (-N,0,N):
        for oy in (-N,0,N):
            if -40<x+ox<N+40 and -40<y+oy<N+40: d.line([x+ox,y+oy,x+ox+math.cos(a)*l,y+oy+math.sin(a)*l],fill=tuple(int(q) for q in np.clip(c,0,255)),width=2 if rng.random()<.6 else 3)
g=np.asarray(im).astype(float); g*=(1+.07*noise(N,3,1))[...,None]; save('grass',g,cv2.GaussianBlur(g.mean(-1).astype('float32'),(0,0),1),.02,.95)
# tierra
h=noise(N,2.2,2)+.5*noise(N,1.2,3); cl=noise(N,1.6,4); save('soil',lerp((52,36,25),(104,76,54),(h*.22+.5))*(1+.06*cl)[...,None],h,.55,.97)
# asfalto
h=noise(N,.6,5); big=noise(N,3,6); a=(h*.10+.5); cr=np.abs(noise(N,2.6,7)); crack=np.clip(1-cr*60,0,1)*(noise(N,3,8)>.9)
save('asphalt',lerp((62,62,64),(112,111,109),a+big*.05)*(1-.45*crack)[...,None],h-3*crack,.25,.88)
# baldosas de acera 4x4 (2 m)
yy,xx=np.mgrid[0:N,0:N]; c=N//4; e=np.minimum.reduce([xx%c,c-xx%c,yy%c,c-yy%c]).astype(float); j=np.clip(e/5,0,1); tone=rng.uniform(-9,9,(4,4))[yy//c,xx//c]
b=noise(N,1.4,9); st=noise(N,2.8,10); rgb=lerp((78,74,68),(166,161,151),j)+(tone+b*5+st*5)[...,None]; save('paving',rgb,cv2.GaussianBlur((j*3+b*.12).astype('float32'),(0,0),1.2),1.2,.85)
# tejas curvas
rows,cols=8,8; H=N//rows; Wd=N//cols; u=(xx%Wd)/Wd; v=(yy%H)/H; prof=np.abs(np.sin(u*math.pi))**.7; h=prof*2.2+v*1.6
tv=rng.uniform(.80,1.14,(rows,cols))[yy//H,xx//Wd]; col=np.array([172,92,62])*(tv*(.55+.45*prof)*(.72+.28*np.clip((v)*6,0,1))*(1+.05*noise(N,1.8,11)))[...,None]
save('rooftile',col,cv2.GaussianBlur(h.astype('float32'),(0,0),1.5),.9,.8)
# metal/plástico neutro para carrocería no hace falta
def leaf(d,x,y,a,l,w,c):
    p=[];q=[]
    for i in range(13):
        t=i/12; r=w*math.sin(math.pi*t**.8)*(1-.15*t); px,py=x+math.cos(a)*l*t,y+math.sin(a)*l*t; nx,ny=-math.sin(a),math.cos(a); p.append((px+nx*r,py+ny*r)); q.append((px-nx*r,py-ny*r))
    s=lambda k:tuple(int(max(0,min(255,z*k))) for z in c)+(255,)
    mid=[(x+math.cos(a)*l*i/12,y+math.sin(a)*l*i/12) for i in range(13)]
    d.polygon(p+mid[::-1],fill=s(1.10)); d.polygon(q+mid[::-1],fill=s(.86)); d.line(mid,fill=s(1.45),width=3)
def cluster(name,n,L,W,c0,c1,bark,seed):
    r=np.random.default_rng(seed); S=1024; im=Image.new('RGBA',(S,S),tuple(c0)+(0,)); d=ImageDraw.Draw(im)
    tw=[]
    for k in range(7):
        a=-math.pi/2+(k-3)*.36+r.normal(0,.08); l=S*r.uniform(.62,.86) if abs(k-3)<3 else S*.55; pts=[(S/2+math.cos(a+.1*t)*l*t,S*.97+math.sin(a+.1*t)*l*t) for t in np.linspace(0,1,9)]; d.line(pts,fill=tuple(bark)+(255,),width=7); tw.append((pts,a))
    items=[(pts[i],a,s) for pts,a in tw for i in range(2,9) for s in (-1,1)]*max(1,n//98); r.shuffle(items)
    for (x,y),a,s in items[:n]:
        t=r.random(); c=np.array(c0)*(1-t)+np.array(c1)*t; leaf(d,x,y,a+s*r.uniform(.35,1.1),L*r.uniform(.75,1.15),W*r.uniform(.8,1.15),c)
    a=np.asarray(im).copy(); m=a[...,3]>0; f=a[...,:3].copy()
    lab=cv2.distanceTransformWithLabels((~m).astype('uint8'),cv2.DIST_L2,3,labelType=cv2.DIST_LABEL_PIXEL)[1]; ix=np.zeros(lab.max()+1,int); ix[lab[m]]=np.flatnonzero(m); f=f.reshape(-1,3)[ix[lab]]  # color bajo la transparencia
    a[...,:3]=f; Image.fromarray(a).resize((512,512),Image.LANCZOS).save(f'texs/{name}.png')
cluster('leaf_lemon',98,190,46,(38,72,24),(92,130,44),(88,70,46),1)
cluster('leaf_tree',196,120,44,(50,78,30),(112,136,58),(84,66,48),2)
cluster('leaf_hedge',196,84,34,(34,62,26),(78,108,44),(70,58,40),3)
# mata de césped
S=512; im=Image.new('RGBA',(S,S),(90,112,46,0)); d=ImageDraw.Draw(im); r=np.random.default_rng(9)
for i in range(26):
    x=r.uniform(60,S-60); tip=x+r.uniform(-70,70); hgt=r.uniform(.45,.97)*S; w=r.uniform(7,12); L=[];R=[]
    for t in np.linspace(0,1,8): px=x+(tip-x)*t*t; L.append((px-w*(1-t),S-hgt*t)); R.append((px+w*(1-t),S-hgt*t))
    k=r.uniform(.8,1.2); d.polygon(L+R[::-1],fill=(int(96*k),int(122*k),int(50*k),255))
im.resize((256,256),Image.LANCZOS).save('texs/grass_blades.png')
