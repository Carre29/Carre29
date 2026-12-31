"""Personas de estilo caricatura, hechas desde cero. Colores en los vértices, un solo material.
Uso: OUT=carpeta python3 toon.py nombre ..."""
import bpy, math, os, sys, numpy as np
from mathutils import Vector, Matrix
OUT=os.environ.get('OUT','toon'); WHO=''
SK={'claro':'f0b98d','medio':'d9935f','oscuro':'7a4a30','moreno':'a8673f'}
# piel, pelo(color), peinado, camiseta, manga(corta/larga), pantalón, zapatos, extras
P={
 'ana':  dict(skin='claro',hair='a8551f',style='coleta',shirt='e0a526',sleeve=0,pants='3d5a80',shoes='f2f2ee',sex=1,brow=.1),
 'marta':dict(skin='claro',hair='3a2418',style='melena',shirt='4f8f78',sleeve=0,pants='6b4f7d',shoes='3a3a40',sex=1,glasses=1),
 'lucia':dict(skin='oscuro',hair='1d1512',style='afro',shirt='d6483a',sleeve=0,pants='e8dcc0',shoes='c23b3b',sex=1),
 'mei':  dict(skin='claro',hair='17151a',style='flequillo',shirt='8a3b5c',sleeve=0,pants='8a3b5c',shoes='2c2c30',sex=1,skirt=1),
 'paco': dict(skin='medio',hair='2a1c14',style='corto',shirt='5a7d3a',sleeve=0,pants='4a4038',shoes='6b3f22',belly=.55,stache=1),
 'luis': dict(skin='claro',hair='c98a3a',style='despeinado',shirt='ece6d8',sleeve=0,pants='35507a',shoes='d8483a',tall=1.03),
 'omar': dict(skin='oscuro',hair='17110f',style='rapado',shirt='3f78b5',sleeve=1,pants='2f3038',shoes='f0efe8',tall=1.05,beard=1),
 'kenji':dict(skin='claro',hair='1b1a20',style='despeinado',shirt='e8743b',sleeve=1,pants='44505c',shoes='2a2a2e',glasses=1),
 'jordi':dict(skin='medio',hair='d8d6d0',style='calvo',shirt='9c4a3c',sleeve=1,pants='6b6350',shoes='4a3020',belly=.35,stache=1,tall=.96),
 'jugador':dict(skin='claro',hair='7a4a24',style='despeinado',shirt='3f78b5',sleeve=1,pants='35507a',shoes='d8483a'),
 'abuelo':dict(skin='medio',hair='f2efe8',style='despeinado',shirt='f2b632',sleeve=0,pants='4f8f78',shoes='c98a3a',belly=.4,stache=1,beard=1,sun=1,tall=.95),
 'padre':dict(skin='medio',hair='4a3a30',style='entradas',shirt='4a6fa0',sleeve=1,pants='4a4038',shoes='5a3a22',belly=.6,stache=1,angry=1),
 'madre':dict(skin='claro',hair='a5432a',style='melena',shirt='b8567a',sleeve=1,pants='3c3f58',shoes='3a2a2a',sex=1,glasses=1),
 'raro1':dict(skin='moreno',hair='1a1614',style='capucha',shirt='3d4a5c',sleeve=1,pants='2b2d36',shoes='e8e4da',beard=1,sun=1),
 'raro2':dict(skin='claro',hair='6a3d8a',style='capucha',shirt='5a3f6e',sleeve=1,pants='30323c',shoes='1d1e24',sex=1,sun=1),
 'poli': dict(skin='claro',hair='3a2a1e',style='gorra',shirt='2f5080',sleeve=0,pants='1f2a44',shoes='121318',stache=1,belly=.45,badge=1),
 'ladron':dict(skin='claro',hair='22242b',style='gorro',shirt='22242b',sleeve=1,stripes='d8d5cc',pants='22242b',shoes='17181c',mask=1,angry=1),
}
KEEP=['root','spine04','spine02','neck01','head']+[b+s for s in('.L','.R') for b in('clavicle','shoulder01','upperarm01','lowerarm01','lowerarm02','wrist','upperleg01','lowerleg01','foot')]
PAR={'spine04':'root','spine02':'spine04','neck01':'spine02','head':'neck01','clavicle':'spine02','shoulder01':'clavicle','upperarm01':'shoulder01','lowerarm01':'upperarm01','lowerarm02':'lowerarm01','wrist':'lowerarm02','upperleg01':'root','lowerleg01':'upperleg01','foot':'lowerleg01'}
J={'root':((0,0,.90),(0,0,.98)),'spine04':((0,0,.98),(0,0,1.14)),'spine02':((0,0,1.14),(0,0,1.36)),'neck01':((0,0,1.42),(0,0,1.50)),'head':((0,0,1.50),(0,0,1.90)),
 'clavicle':((.03,0,1.37),(.10,0,1.38)),'shoulder01':((.10,0,1.38),(.185,0,1.36)),'upperarm01':((.185,0,1.36),(.225,0,1.11)),'lowerarm01':((.225,0,1.11),(.240,0,.99)),'lowerarm02':((.240,0,.99),(.252,0,.87)),'wrist':((.252,0,.87),(.262,0,.78)),
 'upperleg01':((.088,0,.88),(.095,0,.48)),'lowerleg01':((.095,0,.48),(.10,.01,.10)),'foot':((.10,.01,.10),(.10,-.15,.035))}
def lin(h,k=1.0):
    c=[int(h[i:i+2],16)/255 for i in(0,2,4)]; return tuple(min(1,((x/12.92) if x<=.04045 else ((x+.055)/1.055)**2.4)*k) for x in c)
