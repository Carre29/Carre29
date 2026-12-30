"""Objetos del juego. Ejes de Blender: z arriba, el frente mira a -Y (= +Z en Godot).
Los materiales cuyo nombre empieza por T_ los sustituye Godot por una textura."""
import bpy, math, os, sys, random, numpy as np
from mathutils import Vector, Matrix
MATS={}
C={'white':(.80,.79,.75,.5,0),'cream':(.78,.70,.55,.6,0),'dark':(.03,.03,.035,.45,0),'metal':(.55,.56,.58,.35,1),'metal_dark':(.09,.09,.10,.4,.8),'rubber':(.02,.02,.02,.9,0),
 'yellow':(.86,.56,.05,.5,0),'red':(.55,.05,.04,.4,0),'green':(.09,.23,.13,.45,0),'blue':(.06,.18,.36,.4,0),'teal':(.10,.32,.33,.45,0),'orange':(.8,.25,.04,.45,0),
 'glass':(.03,.045,.055,.06,0),'chrome':(.8,.8,.82,.12,1),'screen':(.35,.75,.95,.3,0),'lemon':(.93,.68,.04,.42,0),'lemon_in':(.96,.80,.30,.5,0),'juice':(.95,.72,.18,.15,0),
 'clear':(.85,.93,.95,.05,0),'straw':(.75,.10,.09,.5,0),'light':(1,.9,.7,.3,0),'brass':(.65,.45,.15,.3,1),'grey':(.35,.36,.37,.7,0),'violet':(.055,.012,.13,.6,0),'carpaint':(.10,.20,.30,.22,.3),'carpaint2':(.62,.60,.55,.25,.2),'terracotta':(.55,.24,.13,.85,0),'plate':(.85,.85,.82,.4,0),'taillight':(.5,.02,.02,.2,0)}
def mat(n):
    if n in MATS: return MATS[n]
    m=bpy.data.materials.new(n); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']; m.use_backface_culling = not n.startswith('T_leaf')
    if n in C:
        r,g,bl,ro,me=C[n]; b.inputs['Base Color'].default_value=(r,g,bl,1); b.inputs['Roughness'].default_value=ro; b.inputs['Metallic'].default_value=me
        if n in('clear','juice'): b.inputs['Alpha'].default_value=.28 if n=='clear' else .88
        if n in('screen','light','violet'): b.inputs['Emission Color'].default_value=(r,g,bl,1); b.inputs['Emission Strength'].default_value=1.0
    MATS[n]=m; return m
def reset(): bpy.ops.wm.read_factory_settings(use_empty=True); MATS.clear()
def link(me,n,m,smooth=False,bevel=0,seg=2,loc=None,rot=None):
    o=bpy.data.objects.new(n,me); bpy.context.collection.objects.link(o); me.materials.append(mat(m))
    if smooth: me.polygons.foreach_set('use_smooth',[True]*len(me.polygons))
    if loc is not None: o.location=loc
    if rot is not None: o.rotation_euler=[math.radians(a) for a in rot]
    if bevel: b=o.modifiers.new('b','BEVEL'); b.width=bevel; b.segments=seg; b.limit_method='ANGLE'; b.harden_normals=True; me.polygons.foreach_set('use_smooth',[True]*len(me.polygons))
    return o
def mesh(v,f): me=bpy.data.meshes.new('m'); me.from_pydata(v,[],f); me.update(); return me
def box(size,loc,m,bevel=.008,rot=None):
    x,y,z=[a/2 for a in size]; v=[(a*x,b*y,c*z) for a in(-1,1) for b in(-1,1) for c in(-1,1)]
    return link(mesh(v,[(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)]),'box',m,bevel=min(bevel,min(size)*.4),loc=loc,rot=rot)
def lathe(prof,loc,m,n=28,rot=None,scale=None,bevel=0):  # perfil [(r,z)]
    v=[(r*math.cos(2*math.pi*i/n),r*math.sin(2*math.pi*i/n),z) for r,z in prof for i in range(n)]; f=[(j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i) for j in range(len(prof)-1) for i in range(n)]
    if prof[0][0]>1e-4: f.append(tuple(range(n))[::-1])
    if prof[-1][0]>1e-4: f.append(tuple((len(prof)-1)*n+i for i in range(n)))
    me=mesh(v,f); o=link(me,'lathe',m,True,loc=loc,rot=rot)
    e=o.modifiers.new('e','EDGE_SPLIT'); e.split_angle=math.radians(40)
    if scale: o.scale=scale
    return o