class M:
    def __init__(s): s.v=[];s.f=[];s.c=[];s.w=[]
    def add(s,v,f,c,w):
        k=len(s.v); s.v+=[tuple(p) for p in v]; s.f+=[tuple(i+k for i in q) for q in f]; s.c+=(c if isinstance(c,list) else [c]*len(v)); s.w+=(w if isinstance(w,list) else [w]*len(v))
    def loft(s,rings,col,n=16,caps=(1,1)):  # (centro, rx, ry, pesos[, color])
        v=[];f=[];c=[];w=[]
        for r in rings:
            for i in range(n):
                a=2*math.pi*i/n; v.append((r[0][0]+r[1]*math.cos(a),r[0][1]+r[2]*math.sin(a),r[0][2])); c.append(r[4] if len(r)>4 else col); w.append(r[3])
        up=rings[-1][0][2]>rings[0][0][2]
        for j in range(len(rings)-1):
            for i in range(n): q=(j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i); f.append(q if up else q[::-1])
        a=tuple(range(n)); b=tuple((len(rings)-1)*n+i for i in range(n))
        if caps[0]: f.append(a[::-1] if up else a)
        if caps[1]: f.append(b if up else b[::-1])
        s.add(v,f,c,w)
    def ball(s,p,r,col,w,n=16,m=10,rot=None,lo=-1.0,shade=None):
        v=[];f=[]; R=rot or Matrix.Identity(3); a0=math.asin(max(-1,lo))
        for j in range(m+1):
            t=a0+(math.pi/2-a0)*j/m
            for i in range(n): a=2*math.pi*i/n; q=R@Vector((r[0]*math.cos(t)*math.cos(a),r[1]*math.cos(t)*math.sin(a),r[2]*math.sin(t))); v.append((p[0]+q.x,p[1]+q.y,p[2]+q.z))
        for j in range(m):
            for i in range(n): f.append((j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i))
        s.add(v,f,col,w)
    def tube(s,pts,r,col,w,n=8):
        pts=[Vector(p) for p in pts]; v=[];f=[];a=None
        for i,p in enumerate(pts):
            t=(pts[min(i+1,len(pts)-1)]-pts[max(i-1,0)]).normalized(); a=t.orthogonal().normalized() if a is None else (a-t*a.dot(t)).normalized(); b=t.cross(a); rr=r[i] if isinstance(r,list) else r
            v+=[p+(a*math.cos(2*math.pi*k/n)+b*math.sin(2*math.pi*k/n))*rr for k in range(n)]
        for i in range(len(pts)-1): f+=[(i*n+k,i*n+(k+1)%n,(i+1)*n+(k+1)%n,(i+1)*n+k) for k in range(n)]
        f+=[tuple(range(n))[::-1],tuple((len(pts)-1)*n+k for k in range(n))]; s.add(v,f,col,w)
def mixw(z,stops):  # stops [(z,hueso)] de menor a mayor
    if z<=stops[0][0]: return {stops[0][1]:1}
    for (a,p),(b,q) in zip(stops,stops[1:]):
        if z<=b: t=(z-a)/(b-a); t=t*t*(3-2*t); return {p:1-t,q:t} if p!=q else {p:1}
    return {stops[-1][1]:1}
def interp(z,T): return float(np.interp(z,[a for a,_ in T],[b for _,b in T]))
SPINE=[(.90,'root'),(1.02,'spine04'),(1.12,'spine04'),(1.22,'spine02'),(1.40,'spine02'),(1.47,'neck01')]
def person(d,mood=''):
    if mood: d=dict(d); d['mood']=mood
    MD=d.get('mood','')
    m=M(); sk=lin(SK[d['skin']]); skd=lin(SK[d['skin']],.72); sh=lin(d['shirt']); pa=lin(d['pants']); so=lin(d['shoes']); ha=lin(d['hair']); fem=d.get('sex',0); be=d.get('belly',0)
    # torso
    X=[(.82,.184),(.90,.176),(.98,.158),(1.06,.146),(1.18,.156),(1.30,.178),(1.355,.176),(1.395,.140),(1.42,.100),(1.445,.070)]; Y=[(.82,.124),(.90,.120),(.98,.108),(1.05,.100),(1.18,.110),(1.30,.112),(1.37,.100),(1.41,.080),(1.445,.062)]
    if fem: X=[(.82,.186),(.90,.178),(.98,.150),(1.06,.127),(1.18,.140),(1.30,.160),(1.355,.158),(1.395,.126),(1.42,.090),(1.445,.064)]
    R=[]
    for z in np.linspace(.82,1.445,38):
        bl=be*math.exp(-((z-1.02)/.13)**2); bu=.022*fem*math.exp(-((z-1.24)/.055)**2); shade=.80+.20*min(1,(z-.84)/.35); c=lin(d['shirt'],shade)
        if d.get('stripes') and int((z-.84)/.045)%2: c=lin(d['stripes'],shade)
        R.append(((0,-.05*bl-bu,z),interp(z,X)+.05*bl,interp(z,Y)+.055*bl+bu,mixw(z,SPINE),c))
    m.loft(R,sh,24,(1,0)); m.loft([((0,-.002,z),.074,.066,mixw(z,SPINE),lin(d['shirt'],.7)) for z in(1.425,1.45,1.458)],sh,20,(0,0))
    m.loft([((0,0,z),.048,.048,mixw(z,[(1.40,'spine02'),(1.46,'neck01'),(1.53,'head')])) for z in np.linspace(1.40,1.56,8)],skd,16)
    for s,sg in(('.L',1),('.R',-1)):
        A=lambda n,k=0:Vector((J[n][k][0]*sg,J[n][k][1],J[n][k][2]))
        # pierna
        hip,kn,an=A('upperleg01'),A('lowerleg01'),A('foot'); L=[]
        for z in np.linspace(.90,.085,26):
            p=hip.lerp(kn,(.88-z)/.40) if z>.48 else kn.lerp(an,(.48-z)/.38); r=interp(z,[(.08,.058),(.12,.056),(.30,.056),(.48,.060),(.70,.074),(.82,.082),(.90,.070)]); w=mixw(z,[(.42,'lowerleg01'+s),(.54,'upperleg01'+s),(.80,'upperleg01'+s),(.96,'root')])
            if d.get('skirt'): L.append((p,r*.62,r*.62,w,lin(SK[d['skin']],.9)))
            else: L.append((p,r,r*1.04,w,lin(d['pants'],.72+.28*min(1,z/.6))))
        m.loft(L,pa,14)
        m.ball((an.x,-.055,.050),(.052,.120,.050),so,{'foot'+s:1}); m.loft([((an.x,-.055,z),.054,.122,{'foot'+s:1}) for z in(.002,.022)],lin('e8e4da' if d['shoes']!='f2f2ee' else 'b8b4aa'),18)
        # brazo
        sh_,el,wr=A('upperarm01'),A('lowerarm01'),A('wrist')
        def arm(z): return sh_.lerp(el,(1.36-z)/.25) if z>1.11 else el.lerp(wr,(1.11-z)/.24)
        aw=lambda z:mixw(z,[(.84,'wrist'+s),(.90,'lowerarm02'+s),(.99,'lowerarm02'+s),(1.04,'lowerarm01'+s),(1.07,'lowerarm01'+s),(1.15,'upperarm01'+s),(1.30,'upperarm01'+s),(1.40,'shoulder01'+s)])
        m.loft([(arm(z),interp(z,[(.86,.027),(1.0,.034),(1.11,.034),(1.30,.042)]),interp(z,[(.86,.024),(1.0,.034),(1.11,.034),(1.30,.042)]),aw(z)) for z in np.linspace(.855,1.33,20)],sk,12)
        end=.885 if d['sleeve'] else 1.17; S=[]
        for z in np.linspace(end,1.36,22):
            c=lin(d['shirt'],.86+.14*(z-.88)/.48)
            if d.get('stripes') and int((z-.84)/.045)%2: c=lin(d['stripes'],.9)
            S.append((arm(z),interp(z,[(.88,.036),(1.11,.043),(1.18,.052 if not d['sleeve'] else .046),(1.32,.056),(1.36,.050)]),interp(z,[(.88,.036),(1.11,.043),(1.18,.054 if not d['sleeve'] else .046),(1.32,.060),(1.36,.054)]),aw(z),c))
        m.loft(S,sh,14); m.ball((sh_.x-.022*sg,0,1.338),(.056,.060,.052),sh,{'shoulder01'+s:.5,'upperarm01'+s:.5})
        h=A('wrist',1); W={'wrist'+s:1}; m.ball((wr.x+.004*sg,-.002,.835),(.022,.036,.042),sk,W)
        for i in range(4): y=-.027+i*.018; m.tube([(wr.x+.006*sg,y,.810),(wr.x+.007*sg,y*1.05,.780-.006*(i in(1,2))),(wr.x-.002*sg,y*1.05,.752-.008*(i in(1,2)))],[.0115,.0110,.0085],sk,W)
        m.tube([(wr.x,-.030,.840),(wr.x-.004*sg,-.050,.815),(wr.x-.008*sg,-.054,.790)],[.013,.0125,.009],sk,W)
    m.loft([((0,0,z),.152 if fem else .150,.104,mixw(z,SPINE),lin(d['pants'],.95)) for z in np.linspace(.80,.93,6)],pa,24)
    if d.get('skirt'): m.loft([((0,0,z),interp(z,[(.46,.235),(.94,.145)]),interp(z,[(.46,.20),(.94,.105)]),mixw(z,[(.5,'upperleg01.L')]) if False else {'root':interp(z,[(.46,.4),(.9,1)]),'upperleg01.L':interp(z,[(.46,.3),(.9,0)]),'upperleg01.R':interp(z,[(.46,.3),(.9,0)])},lin(d['pants'],.75+.3*(z-.46))) for z in np.linspace(.46,.94,12)],pa,26)
    elif not fem or d['shirt']!=d['pants']: m.loft([((0,0,z),.164 if fem else .1575,.1105,mixw(z,SPINE)) for z in(.865,.895)],lin('3a2a1e'),24) if False else None
    # cabeza
    H={'head':1}; HZ=[(0,.0),(.03,.055),(.10,.088),(.22,.108),(.40,.122),(.60,.126),(.78,.116),(.90,.086),(.97,.046),(1,.004)]
    z0,hh=1.485,.375; hr=lambda t:interp(t,HZ)*(.95 if fem else 1.0); hy=lambda t:hr(t)*.98
    G=[];cy=lambda t:-.018*math.exp(-((t-.12)/.18)**2)
    for t in np.linspace(0,1,30): G.append(((0,cy(t),z0+hh*t),max(.002,hr(t)),max(.002,hy(t)),H,lin(SK[d['skin']],.80+.20*min(1,t/.3))))
    m.loft(G,sk,28)
    ez=z0+hh*.50; front=lambda x,t: cy(t)-hy(t)*math.sqrt(max(0,1-(x/hr(t))**2))
    for sg in(-1,1):
        x=.049*sg; y=front(x,.50)
        m.ball((x,y+.010,ez),(.036,.024,.041),lin('f7f5ee'),H); m.ball((x-.004*sg,y-.0095,ez-.002),(.0165,.0065,.0185),lin('4a2f1c' if d['skin']!='claro' else '3f6a7a'),H,12,8); m.ball((x-.004*sg,y-.0145,ez-.002),(.0095,.004,.0105),lin('0b0b0d'),H,10,6); m.ball((x-.009*sg+.004,y-.0175,ez+.006),(.0032,.002,.0032),lin('ffffff'),H,8,6)
        lid=.24 if fem else .40; lid=.50 if d.get('angry') else lid
        if MD=='angry': lid=.56
        if MD=='happy': lid=.20
        m.ball((x,y+.010,ez),(.0385,.0265,.0435),skd,H,16,8,Matrix.Rotation(math.radians((26 if MD=='angry' else -10 if MD=='happy' else 14 if d.get('angry') else -5.6)*sg),3,'Y')@Matrix.Rotation(math.radians(-8),3,'X'),1-2*(.5*lid+.0)-.0 if False else .62-lid)
        by=front(x,.66)-.008; tilt=-.024 if MD=='angry' else .010 if MD=='happy' else (-.012 if d.get('angry') else .004); by_up=-.010 if MD=='angry' else .012 if MD=='happy' else 0
        m.tube([(x-.032*sg,by-.002,ez+.056+tilt+by_up),(x,by-.004,ez+.062+by_up),(x+.032*sg,by+.010,ez+.052-tilt+by_up)],[.0065 if fem else .009,.0075 if fem else .0115,.005],ha if d['style'] not in('gorro',) else lin('2a1c14'),H)
        m.ball((hr(.42)*.98*sg,.012,ez-.018),(.016,.028,.038),sk,H,12,8); m.ball((hr(.42)*1.05*sg,.004,ez-.018),(.009,.015,.022),skd,H,10,6)
        if fem: m.tube([(x+.024*sg,y-.012,ez+.030),(x+.040*sg,y-.006,ez+.036)],[.004,.0015],lin('17110f'),H,6)
        if d.get('glasses'): m.tube([(x+.046*math.cos(a),y-.024,ez+.046*math.sin(a)) for a in np.linspace(0,2*math.pi,20)],.0042,lin('23252c'),H,6); m.tube([(x+.046*sg,y-.022,ez+.006),(hr(.5)*1.02*sg,.01,ez+.006)],.0038,lin('23252c'),H,6)
        if d.get('mask'): pass
    if d.get('glasses'): m.tube([(-.008,front(0,.5)-.018,ez+.008),(.008,front(0,.5)-.018,ez+.008)],.004,lin('23252c'),H,6)
    ny=front(0,.36); m.ball((0,ny-.010,z0+hh*.37),(.019,.024,.024) if not fem else (.014,.018,.018),lin(SK[d['skin']],.92),H,14,10)
    mz=z0+hh*(.185); my=front(0,.19); curve=-.022 if MD=='angry' else .026 if MD=='happy' else -.006 if d.get('angry') else .010; wide=1.25 if MD=='happy' else 1.0; mz-=.010 if MD=='happy' else -.006 if MD=='angry' else 0
    m.tube([(x_*wide,front(x_*wide,.19)-.001,mz+curve*(x_/.034)**2) for x_ in np.linspace(-.034,.034,9)],[.0015]+[.0042*(1.5 if MD=='happy' else 1)]*7+[.0015],lin('b04a50') if fem else lin(SK[d['skin']],.38),H,6)
    if d.get('stache'):
        for sg in(-1,1): m.tube([(0,ny-.014,z0+hh*.275),(.022*sg,front(.022,.26)-.009,z0+hh*.265),(.046*sg,front(.046,.22)-.003,z0+hh*.215)],[.011,.012,.004],ha,H)
    st=d['style']
    def shell(lo,thick,col=ha,n=44,rows=20,locks=0,tmax=1.0,ext=0):
        """Pelo: capa sobre la cabeza desde la altura lo(ángulo) hasta arriba. Ángulo 0 = cara."""
        v=[];f=[];cc=[]
        for i in range(n):
            a=2*math.pi*i/n; g=abs((a+math.pi)%(2*math.pi)-math.pi); l=lo(g)
            for k in range(rows+1):
                t=l+(tmax-l)*k/rows; tt=max(t,.30) if ext else max(0,t); r=max(.003,hr(min(1,tt))); th=thick(g,t)*(min(1,k/2.0)*.75+.25)+.005*locks*math.sin(a*11+t*5)*(1-t)
                rr=r+th; top=max(0,t-.9)*thick(g,1)*9; v.append((math.sin(a)*rr*(1 if t<.985 else .2),-math.cos(a)*rr*.99*(1 if t<.985 else .2)+(cy(t) if not ext else 0)+.004,z0+hh*t+top*.9)); cc.append(tuple(x*(.78+.3*max(0,min(1,t))) for x in col))
        for i in range(n):
            for k in range(rows): a_,b_=i*(rows+1)+k,((i+1)%n)*(rows+1)+k; f.append((a_,b_,b_+1,a_+1))
            f.append((i*(rows+1),i*(rows+1),((i+1)%n)*(rows+1)))if False else None
        f=[q for q in f if q]; f.append(tuple(i*(rows+1)+rows for i in range(n)))
        s0=len(v)  # borde inferior hacia dentro
        for i in range(n): a=2*math.pi*i/n; g=abs((a+math.pi)%(2*math.pi)-math.pi); t=lo(g); r=hr(max(.30 if ext else 0,min(1,t)))*.97; v.append((math.sin(a)*r,-math.cos(a)*r,z0+hh*t+.004)); cc.append(tuple(x*.5 for x in col))
        for i in range(n): f.append((s0+i,s0+(i+1)%n,((i+1)%n)*(rows+1),i*(rows+1)))
        m.add(v,f,cc,H)
    ss=lambda x,a,b:(lambda q:q*q*(3-2*q))(min(1,max(0,(x-a)/(b-a))))
    if st=='corto': shell(lambda g:.76-.36*ss(g,.75,1.25)-.16*ss(g,1.6,2.3),lambda g,t:.012+.012*ss(t,.6,1))
    elif st=='rapado': shell(lambda g:.78-.34*ss(g,.8,1.2)-.14*ss(g,1.6,2.3),lambda g,t:.006)
    elif st=='entradas': shell(lambda g:.93-.10*math.exp(-(g/.25)**2)-.48*ss(g,.7,1.35)-.12*ss(g,1.6,2.3),lambda g,t:.011)
    elif st=='calvo': shell(lambda g:1.0 if False else .97-.50*ss(g,.95,1.4)-.12*ss(g,1.6,2.3),lambda g,t:.013 if t<.72 else -.012)
    elif st=='despeinado':
        shell(lambda g:.76-.32*ss(g,.75,1.2)-.18*ss(g,1.6,2.3),lambda g,t:.016+.012*ss(t,.6,1),locks=1); rg=np.random.default_rng(3)
        for i in range(17): a=rg.uniform(0,2*math.pi); u=rg.uniform(0,.8); p=Vector((math.sin(a)*.095*u,-math.cos(a)*.095*u-.01,z0+hh*(1.0-.14*u*u))); m.tube([p,p+Vector((math.sin(a)*.025,-math.cos(a)*.025-.012,.026)),p+Vector((math.sin(a)*.045,-math.cos(a)*.045-.030,.034))],[.024,.017,.003],tuple(x*1.05 for x in ha),H,8)
    elif st=='coleta':
        shell(lambda g:.80-.42*ss(g,.7,1.25)-.12*ss(g,1.6,2.3),lambda g,t:.014,locks=1); m.tube([(0,.105,1.74),(0,.150,1.76),(0,.175,1.70),(0,.165,1.58),(0,.140,1.48)],[.020,.034,.040,.032,.004],ha,H,12); m.tube([(0,.112,1.742),(0,.128,1.750)],.026,lin('d6483a'),H,12)
    elif st=='melena': shell(lambda g:.78-.30*ss(g,.45,.8)-.44*ss(g,.8,1.2),lambda g,t:.020+.018*ss(1-t,.3,.9)*ss(g,.8,1.3),locks=1,ext=1)
    elif st=='flequillo': shell(lambda g:.66-.60*ss(g,.72,1.05),lambda g,t:.020+.014*ss(1-t,.3,.9)*ss(g,.8,1.3),locks=.7,ext=1)
    elif st=='afro':
        shell(lambda g:.78-.34*ss(g,.8,1.2)-.14*ss(g,1.6,2.3),lambda g,t:.02); rg=np.random.default_rng(5)
        for i in range(90):
            q=Vector(rg.normal(size=3)).normalized()
            if q.z<-.25 or (q.y<-.45 and q.z<.45): continue
            m.ball((q.x*.135,q.y*.130+.018,1.765+q.z*.115),(.045,.045,.045),tuple(x*rg.uniform(.8,1.5) for x in ha),H,8,6)
    elif st=='gorro': shell(lambda g:.66-.10*ss(g,.8,1.6),lambda g,t:.018,col=lin('2c303a')); shell(lambda g:.64-.10*ss(g,.8,1.6),lambda g,t:.026,col=lin('3a3f4c'),tmax=.74)
    elif st=='capucha':
        shell(lambda g:.80-.55*ss(g,.62,.95)-.30*ss(g,1.0,1.4),lambda g,t:.030+.012*ss(t,.6,1),col=tuple(x*.9 for x in sh),ext=1); m.loft([((0,.018,z),r,r*.92,mixw(z,SPINE),tuple(x*.8 for x in sh)) for z,r in((1.40,.115),(1.44,.125),(1.48,.112))],sh,20,(0,0))
        for sg in(-1,1): m.tube([(.03*sg,-.105,1.40),(.034*sg,-.128,1.30)],.004,lin('e8e4da'),{'spine02':1},H and 6)
    elif st=='gorra':
        shell(lambda g:.74-.34*ss(g,.8,1.2)-.12*ss(g,1.6,2.3),lambda g,t:.010); shell(lambda g:.72,lambda g,t:.030+.022*ss(t,.75,.95),col=lin('1f2a44'),tmax=.985); m.loft([((0,-.06-.02*k,z0+hh*(.735-.02*k)),.112-.012*k,.085,H) for k in range(3)],lin('101218'),24); m.ball((0,-.150,z0+hh*.84),(.020,.006,.024),lin('e8b83a'),H,10,6)
    if d.get('sun'):
        for sg in(-1,1): m.ball((.047*sg,front(.047,.5)-.016,ez+.002),(.040,.012,.030),lin('0c0d11'),H,16,8)
        m.tube([(-hr(.5)*1.02,.0,ez+.012),(-.085,front(.08,.5)-.012,ez+.014),(0,front(0,.5)-.022,ez+.014),(.085,front(.08,.5)-.012,ez+.014),(hr(.5)*1.02,.0,ez+.012)],.0045,lin('0c0d11'),H,6)
    if d.get('badge'): m.ball((.075,-.112,1.27),(.020,.008,.024),lin('e8b83a'),{'spine02':1},10,6); m.loft([((0,-.028,z),.182,.158,mixw(z,SPINE)) for z in(.925,.965)],lin('14151a'),24,(0,0))
    if d.get('beard'): 
        v0=len(m.v); shell(lambda g:.02 if g<1.25 else .30,lambda g,t:.009 if g<1.3 else -.02,tmax=.27,rows=8)
    if d.get('mask'): m.loft([((0,cy(t)-.001,z0+hh*t),hr(t)+.004,hy(t)+.004,H) for t in np.linspace(.42,.60,6)],lin('15161a'),30,(0,0))
    k=d.get('tall',1.0); return m,k