def cyl(r,h,loc,m,rot=None,n=20,r2=None): return lathe([(r,-h/2),(r if r2 is None else r2,h/2)],loc,m,n,rot)
def ball(r,loc,m,scale=None,n=20): return lathe([(max(1e-5,r*math.sin(math.pi*i/12)),-r*math.cos(math.pi*i/12)) for i in range(13)],loc,m,n,scale=scale)
def tube(pts,r,m,n=10,r2=None):
    pts=[Vector(p) for p in pts]; v=[];f=[]
    for i,p in enumerate(pts):
        t=(pts[min(i+1,len(pts)-1)]-pts[max(i-1,0)]).normalized(); a=t.orthogonal().normalized() if i==0 else (a-t*a.dot(t)).normalized(); b=t.cross(a); rr=r+(((r2 or r)-r)*i/(len(pts)-1))
        v+=[tuple(p+(a*math.cos(2*math.pi*k/n)+b*math.sin(2*math.pi*k/n))*rr) for k in range(n)]
    for i in range(len(pts)-1): f+=[(i*n+k,i*n+(k+1)%n,(i+1)*n+(k+1)%n,(i+1)*n+k) for k in range(n)]
    f+=[tuple(range(n))[::-1],tuple((len(pts)-1)*n+k for k in range(n))]; return link(mesh(v,f),'tube',m,True)
def arc(c,r,a0,a1,n=12,plane='xz'):
    o=[]
    for i in range(n+1):
        a=math.radians(a0+(a1-a0)*i/n); u,w=r*math.cos(a),r*math.sin(a); o.append((c[0]+u,c[1],c[2]+w) if plane=='xz' else (c[0],c[1]+u,c[2]+w) if plane=='yz' else (c[0]+u,c[1]+w,c[2]))
    return o
def cards(cent,nor,size,m,seed=0,center=(0,0,0),flat=.35):
    r=random.Random(seed); v=[];f=[];uv=[];cn=[]
    for p,n in zip(cent,nor):
        p,n=Vector(p),Vector(n).normalized(); s=size*r.uniform(.75,1.2); up=Vector((r.gauss(0,.5),r.gauss(0,.5),1))+n*.4; x=n.cross(up).normalized(); y=(x.cross(n)+n*r.uniform(-flat,flat*2)).normalized()
        k=len(v); q=[p-x*s/2-y*s*.5,p+x*s/2-y*s*.5,p+x*s/2+y*s*.5,p-x*s/2+y*s*.5]; v+=[tuple(a) for a in q]; f.append((k,k+1,k+2,k+3)); uv+=[(0,0),(1,0),(1,1),(0,1)]
        for a in q: cn.append(tuple(((a-Vector(center)).normalized()*.8+n*.3+Vector((0,0,.25))).normalized()))
    me=mesh(v,f); l=me.uv_layers.new(name='UV'); l.data.foreach_set('uv',[c for u in uv for c in u]); o=link(me,'leaves',m); me.polygons.foreach_set('use_smooth',[True]*len(f)); me.normals_split_custom_set_from_vertices(cn); return o
def crown(n,c,rad,seed,inner=.55):
    r=random.Random(seed); P=[];Q=[]
    while len(P)<n:
        d=Vector((r.gauss(0,1),r.gauss(0,1),r.gauss(0,1))).normalized()
        if d.z<-.75: continue
        k=r.uniform(inner,1)**.6*(1+.13*math.sin(d.x*7+seed)+.10*math.sin(d.y*9)); P.append((c[0]+d.x*rad[0]*k,c[1]+d.y*rad[1]*k,c[2]+d.z*rad[2]*k)); Q.append(tuple(d))
    return P,Q