def animate(arm, joints):
    sc = bpy.context.scene; sc.render.fps = 30
    pb = arm.pose.bones; rest = {n: arm.data.bones[n].matrix_local.to_3x3() for n in KEEP}
    X, Y, Z = Vector((1,0,0)), Vector((0,1,0)), Vector((0,0,1)); R = lambda a, ax: Matrix.Rotation(math.radians(a), 3, ax)
    def put(n, m, f):
        pb[n].rotation_mode = 'QUATERNION'; q = (rest[n].inverted() @ m @ rest[n]).to_quaternion()
        pb[n].rotation_quaternion = q; pb[n].keyframe_insert('rotation_quaternion', frame=f)
    down, part = {}, {}
    for s in ('L','R'):
        d = joints['lowerarm01.'+s]-joints['upperarm01.'+s]; side = 1 if s == 'L' else -1
        cur = math.degrees(math.atan2(abs(d.x), -d.z)); ang = cur-5; part[s] = [R(side*ang*k, Y) for k in (.10,.30,.60)]; down[s] = part[s][2] @ part[s][1] @ part[s][0]
        f = joints['wrist.'+s]-joints['lowerarm01.'+s]; f = down[s] @ f; down[s+'f'] = math.degrees(math.atan2(abs(f.x), -f.z))
    G = lambda t, c, w: sum(math.exp(-((t-c+k)/w)**2) for k in (-1,0,1))
    def pose(f, legs, arms, elbow, lean=0, twist=0, sway=0, nod=0):
        for s in ('L','R'):
            side = 1 if s == 'L' else -1
            hip, knee, ank = legs[s]
            put('upperleg01.'+s, R(-hip, X), f); put('lowerleg01.'+s, R(knee, X), f); put('foot.'+s, R(-ank, X), f)
            pre = part[s][1] @ part[s][0]
            put('clavicle.'+s, part[s][0], f); put('shoulder01.'+s, part[s][1], f)
            put('upperarm01.'+s, pre.inverted() @ R(-arms[s], X) @ part[s][2] @ pre, f)
            ax = down[s].inverted() @ X
            put('lowerarm01.'+s, Matrix.Rotation(math.radians(-elbow[s]), 3, ax) @ R(side*max(0,down[s+'f']-2), Y), f)
            axis = (joints['wrist.'+s]-joints['lowerarm02.'+s]).normalized()
            for n_ in ('lowerarm02.','wrist.'): put(n_+s, Matrix.Rotation(0.0, 3, axis), f)
        put('root', R(lean*.3, X) @ R(twist*.5, Z) @ R(sway, Y), f)
        for n in ('spine04','spine02'): put(n, R(lean*.35, X) @ R(-twist*.75, Z) @ R(-sway*.5, Y), f)
        put('neck01', R(nod-lean*.6, X) @ R(twist*.5, Z), f)
        # el pie más bajo siempre toca el suelo
        pb['root'].location = (0,0,0); bpy.context.view_layer.update()
        low = min(min(pb['foot.'+s].tail.z-T0['tail'], pb['foot.'+s].head.z-T0['head']) for s in ('L','R'))
        pb['root'].location = rest['root'].inverted() @ Vector((sway*.006, 0, -low)); pb['root'].keyframe_insert('location', frame=f)
    T0 = {'tail': arm.data.bones['foot.L'].tail_local.z, 'head': arm.data.bones['foot.L'].head_local.z}
    arm.animation_data_create()
    def action(n):
        a = bpy.data.actions.new(n); a.use_fake_user = True; arm.animation_data.action = a; return a
    acts = []
    def gait(n, frames, hipA, hipO, kneeSw, armA, elb, lean):
        a = action(n)
        for f in range(frames+1):
            t = f/frames; legs, arms, el = {}, {}, {}
            for s, ph in (('L',0),('R',.5)):
                u = (t+ph) % 1
                legs[s] = (hipA*math.cos(2*math.pi*u)+hipO, 4+12*G(u,.14,.09)+kneeSw*G(u,.72,.13), -12*G(u,.62,.08)+5*G(u,.9,.12)-4*G(u,.05,.05))
                arms[s] = -armA*math.cos(2*math.pi*u)-2; el[s] = elb-armA*.35*math.cos(2*math.pi*u)
            pose(f, legs, arms, el, lean, 6*math.cos(2*math.pi*t), 1.5*math.sin(2*math.pi*t))
        acts.append((a, frames))
    gait('walk', 30, 23, 5, 52, 20, 14, 2)
    gait('sneak', 26, 27, 14, 60, 22, 60, 16)
    a = action('idle')
    for f in range(0, 121, 10):
        t = f/120; sw = 1.6*math.sin(2*math.pi*t); br = math.sin(4*math.pi*t)
        pose(f, {'L': (1,3,-1), 'R': (3,6,-2)}, {'L': 1+br, 'R': 2+br}, {'L': 13+br, 'R': 17-br}, 1+.7*br, 3*math.sin(2*math.pi*t), sw, 1.2*br)
    acts.append((a, 120))
    gait('run', 18, 38, 14, 78, 38, 78, 12)
    S=lambda t: math.sin(2*math.pi*t)
    def still(n, frames, fn, step=4):
        a=action(n)
        for f in range(0,frames+1,step): fn(f, f/frames)
        acts.append((a,frames))
    LG={'L':(1,3,-1),'R':(3,6,-2)}
    still('angry',40,lambda f,t: pose(f,{'L':(1,3,-1),'R':(3+22*max(0,S(3*t)),6+34*max(0,S(3*t)),-2)},{'L':30+10*S(3*t),'R':34-10*S(3*t)},{'L':88+14*S(3*t),'R':92-14*S(3*t)},7,5*S(3*t),0,8),3)
    still('happy',40,lambda f,t: pose(f,LG,{'L':8,'R':126+10*S(2*t)},{'L':16,'R':46+24*S(3*t)},-2,3*S(2*t),1.5*S(2*t),-6),3)
    still('talk',60,lambda f,t: pose(f,LG,{'L':18+8*S(2*t),'R':26+12*S(3*t)},{'L':58+14*S(3*t),'R':66+16*S(2*t+.2)},1,4*S(t),0,3*S(3*t)))
    still('pick',36,lambda f,t: pose(f,LG,{'L':70+24*S(2*t),'R':88+24*S(2*t+.5)},{'L':44+20*S(2*t),'R':40+20*S(2*t+.5)},5,3*S(t),0,-14))
    still('serve',36,lambda f,t: pose(f,LG,{'L':20,'R':32+34*max(0,S(t))},{'L':54,'R':62-36*max(0,S(t))},4+4*max(0,S(t)),-6*max(0,S(t)),0,4))
    # coger algo de la mesa: alarga el brazo derecho, lo agarra y lo trae
    def reach(f,t):
        k=G(t,.42,.24); h=min(1,max(0,(t-.42)/.4)); pose(f,LG,{'L':2,'R':4+58*k+20*h*(1-k)},{'L':14,'R':18+6*k+58*h*(1-.4*k)},2+11*k,-7*k,0,3+8*k)
    still('take',30,reach,2)
    # andar con un vaso en la mano derecha
    a=action('walk_cup')
    for f in range(31):
        t=f/30; legs={}
        for s,ph in (('L',0),('R',.5)):
            u=(t+ph)%1; legs[s]=(23*math.cos(2*math.pi*u)+5,4+12*G(u,.14,.09)+52*G(u,.72,.13),-12*G(u,.62,.08)+5*G(u,.9,.12)-4*G(u,.05,.05))
        pose(f,legs,{'L':-20*math.cos(2*math.pi*t)-2,'R':22+3*S(2*t)},{'L':14,'R':82+3*S(2*t)},2,4*math.cos(2*math.pi*t),1.5*S(t))
    acts.append((a,30))
    # patada: cae de bruces, se queda un momento y se levanta
    a=action('fall'); H0=arm.data.bones['root'].head_local.z
    for f in range(0,73,3):
        d=min(1,(f/12)**1.6) if f<=42 else max(0,1-((f-42)/30)); d=d*d*(3-2*d); up_=d if f<42 else d
        pose(f,{'L':(10+18*d*(f>42),18*(1-abs(2*d-1))*2+8,0),'R':(6,26*(1-abs(2*d-1))+6,0)},{'L':150*d,'R':140*d},{'L':30,'R':38},0,0,0,-18*d)
        put('root',R(86*d,X),f); z=pb['root'].location.copy(); pb['root'].location=rest['root'].inverted()@Vector((0,-.25*d,-(H0-.15)*d)) if d>.02 else z; pb['root'].keyframe_insert('location',frame=f)
    acts.append((a,72))
    if WHO in ('padre','madre'):
        for n, talk in (('sit',0),('sit_talk',1)):
            a = action(n); m = 1 if WHO == 'padre' else .6
            for f in range(0, 91, 6):
                t = f/90; br = math.sin(4*math.pi*t); g = talk*m*(math.sin(2*math.pi*t*3)+.5*math.sin(2*math.pi*t*5))
                pose(f, {'L': (84,82,0), 'R': (84,78,0)}, {'L': 13+br+talk*8+9*g, 'R': 12-br+talk*6-7*g*(1-t%.5)}, {'L': 43+talk*26+16*g, 'R': 42+talk*30-14*g}, -4+.6*br, 3*talk*math.sin(2*math.pi*t), 0, 2+3*g+br)
            acts.append((a, 90))
    arm.animation_data.action = None
    for a, n in acts:
        tr = arm.animation_data.nla_tracks.new(); tr.name = a.name; st = tr.strips.new(a.name, 0, a); st.name = a.name