def save(n,join=True):
    bpy.context.view_layer.update()
    if join:
        dg=bpy.context.evaluated_depsgraph_get(); src=[o for o in bpy.context.scene.objects if o.type=='MESH']; new=[]
        for o in src:
            me=bpy.data.meshes.new_from_object(o.evaluated_get(dg),preserve_all_data_layers=True,depsgraph=dg); me.transform(o.matrix_world); q=bpy.data.objects.new(o.name,me); new.append(q)
        for o in src: bpy.data.objects.remove(o)
        for q in new: bpy.context.collection.objects.link(q); q.select_set(True)
        bpy.context.view_layer.objects.active=new[0]; bpy.ops.object.join(); bpy.context.object.name=n
    bpy.ops.export_scene.gltf(filepath=os.path.abspath(f'props/{n}.glb'),export_format='GLB',export_apply=True); print('HECHO',n,os.path.getsize(f'props/{n}.glb')//1024,'KB'); reset()
reset()
def branches(base,top,targets,r0,m='T_bark'):
    b,t=Vector(base),Vector(top); tube([b,b.lerp(t,.35)+Vector((.02,.01,0)),b.lerp(t,.7)+Vector((-.02,.02,0)),t],r0,m,10,r0*.7)
    for i,g in enumerate(targets):
        s=b.lerp(t,.72+.28*(i%3)/2); g=Vector(g); tube([s,s.lerp(g,.45)+Vector((0,0,.06)),g],r0*.5,m,7,r0*.14)
# --- plantas
branches((0,0,0),(0,0,.78),[(.42,.1,1.3),(-.38,.2,1.35),(.05,-.42,1.25),(-.1,.42,1.5),(.1,0,1.7),(-.3,-.3,1.2)],.05)
P,Q=crown(330,(0,0,1.28),(.68,.68,.62),3); cards(P,Q,.40,'T_leaf_lemon',1,(0,0,1.1)); save('limonero')
branches((0,0,0),(0,0,.34),[(.06,.02,.5),(-.06,.03,.5),(0,-.06,.55)],.014); P,Q=crown(26,(0,0,.45),(.13,.13,.17),4); cards(P,Q,.22,'T_leaf_lemon',2,(0,0,.4)); save('plantel')
branches((0,0,0),(0,0,2.4),[(1.2,.3,3.6),(-1.2,.4,3.7),(.2,-1.2,3.5),(-.3,1.2,4.0),(.2,0,4.6),(-.9,-.9,3.4),(1,-.7,4.1)],.17)
P,Q=crown(620,(0,0,3.9),(1.85,1.85,1.65),5); cards(P,Q,.95,'T_leaf_tree',3,(0,0,3.4)); save('arbol')
r=random.Random(2);P=[];Q=[]
for i in range(420):
    f=r.choice('ffbbtttlr'); x,z=r.uniform(-1,1),r.uniform(.08,1.0)
    p,q={'f':((x,-.3,z),(0,-1,.2)),'b':((x,.3,z),(0,1,.2)),'t':((x,r.uniform(-.3,.3),1.02),(0,0,1)),'l':((-1,r.uniform(-.3,.3),z),(-1,0,.2)),'r':((1,r.uniform(-.3,.3),z),(1,0,.2))}[f]; P.append(tuple(a+r.gauss(0,.03) for a in p)); Q.append(tuple(a+r.gauss(0,.35) for a in q))
box((1.85,.46,.95),(0,0,.5),'T_leafcore',.05); cards(P,Q,.34,'T_leaf_hedge',4,(0,0,.3)); save('seto')
lathe([(1e-5,-.066),(.012,-.062),(.03,-.052),(.041,-.03),(.045,0),(.041,.03),(.028,.052),(.014,.060),(.010,.070),(1e-5,.074)],(0,0,0),'T_lemon',18); save('limon')
# --- mesa plegable y silla
box((2.6,.76,.035),(0,0,.745),'T_oak',.006); box((2.5,.05,.07),(0,-.33,.70),'T_oak',.005); box((2.5,.05,.07),(0,.33,.70),'T_oak',.005)
for x in(-1.1,1.1):
    for y in(-.3,.3): box((.055,.055,.72),(x,y,.36),'T_oak',.006)
    box((.04,.56,.05),(x,0,.2),'T_oak',.005)
box((2.2,.03,.05),(0,0,.2),'T_oak',.005); save('mesa')
# --- portátil
box((.36,.25,.016),(0,0,.010),'metal',.006); box((.31,.11,.002),(0,-.035+.05,.0185),'dark',.001); box((.10,.065,.001),(0,-.085,.0185),'grey',.0005)
for r_ in range(4):
    for c in range(12): box((.021,.021,.003),(-.139+c*.0253,.055-r_*.026+.005,.020),'metal_dark',.002)
box((.36,.010,.235),(0,.158,.130),'metal',.005,(-14,0,0)); box((.335,.004,.205),(0,.1525,.131),'screen',.001,(-14,0,0)); save('portatil')
# --- exprimidor de palanca
lathe([(.12,0),(.13,.01),(.13,.03),(.11,.04)],(0,0,0),'metal_dark',32); tube([(0,.09,.03),(0,.09,.42)],.013,'chrome'); lathe([(.055,0),(.075,.05),(.078,.055),(.07,.055),(.05,.01)],(0,-.01,.20),'chrome',28); lathe([(.045,0),(.03,.03),(1e-5,.055)],(0,-.01,.205),'metal',16)
box((.05,.11,.02),(0,.045,.215),'metal_dark',.005); tube([(0,.09,.42),(0,.0,.40),(0,-.14,.50),(0,-.20,.53)],.011,'chrome'); lathe([(.016,0),(.02,.03),(.018,.10),(.012,.115)],(0,-.19,.525),'red',16,(62,0,0)); tube([(0,-.01,.40),(0,-.01,.30)],.009,'chrome'); lathe([(.02,.0),(.045,.02),(.05,.04)],(0,-.01,.265),'chrome',24); save('exprimidor')
# --- exprimidora eléctrica
box((.26,.30,.30),(0,0,.17),'red',.03); box((.20,.02,.10),(0,-.151,.22),'metal_dark',.006); cyl(.02,.02,(-.05,-.165,.22),'chrome',(90,0,0)); cyl(.013,.02,(.04,-.165,.22),'light',(90,0,0)); lathe([(.10,0),(.12,.02),(.13,.03)],(0,0,.32),'metal',30); lathe([(.10,0),(.135,.20),(.137,.20),(.137,.205),(.10,-.002)],(0,0,.35),'clear',30)
for i,(x,y,z) in enumerate([(.04,.02,.40),(-.045,.03,.40),(0,-.05,.40),(.02,.05,.47),(-.03,-.03,.48)]): ball(.043,(x,y,z),'lemon',(1,1,1.2))
tube([(0,-.15,.12),(0,-.20,.12),(0,-.21,.09)],.013,'chrome'); box((.16,.12,.015),(0,-.20,.012),'metal',.004)
for x in(-.1,.1): cyl(.018,.03,(x,.1,.012),'rubber')
save('exprimidora')
# --- vaso y jarra
lathe([(.030,0),(.040,.115),(.0385,.115),(.029,.004)],(0,0,0),'clear',24); lathe([(.0285,.004),(.0365,.095),(1e-5,.095)],(0,0,0),'juice',24); tube([(.01,0,.02),(-.018,.004,.19)],.0035,'straw',8); cyl(.030,.006,(.03,0,.112),'lemon',(90,0,20)); cyl(.026,.0065,(.03,0,.112),'lemon_in',(90,0,20)); save('vaso')
lathe([(.07,0),(.075,.02),(.068,.16),(.058,.21),(.066,.25),(.063,.25),(.055,.21),(.064,.16),(.07,.01)],(0,0,0),'clear',30); lathe([(.067,.01),(.064,.15),(1e-5,.15)],(0,0,0),'juice',30); tube(arc((.066,0,.13),.055,-75,80),.007,'clear')
for i in range(3): cyl(.036,.006,(.02*math.cos(i*2.1),.025*math.sin(i*2.1),.152),'lemon',(12*i,8,0)); cyl(.031,.007,(.02*math.cos(i*2.1),.025*math.sin(i*2.1),.152),'lemon_in',(12*i,8,0))
save('jarra')
# --- regadera, insecticida, caja
lathe([(.10,0),(.11,.01),(.105,.19),(.09,.21),(.06,.215)],(0,0,0),'teal',30); tube([(0,-.09,.05),(0,-.17,.12),(0,-.27,.24)],.020,'teal',12,.013); lathe([(.013,0),(.042,.05),(.040,.055)],(0,-.265,.235),'teal',20,(48,0,0)); tube(arc((0,.0,.20),.09,0,180,12,'yz'),.010,'teal'); tube([(0,.10,.17),(0,.17,.15),(0,.17,.06),(0,.105,.03)],.010,'teal'); save('regadera')
lathe([(.040,0),(.043,.01),(.043,.15),(.030,.18),(.016,.19),(.016,.205)],(0,0,0),'white',26); lathe([(.0436,.04),(.0436,.12)],(0,0,0),'red',26); box((.022,.085,.035),(0,-.012,.225),'red',.007); box((.010,.012,.055),(0,-.03,.185),'red',.003,(18,0,0)); cyl(.008,.02,(0,-.062,.230),'white',(90,0,0)); save('insecticida')
for y in(-.17,.17):
    for z in(.05,.14,.23): box((.5,.014,.07),(0,y,z),'T_oak',.003)
for x in(-.243,.243):
    for z in(.05,.14,.23): box((.014,.34,.07),(x,0,z),'T_oak',.003)
box((.48,.33,.012),(0,0,.012),'T_oak',.002)
for x in(-.225,.225):
    for y in(-.155,.155): box((.03,.03,.27),(x,y,.14),'T_oak',.003)
save('caja')
# --- valla 2 m, cartel, toldo
for i in range(14): x=-1+.0715+i*.143; box((.10,.022,.92),(x,-.03,.52),'T_fence',.004); 
for z in(.28,.80): box((2,.04,.08),(0,0,z),'T_fence',.005)
box((.09,.09,1.15),(-1,.02,.575),'T_fence',.008); box((.12,.12,.03),(-1,.02,1.165),'T_fence',.008); save('valla')
for s in(-1,1): box((.62,.02,1.0),(0,s*.17,.52),'T_dark',.006,(s*14,0,0)) ; 
box((.54,.004,.84),(0,-.183,.53),'dark',.001,(-14,0,0)); save('pizarra')
for x in(-1.35,1.35):
    for y,h in((-.55,2.15),(.35,2.4)): cyl(.022,h,(x,y,h/2),'white')
    tube([(x,-.55,2.13),(x,.35,2.38)],.018,'white')
for i in range(18):
    x=-1.44+.08+i*.16; m='yellow' if i%2 else 'white'; box((.162,1.12,.014),(x,-.13,2.33),m,.002,(15.6,0,0)); box((.162,.012,.17),(x,-.672,2.10),m,.004)
save('toldo')
# --- aspersor, buzón, farola, trampilla
cyl(.012,.30,(0,0,.15),'metal_dark'); lathe([(.03,0),(.035,.02),(.022,.05)],(0,0,.29),'green',18); tube([(-.05,0,.345),(.05,0,.345)],.007,'brass'); save('aspersor')
box((.09,.09,1.05),(0,0,.525),'T_dark',.008); box((.22,.42,.15),(0,0,1.13),'green',.01); lathe([(.11,-.21),(.11,.21)],(0,0,1.205),'green',28,(90,0,0)); box((.012,.10,.06),(.125,.08,1.25),'red',.003); save('buzon')
lathe([(.11,0),(.12,.12),(.07,.2),(.05,.6),(.04,4.6)],(0,0,0),'metal_dark',20); tube([(0,0,4.55),(0,-.2,4.85),(0,-.7,4.98),(0,-1.1,4.95)],.032,'metal_dark'); box((.24,.60,.09),(0,-1.3,4.93),'metal_dark',.03); box((.18,.48,.02),(0,-1.3,4.88),'light',.005); save('farola')
for a in((1.9,.16,0,.87),(1.9,.16,0,-.87),(.16,1.6,.87,0),(.16,1.6,-.87,0)): box((a[0],a[1],.14),(a[2],a[3],.05),'T_concrete',.01)
box((1.58,1.58,.02),(0,0,.01),'violet',.001); save('trampilla_marco')
for i in range(6): box((.262,1.58,.045),(-.66+i*.264,-.79,.03),'T_dark',.006)
for y in(-.25,-1.33): box((1.6,.09,.014),(0,y,.06),'metal_dark',.003)
box((.10,.13,.05),(0,-1.45,.085),'brass',.012); tube(arc((0,-1.40,.11),.035,0,180,10,'xy'),.009,'chrome'); save('trampilla_tapa')
# --- llave
tube(arc((0,0,.30),.075,-90,270,26),.017,'brass'); cyl(.018,.26,(0,0,.10),'brass'); box((.075,.022,.03),(.045,0,.01),'brass',.004); box((.055,.022,.03),(.035,0,.065),'brass',.004); cyl(.027,.03,(0,0,.205),'brass'); save('llave')
# --- coche
def car(n,paint):
    side=[(-2.05,.30),(-2.10,.62),(-1.95,.82),(-.95,.93),(1.35,.96),(1.98,.93),(2.08,.72),(2.05,.32)]
    def ext(pts,w,wtop,m,bv): # perfil lateral (y,z) extruido en x, más estrecho arriba
        zs=[p[1] for p in pts]; a,b=min(zs),max(zs); hw=lambda z:(w+(wtop-w)*(z-a)/(b-a))/2; k=len(pts); v=[(-hw(z),y,z) for y,z in pts]+[(hw(z),y,z) for y,z in pts]
        return link(mesh(v,[tuple(range(k)),tuple(range(2*k-1,k-1,-1))]+[(i,i+k,(i+1)%k+k,(i+1)%k) for i in range(k)]),'c',m,bevel=bv,seg=4)
    ext(side,1.80,1.70,paint,.09); ext([(-1.02,.90),(-.30,1.36),(1.05,1.40),(1.72,.92)],1.62,1.26,'glass',.05); ext([(-.36,1.35),(-.26,1.425),(1.0,1.46),(1.12,1.38)],1.30,1.22,paint,.03)
    for s in(-1,1):
        for a,b_ in(((-1.04,.91),(-.33,1.38)),((.36,.95),(.36,1.41)),((1.70,.94),(1.08,1.41))): tube([(s*.80,a[0],a[1]),(s*.645,b_[0],b_[1])],.032,paint,8)
        for y in(-1.32,1.30):
            cyl(.40,.10,(s*.875,y,.36),'dark',(0,90,0),28); cyl(.33,.21,(s*.80,y,.33),'rubber',(0,90,0),28); cyl(.21,.012,(s*.908,y,.33),'metal',(0,90,0),20); cyl(.05,.02,(s*.912,y,.33),'metal_dark',(0,90,0),12)
        box((.36,.05,.13),(s*.62,-2.075,.66),'light',.02); box((.34,.05,.13),(s*.64,2.075,.74),'taillight',.02); box((.10,.16,.11),(s*.93,-.72,.98),paint,.03); box((.012,.14,.022),(s*.885,-.05,.78),'chrome',.004); box((.012,.14,.022),(s*.885,.85,.79),'chrome',.004)
        box((.004,.008,.5),(s*.892,.36,.64),'dark',.001)
    box((1.72,.10,.16),(0,-2.10,.38),'dark',.03); box((1.72,.10,.16),(0,2.09,.40),'dark',.03); box((.7,.03,.12),(0,-2.10,.58),'dark',.01)
    for y in(-2.155,2.145): box((.48,.01,.10),(0,y,.46),'plate',.003)
    save(n)
car('coche1','carpaint'); car('coche2','carpaint2')
# --- casa
def house(n,wall,trim,door,W=12,D=7,H=3.0,garage=False,rooftop='T_roof'):
    box((W,D,H),(0,0,H/2),wall,.02); box((W+.12,D+.12,.45),(0,0,.225),'T_brick',.02); box((W+.06,D+.06,.10),(0,0,H-.02),trim,.01)
    ov=.55; rise=2.1; yy=D/2+ov; xx=W/2+ov; zz=H-.05-rise*ov/(D/2)
    for s in(-1,1):
        v=[(-xx,s*yy,zz),(xx,s*yy,zz),(xx,0,H-.05+rise),(-xx,0,H-.05+rise)]; L=math.hypot(yy,rise*yy/(D/2)); me=mesh(v+[(a,b,c-.14) for a,b,c in v],[(0,1,2,3) if s<0 else (3,2,1,0),(7,6,5,4) if s<0 else (4,5,6,7),(0,4,5,1),(1,5,6,2),(3,7,4,0)])
        u=me.uv_layers.new(name='UV')
        for l in me.loops: vi=l.vertex_index%4; u.data[l.index].uv=((xx*2/2.0) if vi in(1,2) else 0,(L/2.0) if vi in(2,3) else 0)
        link(me,'roof',rooftop); box((xx*2,.13,.12),(0,s*(yy+.05),zz-.09),trim,.03)
        tube([(W/2-.12,s*(D/2+.07),zz),(W/2-.12,s*(D/2+.07),.1)],.04,trim)
    for s in(-1,1):
        v=[(s*W/2,-D/2,H-.1),(s*W/2,D/2,H-.1),(s*W/2,0,H-.12+rise)]; link(mesh(v,[(0,1,2) if s>0 else (2,1,0)]),'gable',wall)
        for t in(-1,1): tube([(s*xx,t*yy,zz-.05),(s*xx,0,H-.12+rise)],.07,trim,6)
    lathe([(.11,-xx),(.11,xx)],(0,0,H-.02+rise),rooftop+'cap',14,(0,90,0)); box((.7,.7,1.7),(-W*.27,.9,H+rise*.85),'T_brick',.02); box((.84,.84,.10),(-W*.27,.9,H+rise*.85+.88),'T_concrete',.02)
    y=-D/2
    def win(x,w=1.7,h=1.25,z=1.62,sh=True):
        box((w,.05,h),(x,y-.005,z),'glass',.002)
        for a in((w+.16,.09,x,z+h/2+.04),(w+.16,.09,x,z-h/2-.04)): box((a[0],.11,a[1]),(a[2],y-.03,a[3]),trim,.012)
        for q in(-w/2-.04,w/2+.04): box((.09,.11,h+.1),(x+q,y-.03,z),trim,.012)
        box((.05,.07,h),(x,y-.03,z),trim,.008); box((w,.05,.035),(x,y-.03,z+.22),trim,.006); box((w+.36,.22,.06),(x,y-.09,z-h/2-.11),'T_concrete',.012)
        if sh:
            for q in(-1,1):
                cx=x+q*(w/2+.36); box((.50,.05,h+.12),(cx,y-.03,z),door,.01)
                for k in range(11): box((.40,.03,.075),(cx,y-.06,z-h/2+.05+k*(h/10.6)),door,.004,(28,0,0))
    dx=W*.3 if not garage else W*.02
    win(-W*.3); win(-W*.02 if not garage else -W*.13+.2,1.5 if not garage else 1.0,sh=not garage)
    box((1.35,.12,2.35),(dx,y-.02,1.30),trim,.015); box((1.0,.10,2.08),(dx,y-.07,1.20),door,.01)
    for px in(-.23,.23):
        for pz,ph in((.62,.62),(1.35,.55)): box((.34,.03,ph),(dx+px,y-.125,pz),door,.015)
    box((.80,.03,.26),(dx,y-.115,1.93),'glass',.01); ball(.035,(dx+.40,y-.16,1.12),'brass')
    box((2.2,1.3,.16),(dx,y-.65,.08),'T_concrete',.02); box((1.8,.45,.08),(dx,y-1.5,.04),'T_concrete',.02); box((.95,.55,.02),(dx,y-.45,.175),'dark',.004)
    box((2.3,1.25,.10),(dx,y-.62,2.72),trim,.02); box((2.36,1.3,.05),(dx,y-.62,2.79),'metal_dark',.01)
    for s in(-1,1): box((.12,.12,2.55),(dx+s*1.0,y-1.12,1.42),trim,.012)
    box((.12,.12,.22),(dx+.85,y-.08,2.05),'metal_dark',.02); box((.08,.08,.12),(dx+.85,y-.12,2.03),'light',.01)
    if garage:
        gx=W*.33; box((2.9,.10,2.35),(gx,y-.02,1.18),trim,.012)
        for k in range(4): box((2.6,.08,.52),(gx,y-.05,.30+k*.54),'white',.02)
    save(n)
house('casa','T_plaster','white','green'); house('casa2','T_brickwall','white','blue',13,7,3,True); house('casa3','T_plaster2','cream','red',11); house('casa4','T_plaster3','white','teal',13,7,3,True)