def build(who):
    if who=='brazo': return arm_model()
    if who=='pierna': return leg_model()
    global WHO; WHO=who; bpy.ops.wm.read_factory_settings(use_empty=True); m,k=person(P[who])
    me=bpy.data.meshes.new(who); me.from_pydata([tuple(c*k for c in p) for p in m.v],[],m.f); me.polygons.foreach_set('use_smooth',[True]*len(me.polygons)); me.update()
    SKM=[(mo,person(P[who],mo)[0]) for mo in('happy','angry')]
    ca=me.color_attributes.new('Col','FLOAT_COLOR','POINT'); ca.data.foreach_set('color',[x for c in m.c for x in(*c,1.0)]); me.color_attributes.active_color=ca
    mt=bpy.data.materials.new('toon'); mt.use_nodes=True; b=mt.node_tree.nodes['Principled BSDF']; b.inputs['Roughness'].default_value=.7; a=mt.node_tree.nodes.new('ShaderNodeVertexColor'); a.layer_name='Col'; mt.node_tree.links.new(a.outputs[0],b.inputs['Base Color']); mt.use_backface_culling=False; me.materials.append(mt)
    o=bpy.data.objects.new(who,me); bpy.context.collection.objects.link(o)
    o.shape_key_add(name='Basis')
    for mo,mm in SKM:
        assert len(mm.v)==len(m.v); kb=o.shape_key_add(name=mo); kb.data.foreach_set('co',[c*k for p in mm.v for c in p])
    arm=bpy.data.objects.new('Armature',bpy.data.armatures.new('Armature')); bpy.context.collection.objects.link(arm); bpy.context.view_layer.objects.active=arm; bpy.ops.object.mode_set(mode='EDIT'); jp={}
    for n in KEEP:
        base,s=(n.split('.')+[''])[:2]; sg=-1 if s=='R' else 1; x=arm.data.edit_bones.new(n); h,t=J[base]; x.head=(h[0]*sg*k,h[1]*k,h[2]*k); x.tail=(t[0]*sg*k,t[1]*k,t[2]*k); jp[n]=x.head.copy()
        q=PAR.get(base)
        if q: x.parent=arm.data.edit_bones.get(q+'.'+s) or arm.data.edit_bones[q]
    bpy.ops.object.mode_set(mode='OBJECT'); o.parent=arm; md=o.modifiers.new('a','ARMATURE'); md.object=arm
    gs={n:o.vertex_groups.new(name=n) for n in KEEP}
    for i,w in enumerate(m.w):
        for n,x in w.items():
            if x>.01: gs[n].add([i],x,'REPLACE')
    animate(arm,jp); f=f'{OUT}/{who}.glb'
    bpy.ops.export_scene.gltf(filepath=os.path.abspath(f),export_format='GLB',export_animation_mode='NLA_TRACKS',export_yup=True,export_vertex_color='MATERIAL',export_optimize_animation_size=True)
    print('HECHO',who,len(me.polygons),os.path.getsize(f)//1024,'KB')
def flat(m,n):
    bpy.ops.wm.read_factory_settings(use_empty=True); me=bpy.data.meshes.new(n); me.from_pydata(m.v,[],m.f); me.polygons.foreach_set('use_smooth',[True]*len(me.polygons)); me.update()
    ca=me.color_attributes.new('Col','FLOAT_COLOR','POINT'); ca.data.foreach_set('color',[x for c in m.c for x in(*c,1.0)]); me.color_attributes.active_color=ca
    mt=bpy.data.materials.new('toon'); mt.use_nodes=True; b=mt.node_tree.nodes['Principled BSDF']; b.inputs['Roughness'].default_value=.7; a=mt.node_tree.nodes.new('ShaderNodeVertexColor'); a.layer_name='Col'; mt.node_tree.links.new(a.outputs[0],b.inputs['Base Color']); mt.use_backface_culling=False; me.materials.append(mt)
    o=bpy.data.objects.new(n,me); bpy.context.collection.objects.link(o); bpy.ops.export_scene.gltf(filepath=os.path.abspath(f'{OUT}/{n}.glb'),export_format='GLB',export_yup=True,export_vertex_color='MATERIAL'); print('HECHO',n)
def arm_model():
    # brazo derecho en primera persona: apunta hacia +Y de Blender (-Z en Godot), puño cerrado en el origen
    m=M(); sk=lin(SK['claro']); sh=lin('3f78b5'); W={'x':1}
    m.tube([(.20,-1.25,-.32),(.10,-.62,-.16),(.05,-.36,-.09),(.015,-.12,-.025)],[.080,.066,.056,.046],sh,W,16); m.tube([(.017,-.125,-.027),(.012,-.105,-.022)],.050,lin('3f78b5',.75),W,16)
    m.tube([(.014,-.13,-.026),(.004,-.045,-.004)],[.036,.031],sk,W,14); m.ball((0,-.012,0),(.044,.046,.036),sk,W)
    for i in range(4): x=-.030+i*.020; m.tube([(x,.018,.020),(x,.052,.012),(x,.050,-.018),(x,.020,-.030)],[.0125,.0135,.0125,.010],sk,W)
    m.tube([(-.034,-.012,.012),(-.050,.020,.010),(-.036,.044,.002)],[.014,.014,.011],sk,W); flat(m,'brazo')
def leg_model():
    m=M(); W={'x':1}; pa=lin('35507a'); m.tube([(.02,-.85,-.10),(.01,-.40,-.02),(0,-.02,0)],[.098,.082,.066],pa,W,16); m.tube([(0,-.03,0),(0,0,0)],.070,lin('35507a',.7),W,16)
    m.ball((0,.055,.075),(.056,.062,.140),lin('d8483a'),W); m.loft([((0,.112+k,.075),.001,.001,W) for k in(0,.001)],lin('f0efe8'),4) if False else None; m.ball((0,.100,.075),(.058,.024,.143),lin('f0efe8'),W); flat(m,'pierna')
if __name__=='__main__':
    os.makedirs(OUT,exist_ok=True)
    for w in sys.argv[1:] or P: build(w)
