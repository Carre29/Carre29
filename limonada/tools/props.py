"""Objetos del juego. Ejes de Blender: z arriba, el frente mira a -Y (= +Z en Godot).
Los materiales cuyo nombre empieza por T_ los sustituye Godot por una textura."""
import bpy, math, os, sys, random, numpy as np
from mathutils import Vector, Matrix
MATS={}
C={'white':(.80,.79,.75,.5,0),'cream':(.78,.70,.55,.6,0),'dark':(.03,.03,.035,.45,0),'metal':(.55,.56,.58,.35,1),'metal_dark':(.09,.09,.10,.4,.8),'rubber':(.02,.02,.02,.9,0),
 'yellow':(.92,.60,.06,.6,0),'red':(.55,.05,.04,.4,0),'green':(.09,.23,.13,.45,0),'blue':(.06,.18,.36,.4,0),'teal':(.10,.32,.33,.45,0),'orange':(.8,.25,.04,.45,0),
 'glass':(.03,.045,.055,.06,0),'chrome':(.8,.8,.82,.12,1),'screen':(.35,.75,.95,.3,0),'lemon':(.93,.68,.04,.42,0),'lemon_in':(.96,.80,.30,.5,0),'juice':(.95,.72,.18,.15,0),
 'clear':(.85,.93,.95,.05,0),'straw':(.75,.10,.09,.5,0),'light':(1,.9,.7,.3,0),'brass':(.65,.45,.15,.3,1),'grey':(.35,.36,.37,.7,0),'violet':(.055,.012,.13,.6,0),'carpaint':(.80,.26,.04,.35,.0),'carpaint2':(.05,.30,.12,.35,.0),'cushion':(.13,.30,.33,.8,0),'cushion2':(.10,.24,.27,.8,0),'pillow':(.80,.45,.10,.8,0),'carton':(.48,.30,.15,.85,0),'cinta':(.70,.58,.38,.5,0),'cup':(.90,.88,.82,.4,0),'mimbre':(.52,.33,.14,.85,0),'mimbre2':(.40,.24,.09,.85,0),'uv':(.62,.18,1.0,.4,0),'crt':(.10,.75,.35,.4,0),'steel':(.42,.44,.47,.45,.3),'potblack':(.035,.035,.04,.7,0),'sack':(.10,.30,.14,.8,0),'can':(.62,.07,.05,.45,0),'beige':(.62,.57,.45,.6,0),'stem':(.10,.24,.07,.8,0),'leafd':(.07,.21,.08,.8,0),'flask1':(.10,.50,.95,.2,0),'flask2':(.95,.25,.45,.2,0),'azul':(.10,.42,.95,.5,0),'verde':(.30,.85,.12,.5,0),'roja':(.92,.08,.10,.5,0),'oro':(.98,.62,.05,.5,0),'blanco':(.92,.90,.95,.5,0),'pine':(.045,.115,.055,.9,0),'pine2':(.065,.155,.065,.9,0),'leafy':(.09,.26,.08,.7,0),'hydrant':(.62,.05,.035,.45,0),'pic1':(.25,.48,.62,.9,0),'pic2':(.80,.52,.22,.9,0),'terracotta':(.55,.24,.13,.85,0),'plate':(.85,.85,.82,.4,0),'taillight':(.5,.02,.02,.2,0)}
PL=('azul','verde','roja','oro','blanco')
def mat(n):
    if n in MATS: return MATS[n]
    m=bpy.data.materials.new(n); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']; m.use_backface_culling = not n.startswith('T_leaf')
    if n in C:
        r,g,bl,ro,me=C[n]; b.inputs['Base Color'].default_value=(r,g,bl,1); b.inputs['Roughness'].default_value=ro; b.inputs['Metallic'].default_value=me
        if n in('clear','juice'): b.inputs['Alpha'].default_value=.28 if n=='clear' else .88
        if n in('screen','light','violet','uv','crt') or n in PL: b.inputs['Emission Color'].default_value=(r,g,bl,1); b.inputs['Emission Strength'].default_value={'uv':4.0,'crt':1.6}.get(n,.35 if n in PL else 1.0)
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
lathe([(.12,0),(.13,.01),(.13,.03),(.11,.04)],(0,0,0),'metal_dark',32); tube([(0,.09,.03),(0,.09,.42)],.013,'chrome'); lathe([(.055,0),(.075,.05),(.078,.055),(.07,.055),(.05,.01)],(0,-.01,.20),'chrome',28); lathe([(.045,0),(.03,.03),(1e-5,.055)],(0,-.01,.205),'metal',16); box((.05,.11,.02),(0,.045,.215),'metal_dark',.005); save('exprimidor')
# palanca aparte, con el eje en el origen, para poder moverla
tube([(0,0,0),(0,-.09,-.02),(0,-.23,.08),(0,-.29,.11)],.011,'chrome'); lathe([(.016,0),(.02,.03),(.018,.10),(.012,.115)],(0,-.28,.105),'red',16,(62,0,0)); tube([(0,-.10,-.02),(0,-.10,-.12)],.009,'chrome'); lathe([(.02,.0),(.045,.02),(.05,.04)],(0,-.10,-.155),'chrome',24); save('exprimidor_palanca')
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
save('trampilla_marco')
for i in range(6): box((.262,1.58,.045),(-.66+i*.264,-.79,.03),'T_dark',.006)
for y in(-.25,-1.33): box((1.6,.09,.014),(0,y,.06),'metal_dark',.003)
box((.10,.13,.05),(0,-1.45,.085),'brass',.012); tube(arc((0,-1.40,.11),.035,0,180,10,'xy'),.009,'chrome'); save('trampilla_tapa')
# --- sótano
def table(n,top,w=1.7,d=.75,shelf=True):
    box((w,d,.05),(0,0,.84),top,.012)
    for x in(-w/2+.06,w/2-.06):
        for y in(-d/2+.06,d/2-.06): box((.06,.06,.82),(x,y,.41),'steel',.008)
    if shelf: box((w-.12,d-.12,.03),(0,0,.22),'steel',.006)
def jar(x,y,z,c,s=1): lathe([(.05*s,0),(.055*s,.01),(.055*s,.13*s),(.045*s,.15*s)],(x,y,z),'clear',16); lathe([(.05*s,.005),(.05*s,.09*s),(1e-5,.10*s)],(x,y,z),c,16); cyl(.05*s,.025,(x,y,z+.158*s),'red',n=16)
def bag(x,y,z,c,a=0):
    b=ball(.05,(x,y,z+.045),'clear',(1,.55,1.05),14); ball(.036,(x,y,z+.036),c,(1,.6,.85),12); cyl(.014,.02,(x,y,z+.095),'clear',n=8); lathe([(.012,0),(.030,.022)],(x,y,z+.10),'clear',8)
table('mesa_bolsas','T_oak'); save('mesa_bolsas'); box((.30,.24,.05),(-.45,0,.895),'steel',.01); box((.24,.20,.012),(-.45,-.01,.928),'metal',.004); box((.10,.012,.03),(-.45,-.122,.895),'crt',.002)
box((.22,.16,.10),(.55,.10,.915),'T_oak',.006); box((.16,.12,.03),(.20,-.18,.88),'clear',.004); save('mesa_bolsas_cosas')
table('mesa_cruces','steel')
for x,c in((-.48,'flask1'),(.48,'flask2')): lathe([(.02,0),(.11,.03),(.13,.10),(.10,.18),(.035,.24),(.035,.32),(.042,.325)],(x,0,.90),'clear',22); lathe([(.02,.01),(.10,.035),(.12,.10),(1e-5,.12)],(x,0,.90),c,22); cyl(.12,.03,(x,0,.88),'metal_dark')
lathe([(.05,0),(.17,.05),(.20,.16),(.17,.27),(.10,.31),(1e-5,.315)],(0,0,.98),'clear',26); lathe([(.05,.01),(.16,.05),(.185,.13),(1e-5,.14)],(0,0,.98),'violet',26); cyl(.13,.10,(0,0,.92),'metal_dark'); box((.10,.02,.04),(0,-.125,.92),'crt',.003)
tube([(-.48,0,1.22),(-.48,0,1.34),(-.24,0,1.40),(-.06,0,1.36),(-.05,0,1.27)],.014,'chrome'); tube([(.48,0,1.22),(.48,0,1.34),(.24,0,1.40),(.06,0,1.36),(.05,0,1.27)],.014,'chrome'); jar(-.72,.22,.865,'azul',.8); jar(.74,.22,.865,'verde',.8); save('mesa_cruces')
table('mesa_ordenador','T_dark',1.35,.7,False); box((.50,.42,.13),(0,.05,.935),'beige',.015); box((.44,.40,.36),(0,.07,1.20),'beige',.03); box((.36,.02,.28),(0,-.135,1.21),'dark',.01); box((.32,.012,.24),(0,-.145,1.21),'crt',.012); box((.44,.16,.03),(0,-.24,.885),'beige',.008)
for a in range(4):
    for c in range(12): box((.026,.026,.012),(-.18+c*.0328,-.295+a*.034,.905),'cream',.003)
box((.10,.004,.02),(.14,-.162,.945),'dark',.001); box((.16,.12,.03),(.50,-.12,.88),'pic2',.004,(0,0,14)); lathe([(.035,0),(.04,.09),(.035,.09),(.03,.01)],(-.50,-.10,.865),'white',14); save('mesa_ordenador')
lathe([(.17,0),(.235,.36),(.25,.36),(.25,.40),(.225,.40),(.215,.33)],(0,0,0),'potblack',24); lathe([(.215,.335),(.10,.36),(1e-5,.365)],(0,0,0),'T_soil',22); save('maceta')
box((.95,.34,.07),(0,0,0),'metal_dark',.012); box((.86,.27,.015),(0,0,-.040),'uv',.004)
for x in(-.38,.38): tube([(x,0,.03),(x,0,.62)],.006,'metal_dark',6)
save('foco')
for x in(-.62,.62):
    for y in(-.18,.18): box((.045,.045,1.85),(x,y,.925),'steel',.005)
for z in(.18,.72,1.26,1.80): box((1.28,.42,.035),(0,0,z),'steel',.006)
for x in(-.36,.12): box((.42,.30,.30),(x,0,.35),'sack',.07); box((.24,.004,.14),(x,-.152,.36),'cream',.002)
for x in(.44,): box((.18,.20,.26),(x,0,.33),'can',.02); cyl(.02,.05,(x+.04,0,.48),'dark',n=10)
for k,c in enumerate(('azul','roja','verde','oro','azul')): jar(-.48+k*.23,0,.74,c,1.05)
box((.40,.30,.24),(-.35,0,1.40),'T_oak',.006); box((.34,.26,.18),(.15,0,1.37),'T_oak',.006); lathe([(.05,0),(.05,.16),(.02,.20),(.02,.23)],(.48,0,1.28),'white',14); save('estanteria')
for x in(-.24,.24): box((.055,.07,3.0),(x,0,1.5),'T_dark',.008)
for i in range(10): box((.46,.045,.05),(0,0,.22+i*.29),'T_dark',.008)
save('escalera')
tube([(0,0,0),(0,0,-.42)],.008,'dark',6); lathe([(.02,0),(.17,-.13),(.175,-.135),(.165,-.13),(.018,-.01)],(0,0,-.42),'green',22); ball(.045,(0,0,-.55),'light'); save('lampara_techo')
lathe([(.27,0),(.29,.04),(.29,.28),(.305,.30),(.29,.32),(.29,.56),(.305,.58),(.29,.60),(.29,.84),(.27,.88)],(0,0,0),'blue',24); cyl(.04,.02,(.14,0,.885),'metal_dark'); save('bidon')
bag(0,0,0,'blanco'); save('bolsita')
for i in range(9): box((.10,.075,.004),(.002*(i%3),.002*(i%2),.004+i*.006),'clear' if i%2 else 'cup',.001,(0,0,(i*7)%9-4))
save('bolsitas_vacias')
# --- plantas inventadas: cada básica tiene su forma de hoja y de flor; los cruces mezclan las dos
SH={'azul':('ancha','nube'),'verde':('fina','espiga'),'roja':('punta','luna'),'oro':('redonda','gota')}
def leafm(p,d,L,W,kind,m='leafd',droop=.35):
    d=Vector(d).normalized(); s=d.cross(Vector((0,0,1))).normalized(); n=[0,.25,.55,.8,1]; wd={'ancha':[.12,.9,1,.65,0],'fina':[.1,.45,.45,.3,0],'punta':[.1,.6,.95,.35,0],'redonda':[.1,.95,1.15,1.0,.25]}[kind]; v=[];f=[]
    for q,w in zip(n,wd): c=Vector(p)+d*L*q+Vector((0,0,-droop*L*q*q)); v+=[tuple(c-s*W*w+Vector((0,0,.10*W*w))),tuple(c-Vector((0,0,.12*W))),tuple(c+s*W*w+Vector((0,0,.10*W*w)))]
    for i in range(4): f+=[(3*i,3*i+1,3*i+4,3*i+3),(3*i+1,3*i+2,3*i+5,3*i+4)]
    me=mesh(v,f+[q[::-1] for q in f]); link(me,'hoja',m)
def bloom(p,kind,c,s,rg):
    x,y,z=p
    if kind=='nube':
        for i in range(8): a=i*2.4; ball(.050*s*rg.uniform(.75,1.15),(x+.05*s*math.cos(a)*(i%3>0),y+.05*s*math.sin(a)*(i%3>0),z+.026*s*(i%4)),c if i%4 else 'blanco',n=10)
    elif kind=='espiga':
        for i in range(9): a=i*2.4; q=1-i/11; ball(.030*s*q+.008,(x+.032*s*q*math.cos(a),y+.032*s*q*math.sin(a),z+i*.026*s),c,(1,1,1.3),8)
    elif kind=='luna':
        for i in range(6): a=i*math.pi/3; leafm((x,y,z),(math.cos(a),math.sin(a),.75),.13*s,.034*s,'punta',c,.1)
        ball(.032*s,(x,y,z+.02),'oro' if c!='oro' else 'blanco',n=10)
    else: lathe([(1e-5,-.07*s),(.035*s,-.045*s),(.045*s,-.01*s),(.030*s,.035*s),(1e-5,.085*s)],(x,y,z),c,12)
def plant(n,a,b=None):
    rg=random.Random(hash(n)%999 if False else sum(map(ord,n))); L1,F1=SH[a]; L2,F2=SH[b or a]; H=.86 if not b else .98
    tube([(0,0,0),(.02,.01,H*.35),(-.015,.015,H*.7),(0,0,H)],.016,'stem',8,.008)
    N=11 if not b else 14
    for i in range(N):
        q=.14+.72*i/N; ang=i*2.4; l=(.40-.22*q)*(1.1 if b else 1); leafm((0,0,H*q),(math.cos(ang),math.sin(ang),.42),l,l*.24,L1 if i%2 else L2)
    bloom((0,0,H),F1,a,1.25,rg); k=5 if not b else 7
    for i in range(k):
        q=.50+.42*i/k; ang=i*2.4+1.1; R=.30-.17*q; p=(math.cos(ang)*R,math.sin(ang)*R,H*q+.10); tube([(0,0,H*q),(p[0]*.6,p[1]*.6,H*q+.05),p],.006,'stem',6); bloom(p,F2 if i%2 else F1,(b or a) if i%2 else a,.72,rg)
    save('p_'+n)
for n,a,b in(('azul','azul',None),('verde','verde',None),('roja','roja',None),('oro','oro',None),('globo','azul','verde'),('opera','azul','roja'),('karaoke','verde','roja'),('pluma','azul','oro'),('siesta','verde','oro'),('eco','roja','oro')): plant(n,a,b)
# por planta: bolsita llena y montoncito de hojas con su flor
for n,a,b in(('azul','azul',None),('verde','verde',None),('roja','roja',None),('oro','oro',None),('globo','azul','verde'),('opera','azul','roja'),('karaoke','verde','roja'),('pluma','azul','oro'),('siesta','verde','oro'),('eco','roja','oro')):
    b=b or a; bag(0,0,0,a); ball(.026,(.014,-.010,.055),b,(1,.7,.9),10); save('b_'+n)
    rg=random.Random(5)
    for i in range(7): g=i*2.4; leafm((0,0,.012+.004*i),(math.cos(g),math.sin(g),.12),.12,.032,SH[a][0] if i%2 else SH[b][0],droop=.1)
    bloom((-.022,0,.045),SH[a][1],a,.62,rg); bloom((.035,.015,.04),SH[b][1],b,.55,rg); save('h_'+n)
tube([(0,0,0),(.01,0,.10),(0,0,.18)],.008,'stem',6)
for i in range(4): a=i*1.57; leafm((0,0,.10+.02*i),(math.cos(a),math.sin(a),.6),.13,.036,'ancha')
save('p_brote')
# --- reparto, estantería, trastero y tiendas
box((.62,.46,.42),(0,0,.21),'carton',.012); box((.10,.468,.424),(0,0,.211),'cinta',.002)
for s in(-1,1): box((.18,.004,.10),(s*.17,-.232,.24),'cream',.002)
save('caja_envio')
def van():
    ext_=lambda pts,w,m,bv:link(mesh([(-w/2,y,z) for y,z in pts]+[(w/2,y,z) for y,z in pts],[tuple(range(len(pts))),tuple(range(2*len(pts)-1,len(pts)-1,-1))]+[(k,k+len(pts),(k+1)%len(pts)+len(pts),(k+1)%len(pts)) for k in range(len(pts))]),'v',m,bevel=bv,seg=3)
    box((2.0,3.5,2.05),(0,.95,1.62),'white',.05); box((2.01,3.3,.34),(0,.95,1.25),'yellow',.01); box((2.0,5.3,.22),(0,.05,.52),'metal_dark',.03)
    ext_([(-2.75,.45),(-2.80,1.05),(-2.35,1.30),(-1.75,2.20),(-.85,2.22),(-.85,.45)],1.94,'yellow',.07); ext_([(-2.36,1.36),(-1.82,2.10),(-1.72,2.10),(-1.72,1.36)],1.74,'glass',.02)
    for s in(-1,1): box((.02,.62,.62),(s*.965,-1.32,1.72),'glass',.01); box((.30,.05,.16),(s*.70,-2.80,.82),'light',.02); box((.12,.10,.28),(s*1.12,-1.95,1.55),'dark',.03); box((.24,.04,.16),(s*.80,2.72,.80),'taillight',.01)
    for s in(-1,1):
        for y in(-1.75,1.75): cyl(.42,.30,(s*.86,y,.42),'rubber',(0,90,0),24); cyl(.22,.02,(s*1.02,y,.42),'metal',(0,90,0),18)
    box((1.9,.14,.22),(0,-2.80,.48),'dark',.03); ball(.34,(1.02,.95,1.95),'lemon',(.06,1.25,1)); ball(.34,(-1.02,.95,1.95),'lemon',(.06,1.25,1)); save('camion')
van()
for x in(-.75,.75):
    for y in(-.19,.19): box((.06,.06,1.75),(x,y,.875),'T_oak',.006)
for z in(.16,.68,1.20): box((1.62,.46,.04),(0,0,z),'T_oak',.006)
box((1.62,.03,.10),(0,.20,1.68),'T_oak',.006); save('estante')
for i in range(9): lathe([(.030,0),(.040,.028),(.041,.030)],(0,0,i*.020),'clear' if False else 'cup',18)
save('pila_vasos')
tube(arc((0,0,.19),.15,0,180,14),.012,'T_oak')
lathe([(.13,0),(.165,.18),(.17,.20),(.155,.20),(.12,.02)],(0,0,0),'mimbre',20)
for z in(.05,.10,.15): lathe([(.140+.030*z/.2+.004,z-.012),(.146+.030*z/.2+.004,z),(.140+.030*z/.2+.004,z+.012)],(0,0,0),'mimbre2',20)
save('cesta')
box((.38,.22,.44),(0,0,.24),'green',.07); box((.30,.10,.20),(0,-.14,.17),'mimbre',.04); box((.34,.24,.10),(0,0,.46),'mimbre',.04)
for x in(-.11,.11): tube([(x,.10,.44),(x*1.1,.20,.32),(x,.11,.08)],.016,'dark')
save('mochila')
# trastero 3,6 x 4,4: almacén. Puerta en el lado -X (en Blender y = -z de Godot), hueco en y = -.75
W_,D_=3.6,4.4
for s in(-1,1): box((W_,.10,2.3),(0,s*D_/2,1.15),'T_shed',.01)
box((.10,D_,2.3),(W_/2,0,1.15),'T_shed',.01); box((.10,.90,2.3),(-W_/2,-1.75,1.15),'T_shed',.01); box((.10,2.40,2.3),(-W_/2,1.0,1.15),'T_shed',.01); box((.10,1.12,.30),(-W_/2,-.75,2.15),'T_shed',.01)
for x in(-1,1):
    for y in(-1,1): box((.14,.14,2.35),(x*W_/2,y*D_/2,1.17),'T_dark',.01)
for s in(-1,1): link(mesh([(-2.1,s*2.6,2.02),(2.1,s*2.6,2.02),(2.1,0,3.25),(-2.1,0,3.25),(-2.1,s*2.6,1.94),(2.1,s*2.6,1.94),(2.1,0,3.17),(-2.1,0,3.17)],[(0,1,2,3) if s<0 else (3,2,1,0),(7,6,5,4) if s<0 else (4,5,6,7),(0,4,5,1),(1,5,6,2),(3,7,4,0)]),'tj','T_roofcap')
for s in(-1,1): link(mesh([(s*1.85,-2.35,2.05),(s*1.85,2.35,2.05),(s*1.85,0,3.20),(s*1.76,-2.35,2.05),(s*1.76,2.35,2.05),(s*1.76,0,3.20)],[(0,1,2) if s>0 else (2,1,0),(5,4,3) if s>0 else (3,4,5)]),'g','T_shed')
save('trastero')
rg=random.Random(4)
for y in(-.165,.165):
    for z in(.05,.14,.23): box((.5,.014,.07),(0,y,z),'T_oak',.003)
for x in(-.243,.243):
    for z in(.05,.14,.23): box((.014,.33,.07),(x,0,z),'T_oak',.003)
for x in(-.225,.225):
    for y in(-.15,.15): box((.03,.03,.27),(x,y,.14),'T_oak',.003)
box((.46,.30,.14),(0,0,.10),'lemon',.03)
for i in range(24): lathe([(1e-5,-.060),(.028,-.050),(.043,-.012),(.043,.012),(.028,.050),(1e-5,.066)],(-.185+(i%6)*.074,-.105+(i//6)*.070,.205+rg.uniform(0,.03)),'lemon',9,(rg.uniform(60,120),rg.uniform(-40,40),rg.uniform(0,180)))
save('caja_limones')
for n,c in(('sirope1','verde'),('sirope2','roja'),('sirope3','oro')):
    lathe([(.036,0),(.040,.01),(.040,.15),(.016,.20),(.016,.235)],(0,0,0),c,18); lathe([(.0405,.05),(.0405,.12)],(0,0,0),'cream',18); cyl(.019,.03,(0,0,.25),'dark',n=12); save(n)
for i in range(5): box((.05,.205,1.95),(0,.11+i*.212,.99),'T_dark',.008)
for z in(.35,1.6): box((.03,1.02,.12),(-.035,.53,z),'T_oak',.006)
box((.06,.10,.14),(-.05,.95,1.0),'brass',.01); save('trastero_puerta')
def shop(n,wall,col):
    W,D,H=8.0,6.0,3.3; box((W,.16,H),(0,D/2,H/2),wall,.02)
    for s in(-1,1): box((.16,D,H),(s*W/2,0,H/2),wall,.02); box((1.3,.18,H),(s*(W/2-.65),-D/2,H/2),wall,.02)
    box((W+.3,D+.3,.22),(0,0,H+.11),'T_concrete',.03); box((W+.36,.30,.95),(0,-D/2-.05,H-.10),col,.03); box((W,D,.06),(0,0,.0),'T_oak',.005); box((5.4,.14,.12),(0,-D/2,2.36),'T_dark',.01)
    for i in range(18): x=-2.72+i*.32; box((.33,1.15,.03),(x,-D/2-.55,2.62),col if i%2 else 'white',.004,(18,0,0))
    box((3.4,.70,1.0),(0,.9,.5),'T_oak',.02); box((3.6,.82,.06),(0,.9,1.03),'T_dark',.012); box((.34,.30,.22),(1.2,.9,1.17),'dark',.02); box((.28,.02,.14),(1.2,.74,1.20),'crt',.004)
    for s in(-1,1):
        for z in(.5,1.15,1.8): box((.42,3.6,.05),(s*3.65,.4,z),'T_oak',.006)
        for y in(-1.35,.4,2.15): box((.40,.05,2.1),(s*3.65,y,1.05),'T_dark',.006)
    for z in(1.2,1.9): box((5.0,.36,.05),(0,D/2-.28,z),'T_oak',.006)
    for x in(-1.6,1.6): tube([(x,-.4,H),(x,-.4,2.75)],.008,'dark',6); lathe([(.02,0),(.20,-.15),(.19,-.15),(.018,-.01)],(x,-.4,2.75),col,20); ball(.05,(x,-.4,2.63),'light')
    save(n)
shop('tienda_jardin','T_siding2','green'); shop('tienda_hogar','T_siding4','red')
box((.16,.012,.035),(0,0,.0),'T_dark',.006); link(mesh([(.07,-.002,-.018),(.27,-.002,-.018),(.30,-.002,.012),(.07,-.002,.020),(.07,.002,-.018),(.27,.002,-.018),(.30,.002,.012),(.07,.002,.020)],[(0,1,2,3),(7,6,5,4),(0,4,5,1),(1,5,6,2),(2,6,7,3)]),'h','metal'); save('cuchillo')
lathe([(1e-5,-.045),(.032,-.032),(.045,0)],(0,0,0),'lemon',18); cyl(.044,.004,(0,0,.001),'cream'); cyl(.036,.006,(0,0,.002),'lemon_in'); save('medio_limon')
cyl(.014,.34,(0,0,.17),'T_oak'); box((.10,.012,.16),(0,0,-.05),'metal',.008); save('pala')
box((.09,.12,.09),(0,.06,0),'white',.01); tube([(0,.0,0),(0,-.10,.02)],.018,'metal_dark'); box((.11,.24,.10),(0,-.22,.03),'white',.02); cyl(.038,.03,(0,-.345,.03),'dark',(90,0,0)); ball(.012,(.035,-.345,.065),'red'); save('camara')
box((.26,.09,.20),(0,0,0),'white',.02); lathe([(.055,0),(.055,.06),(.035,.095),(1e-5,.10)],(0,0,.10),'can',18); box((.14,.01,.05),(0,-.046,-.03),'crt',.004); save('alarma')
# --- llave
tube(arc((0,0,.30),.075,-90,270,26),.017,'brass'); cyl(.018,.26,(0,0,.10),'brass'); box((.075,.022,.03),(.045,0,.01),'brass',.004); box((.055,.022,.03),(.035,0,.065),'brass',.004); cyl(.027,.03,(0,0,.205),'brass'); save('llave')
# --- calle y muebles
random.seed(4)
def pine(n,h,layers,w):
    cyl(.11,h*.2,(0,0,h*.1),'T_bark',n=8,r2=.09)
    for k in range(layers):
        q=k/(layers-1); z=h*(.14+.70*q); R=w*(1-q)**.85+.12; H=h*.30*(1-.35*q); seg=11; v=[(0,0,z+H)];f=[]
        for i in range(seg*2):
            a=math.pi*i/seg+k*.7; rr=R*((1.0 if i%2 else .66)*random.uniform(.92,1.08)); v.append((rr*math.cos(a),rr*math.sin(a),z-(.16*h/6 if i%2 else 0)))
        v.append((0,0,z+H*.18))
        for i in range(seg*2): f.append((0,1+i,1+(i+1)%(seg*2))); f.append((len(v)-1,1+(i+1)%(seg*2),1+i))
        link(mesh(v,f),'c','pine' if k%2 else 'pine2')
    save(n)
pine('pino',6.4,7,1.55); pine('pino2',5.0,6,1.45)
lathe([(.13,0),(.13,.05),(.09,.06),(.09,.42),(.125,.44),(.125,.49),(.10,.50),(.085,.60),(.03,.67),(.03,.70),(1e-5,.70)],(0,0,0),'hydrant',18)
for s in(-1,1): cyl(.045,.09,(s*.12,0,.33),'hydrant',(0,90,0),12); cyl(.055,.02,(s*.165,0,.33),'hydrant',(0,90,0),6)
cyl(.055,.09,(0,-.12,.33),'hydrant',(90,0,0),12); save('hidrante')
cyl(.13,7.4,(0,0,3.7),'T_bark',n=9,r2=.10); box((1.9,.10,.12),(0,0,6.9),'T_bark',.01)
for x in(-.8,0,.8): cyl(.035,.12,(x,0,7.02),'grey',n=8)
save('poste')
lathe([(.21,0),(.25,.62),(.26,.62)],(0,0,0),'grey',20)
for i in range(10): a=2*math.pi*i/10; tube([(.216*math.cos(a),.216*math.sin(a),.03),(.252*math.cos(a),.252*math.sin(a),.60)],.010,'metal_dark',6)
lathe([(.27,0),(.27,.03),(.20,.09),(1e-5,.12)],(0,0,.62),'metal_dark',20); tube(arc((0,0,.72),.06,0,180,8),.010,'metal_dark',6); save('papelera')
def seat(w,n,pil):
    box((w,.92,.20),(0,0,.20),'cushion2',.05); box((w,.22,.62),(0,.36,.56),'cushion',.08,(-8,0,0))
    for s in(-1,1): box((.20,.92,.40),(s*(w/2-.02),0,.42),'cushion',.08)
    k=(w-.26)/n
    for i in range(n): x=-(w-.26)/2+k*(i+.5); box((k-.015,.66,.17),(x,-.08,.37),'cushion',.055); box((k-.03,.17,.44),(x,.24,.64),'cushion',.07,(-12,0,0))
    for x,a in pil: box((.38,.13,.36),(x,.10,.62),'pillow',.06,(-20,0,a))
    for x in(-w/2+.08,w/2-.08):
        for y in(-.36,.36): cyl(.028,.11,(x,y,.055),'T_dark',n=8)
seat(2.15,3,[(-.78,12),(.80,-14)]); save('sofa'); seat(.98,1,[]); save('sillon')
box((1.15,.62,.05),(0,0,.41),'T_oak',.012); box((.98,.46,.03),(0,0,.15),'T_oak',.008)
for x in(-.51,.51):
    for y in(-.25,.25): box((.055,.055,.39),(x,y,.195),'T_oak',.008)
box((.24,.17,.03),(.28,.05,.45),'pic2',.004,(0,0,12)); lathe([(.034,0),(.040,.085),(.034,.085),(.030,.01)],(-.26,-.06,.436),'white',14); save('mesita')
box((1.5,.42,.46),(0,0,.33),'T_dark',.015)
for x in(-.36,.36): box((.70,.02,.40),(x,-.215,.33),'T_oak',.008); ball(.016,(x+(-.28 if x>0 else .28),-.235,.33),'brass')
for x in(-.68,.68): box((.05,.36,.10),(x,0,.05),'T_dark',.006)
box((1.05,.05,.62),(0,.02,.92),'dark',.012); box((.98,.01,.55),(0,-.008,.92),'metal_dark',.004); box((.34,.18,.03),(0,.02,.575),'dark',.006); save('mueble_tv')
lathe([(.13,0),(.17,.28),(.18,.28),(.15,.27)],(0,0,0),'terracotta',18); lathe([(.155,.25),(1e-5,.26)],(0,0,0),'T_soil',16)
r_=random.Random(3)
for i in range(13):
    a=i*2.4; l=r_.uniform(.45,.80); ln=r_.uniform(.16,.34); p=[Vector((0,0,.25)),Vector((math.cos(a)*ln*.4,math.sin(a)*ln*.4,.25+l*.7)),Vector((math.cos(a)*ln,math.sin(a)*ln,.25+l))]; tube(p,.007,'leafy',5); d=Vector((math.cos(a),math.sin(a),-.15)).normalized(); s=Vector((-math.sin(a),math.cos(a),0)); q=p[2]; L=.30; v=[q,q+d*L*.4+s*.085+Vector((0,0,.03)),q+d*L,q+d*L*.4-s*.085+Vector((0,0,.03)),q+d*L*.45]
    link(mesh([tuple(x) for x in v],[(0,4,1),(1,4,2),(0,3,4),(3,2,4),(0,1,4),(1,2,4),(0,4,3),(3,4,2)]),'l','leafy')
save('planta')
cyl(.15,.03,(0,0,.015),'metal_dark',n=20); cyl(.014,1.45,(0,0,.74),'metal_dark',n=8); lathe([(.21,0),(.13,.30),(.128,.30),(.205,.0)],(0,0,1.36),'cream',22); ball(.06,(0,0,1.46),'light'); save('lampara')
for n,w,h,c in(('cuadro1',.74,.52,'pic1'),('cuadro2',.44,.60,'pic2')):
    box((w,.03,h),(0,0,0),'T_dark',.008); box((w-.09,.012,h-.09),(0,-.014,0),'cream',.002); box((w-.20,.008,h-.20),(0,-.020,0),c,.001)
    if n=='cuadro1': ball(.055,(.13,-.022,.06),'pillow',(1,.1,1)); link(mesh([(-.25,-.026,-.15),(.02,-.026,.07),(.26,-.026,-.15)],[(0,2,1)]),'m','teal')
    else: ball(.10,(0,-.022,.02),'lemon',(1,.08,1.15)); link(mesh([(0,-.030,.13),(.09,-.030,.17),(.02,-.030,.10)],[(0,2,1),(0,1,2)]),'m','leafy')
    save(n)
box((.44,.44,.045),(0,0,.45),'T_oak',.012)
for x in(-.18,.18): box((.045,.045,.44),(x,-.18,.22),'T_oak',.008); box((.045,.045,.92),(x,.19,.46),'T_oak',.008)
for z in(.62,.74,.86): box((.36,.025,.07),(0,.19,z),'T_oak',.008)
save('silla')
for y in(-.16,0,.16): box((1.6,.13,.045),(0,y,.44),'T_oak',.01)
for z in(.62,.78): box((1.6,.04,.12),(0,.25,z),'T_oak',.01,(-8,0,0))
for x in(-.62,.62): box((.06,.44,.05),(x,0,.40),'metal_dark',.008); box((.06,.05,.40),(x,-.18,.20),'metal_dark',.008); box((.06,.05,.86),(x,.22,.43),'metal_dark',.008)
save('banco')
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
house('casa','T_siding1','white','green'); house('casa2','T_siding2','white','red',13,7,3,True); house('casa3','T_siding3','white','T_dark',11); house('casa4','T_siding4','cream','blue',13,7,3,True)

# --- casa propia, móvil y tiendas (versión 9)
C.update({'sheet':(.86,.84,.80,.8,0),'blanket':(.10,.30,.50,.85,0),'water':(.05,.42,.62,.08,0),'tile':(.55,.80,.86,.4,0),'purple':(.28,.08,.45,.5,0),'pink':(.90,.25,.45,.5,0),'burlap':(.50,.37,.20,.9,0)})
box((1.35,2.0,.20),(0,0,.10),'sheet',.05); box((.62,.36,.12),(0,.72,.25),'white',.05); box((1.38,1.25,.07),(0,-.36,.21),'blanket',.03); save('colchon')
box((1.75,2.1,.26),(0,0,.24),'T_oak',.02); box((1.85,.10,1.15),(0,1.06,.58),'T_dark',.03); box((1.62,2.0,.24),(0,-.02,.48),'sheet',.06)
for s in(-1,1): box((.66,.40,.15),(s*.40,.72,.66),'white',.06); [box((.10,.10,.14),(s*.78,y,.06),'T_dark',.01) for y in(-.95,.95)]
box((1.68,1.35,.10),(0,-.36,.60),'blanket',.04); box((1.69,.26,.105),(0,.24,.61),'pillow',.03); save('cama')
for i,x in enumerate((-1.2,-.4,.4,1.2)):
    box((.79,.60,.86),(x,0,.45),'cream' if i!=1 else 'white',.012); 
    if i!=1: box((.70,.02,.70),(x,-.305,.47),'teal',.01); tube([(x+.24,-.34,.62),(x+.24,-.34,.76)],.012,'brass')
box((3.24,.66,.05),(0,-.01,.905),'T_dark',.01); box((.62,.02,.42),(-.4,-.31,.42),'dark',.01); tube([(-.66,-.35,.70),(-.14,-.35,.70)],.012,'metal')
for a in(-.55,-.25):
    for b in(-.14,.14): cyl(.085,.012,(a,b,.94),'metal_dark')
box((.56,.40,.02),(.4,0,.935),'metal',.01); tube([(.4,.22,.93),(.4,.22,1.20)]+arc((.4,.12,1.20),.10,0,180,8,'yz'),.014,'chrome')
for i in(-1.2,.4,1.2): box((.79,.34,.62),(i,.14,1.85),'cream',.012); box((.70,.02,.52),(i,-.035,1.85),'teal',.01)
box((.80,.40,.30),(-.4,.10,1.72),'metal',.03); box((.66,.55,1.95),(2.0,0,.98),'white',.05); box((.02,.03,.40),(1.76,-.29,1.3),'metal',.005); box((.66,.01,.012),(2.0,-.277,.78),'grey',.002); save('cocina')
rg=random.Random(8)
for s in(-1,1): box((.05,.32,2.0),(s*.62,0,1.0),'T_dark',.008)
box((1.2,.02,2.0),(0,.15,1.0),'T_oak',.004)
for z in(.06,.52,.98,1.44,1.96): box((1.24,.32,.04),(0,0,z),'T_dark',.006)
for z in(.08,.54,1.00,1.46):
    x=-.56
    while x<.50:
        w=rg.uniform(.03,.065); h=rg.uniform(.24,.36); 
        if rg.random()<.86: box((w,.20,h),(x+w/2,.0,z+h/2),rg.choice(['red','teal','yellow','blue','green','cream','orange','purple']),.004)
        x+=w+.004
save('libreria')
box((1.25,.45,.75),(0,0,.375),'T_dark',.015); box((1.20,.40,.52),(0,0,1.04),'clear',.01); box((1.16,.36,.40),(0,0,1.0),'water',.01); box((1.16,.36,.06),(0,0,.80),'cream',.01); box((1.25,.45,.05),(0,0,1.32),'dark',.01)
for x,z,c in((-.35,1.02,'orange'),(.12,.95,'yellow'),(.38,1.10,'pink'),(-.05,1.13,'orange')): ball(.055,(x,-.19,z),c,(1.3,.5,.9)); lathe([(.045,0),(1e-5,.07)],(x-.11,-.19,z),c,4,(0,90,0))
for x in(-.48,-.42,.22,.52): tube([(x,-.12,.82),(x+.03,-.12,.95),(x-.01,-.12,1.10)],.014,'verde')
save('acuario')
box((.72,.62,.85),(0,.05,.425),'purple',.02); box((.72,.36,1.80),(0,.18,.90),'purple',.02); box((.60,.03,.46),(0,-.02,1.28),'crt',.01,(-12,0,0)); box((.70,.40,.08),(0,-.16,.92),'dark',.02,(10,0,0)); box((.72,.44,.26),(0,.02,1.78),'yellow',.03)
tube([(-.18,-.20,.95),(-.18,-.22,1.08)],.012,'metal'); ball(.035,(-.18,-.22,1.09),'red')
for i,c in enumerate(('red','oro','verde','azul')): cyl(.028,.03,(.02+(i%2)*.10,-.24+(i//2)*.09,.985),c)
for s in(-1,1): box((.03,.66,.86),(s*.37,.04,1.36),'pink',.01)
save('recreativa')
box((1.5,.85,.06),(0,0,.76),'T_oak',.015)
for a in(-.65,.65):
    for b in(-.33,.33): box((.07,.07,.74),(a,b,.37),'T_dark',.008)
lathe([(.05,0),(.15,.06),(.16,.075),(.14,.07),(.04,.015)],(0,0,.79),'teal',20)
for a in(0,120,240): ball(.045,(.055*math.cos(math.radians(a)),.055*math.sin(math.radians(a)),.875),'lemon')
save('mesa_comedor')
for s in(-1,1): box((5.2,.34,.12),(0,s*1.47,.06),'cream',.03); box((.34,3.28,.12),(s*2.43,0,.06),'cream',.03)
box((4.54,2.62,.02),(0,0,.045),'tile',.002); box((4.54,2.62,.03),(0,0,.075),'water',.002)
for s in(-1,1): tube([(1.95,s*.22,.02),(1.95,s*.22,.70)]+[(2.05+.25*k/6,s*.22,.70+.10*math.sin(math.pi*k/6)) for k in range(7)]+[(2.45,s*.22,.10)],.022,'chrome')
lathe([(.24,-.05),(.31,0),(.24,.05),(.17,0),(.24,-.05)],(-1.1,.4,.13),'pink',22); save('piscina')
cyl(.33,.22,(0,0,.80),'can',n=24,r2=.36); ball(.36,(0,0,.93),'can',(1,1,.75)); cyl(.03,.10,(0,0,1.24),'T_dark')
for a in(20,140,260): c,s=math.cos(math.radians(a)),math.sin(math.radians(a)); tube([(c*.22,s*.22,.72),(c*.36,s*.36,0)],.018,'metal_dark')
box((.50,.36,.03),(.62,0,.80),'T_oak',.01); tube([(.80,0,.80),(.80,0,0)],.02,'metal_dark'); save('barbacoa')
lathe([(.13,0),(.15,.10),(.11,.30),(.08,.34)],(0,0,0),'blue',18); ball(.10,(0,0,.40),'carton'); lathe([(.115,0),(.07,.14),(1e-5,.34)],(0,0,.43),'red',18); lathe([(1e-5,-.20),(.05,-.12),(.085,0)],(0,-.05,.38),'white',14); ball(.025,(0,-.105,.41),'pillow'); box((.24,.03,.03),(0,-.13,.16),'dark',.004); save('gnomo')
box((.074,.010,.150),(0,0,.075),'dark',.004); box((.066,.002,.130),(0,-.0058,.077),'crt',.001); box((.02,.004,.02),(.018,.006,.128),'grey',.003); save('movil')
for x in(-.45,.45): box((.07,.07,1.55),(x,0,.775),'white',.008)
box((1.25,.05,.72),(0,-.05,1.22),'red',.01); box((1.17,.02,.64),(0,-.08,1.22),'white',.005); save('cartel_venta')
for s in(-1,1): box((.11,.30,.035),(s*.08,0,.018),'white',.012); box((.10,.26,.07),(s*.08,.01,.065),'red',.03); box((.095,.12,.08),(s*.08,.075,.12),'red',.03); box((.06,.10,.02),(s*.08,-.03,.105),'white',.006)
save('zapatillas')
box((.17,.80,.05),(0,0,.12),'dark',.015); tube([(0,-.40,.10),(0,-.33,1.02)],.022,'metal'); tube([(-.24,-.33,1.02),(.24,-.33,1.02)],.017,'dark'); box((.09,.05,.05),(0,-.35,1.05),'crt',.01)
for y in(-.43,.40): cyl(.095,.05,(0,y,.095),'rubber',(0,90,0),20); cyl(.045,.054,(0,y,.095),'verde',(0,90,0),14)
save('patinete')
lathe([(.20,0),(.24,.08),(.23,.42),(.12,.54),(.15,.60)],(0,0,0),'burlap',16,scale=(1.15,.7,1)); box((.24,.02,.20),(0,-.165,.27),'green',.004); save('saco')
for i,(d,z) in enumerate(((1.05,.28),(.70,.56),(.35,.84))): box((1.7,d,.05),(0,.52-d/2,z),'T_oak',.008); box((1.7,.03,.26),(0,.52-d+.015,z-.14),'T_dark',.006)
for s in(-1,1): box((.05,1.0,.28),(s*.84,.0,.14),'T_dark',.006); box((.05,.66,.30),(s*.84,.18,.42),'T_dark',.006); box((.05,.33,.30),(s*.84,.35,.70),'T_dark',.006)
save('expositor')

# --- planta secreta, libro, jarra especial y casa nueva (versión 10)
C['sol']=(1.0,.38,.02,.4,0); PL=PL+('sol',); SH['sol']=('redonda','luna'); SH['blanco']=('fina','nube')
def plant_(n,a,b): plant(n,a,b)
plant_('sol','sol','oro')
bag(0,0,0,'sol'); ball(.026,(.014,-.010,.055),'oro',(1,.7,.9),10); save('b_sol')
rg=random.Random(5)
for i in range(7): g=i*2.4; leafm((0,0,.012+.004*i),(math.cos(g),math.sin(g),.12),.12,.032,'redonda' if i%2 else 'punta',droop=.1)
bloom((-.022,0,.045),'luna','sol',.62,rg); bloom((.035,.015,.04),'gota','oro',.55,rg); save('h_sol')
box((.30,.40,.035),(0,0,.018),'red',.01); box((.28,.38,.05),(.006,0,.035),'cream',.004); box((.30,.40,.012),(0,0,.064),'red',.004); box((.13,.17,.004),(0,.03,.071),'oro',.004); ball(.035,(0,.03,.074),'lemon',(1,1.3,.25)); box((.02,.10,.003),(.10,-.23,.05),'oro',.002); save('libro')
lathe([(.075,0),(.085,.02),(.085,.20),(.06,.26),(.07,.31)],(0,0,0),'clear',24); lathe([(.078,.01),(.078,.19)],(0,0,0),'pink',24); cyl(.077,.004,(0,0,.19),'pink'); tube([(.085,0,.05),(.15,0,.08),(.15,0,.19),(.082,0,.22)],.012,'clear'); save('jarra_especial')
box((.62,.44,.06),(0,0,.86),'T_oak',.01)
for x in(-.26,.26):
    for y in(-.17,.17): box((.05,.05,.84),(x,y,.42),'T_dark',.006)
box((.56,.38,.03),(0,0,.30),'T_oak',.006); box((.60,.02,.20),(0,-.215,.72),'purple',.004); save('mesita_especial')
house('casa5','T_siding4','white','red')

# --- bancales de sabores
C.update({'berry':(.80,.03,.06,.35,0),'rasp':(.70,.03,.22,.45,0),'mint':(.12,.42,.14,.7,0)})
for n in('menta','fresa','frambuesa'):
    rg=random.Random(len(n))
    for s in(-1,1): box((.96,.05,.30),(0,s*.24,.15),'T_oak',.008); box((.05,.50,.30),(s*.46,0,.15),'T_oak',.008)
    box((.90,.45,.04),(0,0,.27),'T_soil',.005)
    for i in range(16 if n!='frambuesa' else 9):
        x=-.36+(i%(8 if n!='frambuesa' else 5))*(.103 if n!='frambuesa' else .18); y=(-.11 if i<(8 if n!='frambuesa' else 5) else .11)+rg.uniform(-.02,.02); h={'menta':.24,'fresa':.10,'frambuesa':.46}[n]*rg.uniform(.8,1.15)
        tube([(x,y,.28),(x+rg.uniform(-.03,.03),y,.28+h)],.006,'stem',5)
        for k in range(6 if n!='frambuesa' else 9): a=k*2.4+i; q=.35+.65*k/8; leafm((x,y,.28+h*q),(math.cos(a),math.sin(a),.5),.10 if n!='menta' else .075,.030,'redonda' if n!='menta' else 'ancha','mint' if n=='menta' else 'leafd',.2)
        if n!='menta':
            for k in range(2 if n=='fresa' else 4):
                a=k*2.1+i; p=(x+.075*math.cos(a),y+.075*math.sin(a),.28+h*(.55+.12*k)+.02)
                if n=='fresa': lathe([(1e-5,-.045),(.018,-.025),(.030,.005),(.020,.022),(1e-5,.024)],p,'berry',10); lathe([(.024,.0),(1e-5,.010)],(p[0],p[1],p[2]+.022),'mint',5)
                else: ball(.022,p,'rasp',(1,1,1.2),8)
    save('mata_'+n)

# --- minijuego de embolsar y máquinas del sótano (versión 11)
box((.17,.21,.006),(0,-.01,.003),'clear',.002); box((.17,.21,.002),(0,-.01,.001),'cup',.001)
for s in(-1,1): box((.006,.21,.010),(s*.085,-.01,.005),'cup',.002)
box((.17,.008,.010),(0,-.115,.005),'cup',.002); box((.18,.022,.012),(0,.105,.006),'blue',.004); save('bolsa_abierta')
box((.09,.14,.05),(0,0,.035),'red',.02); box((.03,.10,.03),(0,0,.075),'dark',.012); box((.10,.02,.02),(0,-.075,.012),'chrome',.004); save('selladora')
box((.62,.56,.80),(0,0,.42),'teal',.03); box((.64,.58,.05),(0,0,.03),'dark',.01); lathe([(.10,.82),(.12,.90),(.25,1.12),(.26,1.14),(.24,1.13),(.10,.92)],(0,.05,0),'metal',24)
box((.40,.03,.22),(0,-.285,.60),'dark',.01); box((.34,.012,.10),(-.0,-.302,.64),'crt',.003)
for i,c in enumerate(('red','oro','verde')): cyl(.02,.02,(-.10+i*.10,-.305,.53),c,(90,0,0),12)
box((.34,.10,.16),(0,-.27,.30),'dark',.01); box((.30,.34,.03),(0,-.42,.20),'rubber',.01)
for s in(-1,1): box((.03,.34,.06),(s*.165,-.42,.21),'metal',.006); box((.03,.03,.18),(s*.15,-.56,.09),'metal_dark',.005)
save('embolsadora')
ball(.11,(0,0,0),'yellow',(1.15,1.15,.7)); cyl(.075,.02,(0,0,.075),'dark'); ball(.035,(0,-.105,.01),'crt',(1,.6,1))
for sx in(-1,1):
    for sy in(-1,1): tube([(sx*.07,sy*.07,.03),(sx*.17,sy*.17,.06)],.010,'dark'); cyl(.012,.04,(sx*.17,sy*.17,.075),'metal_dark',n=8); cyl(.085,.004,(sx*.17,sy*.17,.097),'glass',n=20)
tube([(0,0,-.07),(0,0,-.14)],.012,'metal_dark')
for s in(-1,1): box((.012,.018,.11),(s*.018,0,-.19),'chrome',.003,(0,s*14,0)); tube(arc((s*.022,0,-.13),.018,0,360,12),.005,'red')
save('dron')

# --- ropa, juguetes, estilos del puesto, lavandería y secretos (versión 12)
C.update({'straw2':(.86,.66,.28,.85,0),'sand':(.86,.72,.44,.95,0),'neon':(1.0,.12,.45,.3,0),'neon2':(.10,.80,1.0,.3,0),'bill5':(.10,.24,.15,.8,0),'bill10':(.48,.08,.05,.8,0),'bill20':(.04,.13,.42,.8,0),'bill50':(.55,.24,.02,.8,0),'glowp':(.65,.25,1.0,.4,0)}); PL=PL+('neon','neon2','glowp')
# gorros: origen en lo alto de la cabeza
lathe([(.185,-.05),(.180,.03),(.13,.10),(1e-5,.125)],(0,0,0),'lemon',24); box((.22,.16,.018),(0,-.23,-.035),'green',.012); ball(.02,(0,0,.128),'green'); save('g_gorra')
lathe([(.36,-.05),(.37,-.035),(.20,-.015),(.18,.09),(.10,.13),(1e-5,.135)],(0,0,0),'straw2',26); lathe([(.196,-.012),(.192,.03)],(0,0,0),'red',26); save('g_paja')
lathe([(.180,-.04),(.185,.04),(.172,.04),(.168,-.04)],(0,0,0),'oro',24)
for i in range(8): a=i*math.pi/4; lathe([(.036,0),(1e-5,.10)],(.178*math.cos(a),.178*math.sin(a),.035),'oro',4); ball(.018,(.187*math.cos(a),.187*math.sin(a),0),'red' if i%2 else 'azul')
save('g_corona')
for s in(-1,1): box((.115,.02,.075),(s*.068,-.0,0),'dark',.018); box((.012,.18,.016),(s*.135,.09,.01),'neon',.004); box((.125,.012,.085),(s*.068,.006,0),'neon',.02)
box((.03,.016,.014),(0,0,.015),'neon',.004); save('g_gafas')
lathe([(1e-5,-.40),(.10,-.36),(.27,-.22),(.35,0),(.33,.18),(.20,.31),(.12,.34)],(0,0,0),'lemon',28); save('g_limon')
box((.05,.26,.075),(0,-.07,.02),'neon2',.02); box((.045,.07,.13),(0,.04,-.055),'oro',.015); lathe([(.045,0),(.05,.03),(.05,.10),(.03,.13)],(0,.0,.055),'clear',16); lathe([(.044,.0),(.046,.08)],(0,0,.057),'water',16); cyl(.016,.07,(0,-.225,.03),'neon',(90,0,0),12); save('pistola_agua')
lathe([(.020,0),(.022,.02),(.018,.04),(.020,.20),(.045,.42),(.052,.60),(.045,.68),(1e-5,.70)],(0,0,0),'pink',18); lathe([(.021,.04),(.021,.17)],(0,0,0),'dark',14); save('bate')
# estilos
cyl(.03,2.3,(0,0,1.15),'white'); n=10
for i in range(n):
    a0,a1=2*math.pi*i/n,2*math.pi*(i+1)/n; link(mesh([(0,0,2.45),(1.25*math.cos(a0),1.25*math.sin(a0),2.02),(1.25*math.cos(a1),1.25*math.sin(a1),2.02),(0,0,2.42),(1.25*math.cos(a0),1.25*math.sin(a0),1.99),(1.25*math.cos(a1),1.25*math.sin(a1),1.99)],[(0,1,2),(5,4,3),(1,4,5,2)]),'g','red' if i%2 else 'white')
lathe([(.95,0),(.85,.05),(.5,.10),(1e-5,.12)],(0,0,0),'sand',26); ball(.17,(.75,-.35,.17),'red'); ball(.172,(.75,-.35,.17),'white',(1,.4,1)); save('e_playa')
box((.80,.55,1.05),(0,0,.525),'T_dark',.05); lathe([(.40,-.27),(.40,.27)],(0,0,1.05),'T_dark',30,(90,0,0)); box((.60,.02,.42),(0,-.285,.42),'metal',.02)
for i,c in enumerate(('neon','oro','neon2')): tube(arc((0,-.29,1.02),.20+i*.075,0,180,18),.022,c); [box((.045,.03,.42),(s*(.20+i*.075),-.285,.80),c,.01) for s in(-1,1)]
for i in range(8): box((.05,.02,.05),(-.20+i*.057,-.295,.70),'cream' if i%2 else 'red',.006)
save('e_retro')
cols=('red','azul','oro','verde','neon')
for i in range(9): a=i*2.4; r=.08+.05*(i%4); z=1.55+.13*(i%5); x,y=r*2.2*math.cos(a),r*2.2*math.sin(a); ball(.13,(x,y,z),cols[i%5],(1,1,1.18)); tube([(x,y,z-.15),(x*.3,y*.3,.9),(0,0,.12)],.004,'white',5)
lathe([(.12,0),(.14,.10),(.05,.14)],(0,0,0),'purple',16); save('e_fiesta')
for x,y,h,r,c in((0,0,.95,.42,'red'),(.42,-.20,.55,.26,'glowp'),(-.38,-.12,.42,.22,'azul'),(.12,-.48,.28,.15,'glowp')):
    lathe([(r*.30,0),(r*.22,h*.5),(r*.26,h)],(x,y,0),'cream',16); lathe([(r,h-.02),(r*.92,h+r*.28),(r*.55,h+r*.62),(1e-5,h+r*.74)],(x,y,0),c,22); lathe([(r*.98,h-.02),(r*.24,h+.02)],(x,y,0),'cream',22)
    for k in range(6): a=k*2.4; q=.35+.09*(k%5); ball(r*.09,(x+r*q*math.cos(a),y+r*q*math.sin(a),h+r*(.72-.62*q*q)),'white',(1,1,.5),8)
save('e_magico')
# lavadora de billetes
box((.72,.68,.92),(0,0,.47),'white',.04); lathe([(.24,0),(.25,.03),(.20,.05),(.20,.0)],(0,-.335,.46),'chrome',28,(90,0,0)); cyl(.195,.02,(0,-.345,.46),'glass',(90,0,0),26); box((.66,.02,.14),(0,-.345,.84),'grey',.01); cyl(.035,.04,(.22,-.36,.84),'dark',(90,0,0),16); box((.16,.012,.06),(-.18,-.358,.84),'crt',.003)
box((.70,.60,.20),(0,.02,1.05),'T_oak',.02); save('lavadora')
for n_ in('5','10','20','50'):
    box((.155,.082,.003),(0,0,.0015),'bill'+n_,.001); box((.060,.052,.0036),(-.03,0,.0018),'cream',.001); cyl(.024,.0044,(-.03,0,.0022),'bill'+n_,n=18); box((.055,.010,.0044),(.038,.014,.0022),'cream',.0005); box((.055,.010,.0044),(.038,-.012,.0022),'cream',.0005); save('billete'+n_)
box((.10,.064,.014),(0,0,.007),'dark',.004); box((.084,.034,.016),(0,.006,.008),'cream',.002)
for s in(-1,1): cyl(.009,.018,(s*.022,.004,.009),'dark',n=12)
save('cinta')
box((.52,.10,.52),(0,0,0),'steel',.02); box((.44,.04,.44),(0,-.05,0),'metal',.02); cyl(.07,.05,(.06,-.09,0),'dark',(90,0,0),20); cyl(.055,.02,(.06,-.12,0),'chrome',(90,0,0),20); box((.03,.05,.12),(-.12,-.09,0),'chrome',.008); save('caja_fuerte')
box((.18,.004,.24),(0,0,.12),'carton',.002); box((.15,.006,.20),(0,-.001,.12),'azul',.002); ball(.05,(0,-.004,.13),'oro',(1,.1,1)); box((.18,.007,.03),(0,-.002,.19),'white',.002); save('sobre')

# --- taller: piezas de la cadena (versión 14). Todas entran por detrás (+Y) y sacan por delante (-Y). Casilla de 1 m.
def belt_(z=.42):
    box((.62,1.0,.06),(0,0,z),'rubber',.004)
    for s in(-1,1): box((.05,1.0,.12),(s*.335,0,z+.01),'metal',.008); [box((.06,.06,z-.05),(s*.33,y,(z-.05)/2),'metal_dark',.006) for y in(-.42,.42)]
belt_()
for k in(-.25,.25): link(mesh([(-.13,k+.10,.453),(0,k-.06,.453),(.13,k+.10,.453),(0,k+.0,.453)],[(0,1,3),(3,1,2),(3,1,0),(2,1,3)]),'fl','yellow')
save('f_cinta')
def body(c,h=1.15): box((.92,.70,.36),(0,.0,.20),'metal_dark',.02); belt_(); box((.90,.52,h-.62),(0,0,.62+(h-.62)/2),c,.05); box((.66,.54,.22),(0,0,.60),'dark',.01)
belt_(); lathe([(.12,.60),(.14,.72),(.44,1.25),(.46,1.27),(.43,1.26),(.12,.74)],(0,.10,0),'lemon',4,(0,0,45)); box((.30,.30,.12),(0,.10,.56),'dark',.01)
for x,y in((-.30,-.18),(.30,-.18),(-.30,.38),(.30,.38)): box((.05,.05,1.05),(x,y,.53),'metal_dark',.006)
for i in range(14): ball(.075,(.17*math.cos(i*2.4)*(.4+i%3*.4),.10+.17*math.sin(i*2.4)*(.4+i%3*.4),1.20+.03*(i%3)),'lemon',(1,1.25,1),10)
save('f_tolva')
body('oro',1.25); cyl(.10,.34,(0,0,1.36),'chrome'); cyl(.17,.06,(0,0,1.50),'metal_dark'); ball(.10,(0,-.27,.98),'lemon',(1,.35,1.2)); save('f_prensa')
body('pink',1.10); lathe([(.24,1.08),(.27,1.12),(.27,1.45),(.20,1.52)],(0,0,0),'clear',24); lathe([(.25,1.11),(.25,1.32)],(0,0,0),'berry',24); cyl(.02,.34,(0,0,1.40),'metal'); cyl(.05,.05,(0,0,1.57),'dark'); save('f_mezcla')
body('azul',1.20)
for x in(-.26,0,.26): lathe([(.05,1.18),(.05,1.33),(.02,1.40),(.02,1.45)],(x,0,0),'clear',14); cyl(.024,.03,(x,0,1.46),'yellow',n=10)
save('f_embotella')
body('verde',1.05); cyl(.19,.10,(-.18,0,1.14),'cream',n=24); cyl(.06,.12,(-.18,0,1.14),'dark',n=16); cyl(.10,.10,(.22,0,1.13),'cream',n=20); save('f_etiqueta')
belt_(); box((.86,.60,.10),(0,0,.52),'purple',.02); cyl(.16,.06,(0,0,.60),'yellow',n=24)
for a in(0,120,240): c,s=math.cos(math.radians(a-90)),math.sin(math.radians(a-90)); link(mesh([(c*.14-s*.06,s*.14+c*.06,.64),(c*.30,s*.30,.64),(c*.14+s*.06,s*.14-c*.06,.64)],[(0,1,2),(2,1,0)]),'fl','white')
save('f_divisor')
box((.96,.96,.10),(0,0,.05),'metal_dark',.01); box((.90,.80,.70),(0,-.05,.45),'carton',.02); box((.70,.60,.10),(0,.0,.80),'dark',.01); box((.92,.10,.12),(0,-.42,.62),'cinta',.004); box((.36,.012,.18),(0,-.458,.40),'cream',.002); belt_(.36) if False else None; save('f_salida')
lathe([(.055,0),(.060,.02),(.060,.15),(.022,.22),(.022,.26)],(0,0,0),'clear',16); lathe([(.052,.01),(.052,.14)],(0,0,0),'juice',16); cyl(.026,.025,(0,0,.27),'yellow',n=12); save('i_botella')
lathe([(.055,0),(.060,.02),(.060,.15),(.022,.22),(.022,.26)],(0,0,0),'clear',16); lathe([(.052,.01),(.052,.14)],(0,0,0),'berry',16); cyl(.026,.025,(0,0,.27),'pink',n=12); save('i_botella_sabor')
lathe([(.0615,.045),(.0615,.12)],(0,0,0),'cream',16); lathe([(.0622,.075),(.0622,.09)],(0,0,0),'green',16); save('i_etiqueta')
lathe([(.11,0),(.13,.03),(.12,.12)],(0,0,0),'steel',18); lathe([(.105,.02),(.112,.10),(1e-5,.10)],(0,0,0),'juice',18); save('i_zumo')
lathe([(.11,0),(.13,.03),(.12,.12)],(0,0,0),'steel',18); lathe([(.105,.02),(.112,.10),(1e-5,.10)],(0,0,0),'berry',18); save('i_zumo_sabor')
for i in range(5): ball(.055,(.06*math.cos(i*1.57)*(i<4),.06*math.sin(i*1.57)*(i<4),.045+(.06 if i==4 else 0)),'lemon',(1,1.3,1),12)
save('i_limones')
box((2.7,.10,2.35),(0,0,1.17),'white',.02)
for k in range(6): box((2.5,.06,.33),(0,-.05,.25+k*.37),'metal',.02)
box((.30,.05,.06),(0,-.10,.20),'dark',.01); save('persiana')

# --- jardín trasero y fiestas (versión 18)
C.update({'bun':(.62,.33,.10,.7,0),'meat':(.17,.06,.03,.8,0),'cheese':(.95,.60,.05,.5,0)})
for s in(-1,1): box((.06,1.9,.06),(s*.32,0,.30),'white',.015); [box((.05,.05,.30),(s*.32,y,.15),'white',.01) for y in(-.85,.35)]
for i in range(9): box((.60,.10,.025),(0,-.85+i*.13,.34),'white',.008)
box((.60,.78,.05),(0,.62,.55),'white',.015,(38,0,0)); box((.52,1.15,.06),(0,-.32,.385),'teal',.03); box((.52,.76,.06),(0,.60,.60),'teal',.03,(38,0,0)); box((.40,.18,.09),(0,.82,.80),'white',.04,(38,0,0)); save('tumbona')
cyl(.03,2.3,(0,0,1.15),'white'); cyl(.26,.10,(0,0,.05),'cream',n=22); n=10
for i in range(n):
    a0,a1=2*math.pi*i/n,2*math.pi*(i+1)/n; link(mesh([(0,0,2.50),(1.35*math.cos(a0),1.35*math.sin(a0),2.05),(1.35*math.cos(a1),1.35*math.sin(a1),2.05),(0,0,2.47),(1.35*math.cos(a0),1.35*math.sin(a0),2.02),(1.35*math.cos(a1),1.35*math.sin(a1),2.02)],[(0,1,2),(5,4,3),(1,4,5,2)]),'g','teal' if i%2 else 'white')
save('sombrilla')
box((2.0,.62,.98),(0,0,.49),'T_oak',.03); box((2.16,.78,.07),(0,0,1.01),'T_dark',.02)
for x in(-.98,.98): box((.07,.07,2.3),(x,.24,1.15),'T_dark',.01)
box((2.5,1.15,.06),(0,.05,2.34),'straw2',.02,(8,0,0))
for i in range(13): box((.17,.03,.20+.05*(i%2)),(-1.18+i*.197,-.53,2.17),'straw2',.01)
for i in range(6): lathe([(.036,0),(.044,.11),(.040,.11),(.033,.01)],(-.80+i*.17,-.12,1.045),'clear',14); lathe([(.034,.01),(.040,.08)],(-.80+i*.17,-.12,1.045),'juice',14)
lathe([(.10,0),(.12,.02),(.12,.26),(.08,.33)],(.62,0,1.045),'clear',20); lathe([(.105,.02),(.105,.22)],(.62,0,1.045),'juice',20); save('barra')
box((1.25,.60,.05),(0,0,.86),'T_oak',.012)
for x in(-.55,.55):
    for y in(-.23,.23): box((.05,.05,.84),(x,y,.42),'T_dark',.006)
box((1.27,.02,.30),(0,-.30,.70),'purple',.005)
for i,c in enumerate(('azul','verde','roja','oro','sol')): lathe([(.07,0),(.10,.05),(.09,.05)],(-.46+i*.23,0,.885),'cream',16); ball(.055,(-.46+i*.23,0,.955),c,(1,1,.8),10)
save('mesa_flores')
lathe([(.055,0),(.062,.012),(.060,.022)],(0,0,0),'bun',18); lathe([(.064,.022),(.064,.036)],(0,0,0),'meat',18); box((.11,.11,.005),(0,0,.039),'cheese',.001,(0,0,20)); lathe([(.068,.042),(.066,.046)],(0,0,0),'verde',18); lathe([(.062,.046),(.058,.070),(.035,.086),(1e-5,.090)],(0,0,0),'bun',18); save('hamburguesa')
lathe([(.34,-.12),(.45,0),(.34,.12),(.23,0),(.34,-.12)],(0,0,0),'yellow',26); ball(.15,(0,-.33,.16),'yellow',(1,1,1.3)); ball(.17,(0,-.36,.36),'yellow'); box((.11,.13,.05),(0,-.55,.34),'orange',.02); ball(.12,(0,.40,.10),'yellow',(1,1.3,.9))
for s in(-1,1): ball(.027,(s*.075,-.495,.42),'dark')
save('pato')

# --- casa y sala de blanqueo con aspecto más real (versión 19): colores apagados y más detalle
C.update({'leather':(.115,.050,.024,.42,0),'leather2':(.075,.032,.016,.45,0),'linen':(.38,.33,.26,.9,0),'olive':(.085,.10,.055,.85,0),'navy':(.022,.035,.065,.85,0),'wine':(.12,.022,.022,.9,0),'offw':(.46,.43,.37,.65,0),'black':(.012,.012,.014,.35,0),'iron':(.05,.052,.055,.45,.75),'inox':(.34,.35,.36,.28,.85),'dirty':(.25,.25,.23,.5,.1),'felt':(.015,.085,.045,.95,0),'paper':(.42,.38,.30,.9,0),'bill':(.13,.20,.13,.85,0),'bill_b':(.20,.27,.19,.85,0),'band':(.55,.42,.25,.8,0),'tvon':(.10,.22,.34,.25,0),'ledr':(1.0,.10,.05,.3,0),'ledg':(.15,1.0,.35,.3,0),'canvas':(.055,.065,.05,.95,0),'terra':(.27,.115,.06,.9,0),'leafm':(.035,.085,.028,.75,0),'bulb':(1.0,.78,.45,.3,0),'leafg':(.07,.26,.05,.6,0),'berry':(.55,.022,.02,.35,0),'rasp':(.42,.012,.07,.4,0),'icey':(.45,.74,.88,.12,0),'wlemon':(.62,.42,.03,.5,0)})
PL=PL+('tvon','ledr','ledg','bulb')
def legs(w,d,h,m,r=.03,z=0):
    for sx in(-1,1):
        for sy in(-1,1): box((r*2,r*2,h),(sx*(w/2-r-.01),sy*(d/2-r-.01),z+h/2),m,.008)
# puerta de casa: marco, cuatro cuarterones, pomo, mirilla y bisagras
box((1.14,.10,.10),(0,0,2.13),'offw',.01)
for s in(-1,1): box((.10,.10,2.18),(s*.52,0,1.09),'offw',.01)
box((.94,.055,2.06),(0,-.005,1.04),'T_veta',.006)
for x in(-.225,.225):
    for z,h in((.52,.70),(1.48,.86)): box((.33,.02,h),(x,-.036,z),'T_veta',.004); box((.25,.02,h-.08),(x,-.046,z),'T_veta',.012)
ball(.034,(-.39,-.075,1.02),'brass'); cyl(.030,.012,(-.39,-.036,1.02),'brass',(90,0,0),18); box((.045,.012,.12),(-.39,-.034,1.12),'brass',.004); cyl(.013,.014,(0,-.036,1.60),'brass',(90,0,0),12)
for z in(.28,1.04,1.80): cyl(.014,.11,(.475,-.040,z),'iron',n=10)
save('puerta_casa')
# cama
legs(1.62,2.04,.18,'T_veta',.035); box((1.66,2.08,.14),(0,0,.23),'T_veta',.015); box((1.70,.07,1.05),(0,1.03,.62),'T_veta',.02)
for x in(-.55,0,.55): box((.46,.03,.62),(x,.985,.74),'T_veta',.012)
box((1.56,1.98,.22),(0,-.01,.40),'offw',.05); box((1.64,1.42,.12),(0,-.30,.48),'olive',.045); box((1.66,.30,.05),(0,.40,.535),'offw',.02)
for s in(-1,1): box((.66,.40,.15),(s*.38,.74,.575),'linen',.06,(12,0,s*3))
box((.55,.62,.035),(.45,-.72,.555),'wine',.015,(0,0,9)); save('m_cama')
# sofá y sillón de cuero
def couch(n,w,seats):
    legs(w-.1,.82,.10,'T_veta',.03); box((w,.90,.26),(0,0,.23),'leather2',.04); box((w,.24,.62),(0,.35,.52),'leather',.09,(-7,0,0))
    for s in(-1,1): box((.21,.92,.46),(s*(w/2-.10),-.01,.40),'leather',.085)
    k=(w-.44)/seats
    for i in range(seats):
        x=-(w-.44)/2+k*(i+.5); box((k-.015,.66,.17),(x,-.09,.43),'leather',.055); box((k-.02,.20,.42),(x,.22,.66),'leather',.08,(-11,0,0))
        for q in(-.12,.12): ball(.012,(x+q,.105,.70),'leather2')
couch('s',2.1,3); box((.40,.13,.38),(-.72,.02,.66),'wine',.06,(-16,0,10)); box((.40,.13,.38),(.70,.03,.66),'olive',.06,(-16,0,-8)); save('m_sofa')
couch('a',.98,1); save('m_sillon')
box((1.10,.60,.045),(0,0,.42),'T_veta',.01); legs(1.06,.56,.40,'iron',.018); box((.98,.48,.025),(0,0,.14),'T_veta',.006); box((.26,.19,.025),(-.28,.05,.455),'navy',.004,(0,0,14)); box((.24,.18,.02),(-.27,.05,.477),'wine',.004,(0,0,-6)); lathe([(.035,0),(.042,.08),(.040,.08),(.033,.01)],(.22,-.08,.443),'offw',16); lathe([(.06,0),(.11,.03),(.105,.03),(.055,.008)],(.34,.12,.443),'iron',20); save('m_mesita')
# tele con mueble
box((1.70,.44,.05),(0,0,.52),'T_veta',.01); box((1.66,.42,.05),(0,0,.12),'T_veta',.01); legs(1.60,.38,.10,'iron',.02)
for x in(-.83,-.28,.28,.83): box((.04,.42,.38),(x,0,.32),'T_veta',.006)
box((1.10,.02,.36),(0,.20,.32),'black',.004); box((.48,.02,.34),(-.555,-.205,.32),'T_veta',.008); box((.48,.02,.34),(.555,-.205,.32),'T_veta',.008); box((.14,.02,.015),(-.555,-.222,.42),'iron',.004); box((.14,.02,.015),(.555,-.222,.42),'iron',.004)
box((.40,.26,.07),(0,-.02,.18),'black',.01); box((.03,.004,.008),(.12,-.152,.18),'ledg',.001); box((.36,.22,.05),(-.03,0,.24),'dirty',.008)
box((.34,.20,.02),(0,0,.555),'black',.008); box((.08,.05,.10),(0,.02,.60),'black',.01); box((1.24,.045,.72),(0,.02,1.00),'black',.012); box((1.19,.006,.66),(0,-.005,1.005),'tvon',.001); save('m_tele')
# alfombra gastada
box((2.6,1.8,.014),(0,0,.007),'wine',.004)
for k,c in((.10,'linen'),(.17,'navy'),(.30,'linen')):
    for s in(-1,1): box((2.6-2*k,.022,.0155),(0,s*(.9-k),.0078),c,.001); box((.022,1.8-2*k,.0155),(s*(1.3-k),0,.0078),c,.001)
for i in range(5): box((.30,.30,.0155),(-.80+i*.40,0,.0078),'linen' if i%2 else 'navy',.001,(0,0,45))
for i in range(26):
    for s in(-1,1): box((.012,.07,.006),(-1.26 if False else 0,0,0),'linen',.001) if False else None
save('m_alfombra')
# lámpara de pie
cyl(.15,.03,(0,0,.015),'iron',n=24); cyl(.013,1.45,(0,0,.75),'iron',n=12); lathe([(.21,0),(.145,.27),(.140,.27),(.205,.004)],(0,0,1.36),'linen',26); ball(.045,(0,0,1.46),'bulb'); save('m_lampara')
# planta de interior
lathe([(.13,0),(.17,.03),(.19,.30),(.205,.31),(.205,.34),(.17,.34),(.16,.28)],(0,0,0),'terra',22); cyl(.165,.03,(0,0,.29),'T_soil')
rg=random.Random(3)
for i in range(15):
    a=i*2.4; h=rg.uniform(.45,1.0); r=.10+.30*rg.random(); top=(r*math.cos(a),r*math.sin(a),.30+h); tube([(0,0,.30),(top[0]*.35,top[1]*.35,.30+h*.6),top],.008,'leafm',5); d=(math.cos(a),math.sin(a),-.15)
    leafm(top,d,.34,.10,'ancha','leafm',.45); leafm((top[0]*.4,top[1]*.4,.30+h*.62),(math.cos(a+1.2),math.sin(a+1.2),.1),.26,.08,'ancha','leafm',.4)
save('m_planta')
# mesa y silla
box((1.5,.85,.05),(0,0,.745),'T_veta',.012); box((1.36,.71,.08),(0,0,.69),'T_veta',.008); legs(1.44,.79,.72,'T_veta',.035); lathe([(.05,0),(.14,.05),(.15,.065),(.135,.06),(.04,.012)],(0,0,.77),'offw',22)
for a in(0,120,240): ball(.042,(.05*math.cos(math.radians(a)),.05*math.sin(math.radians(a)),.845),'wlemon',(1,1.2,1))
save('m_mesa')
box((.44,.44,.04),(0,0,.45),'T_veta',.012); legs(.44,.44,.44,'T_veta',.018)
for x in(-.19,.19): box((.035,.035,.52),(x,.20,.70),'T_veta',.008,(-6,0,0))
for z in(.62,.76,.90): box((.38,.02,.07),(0,.205+(z-.62)*.10,z),'T_veta',.008,(-6,0,0))
box((.38,.38,.03),(0,-.01,.48),'olive',.015); save('m_silla')
# cocina: encimera con fregadero, fuegos, horno, azulejo y muebles altos
for i,x in enumerate((-.9,-.3,.3,.9)):
    box((.595,.58,.76),(x,.01,.48),'dirty' if i==2 else 'T_veta',.008)
    if i!=2: box((.54,.02,.52),(x,-.288,.42),'T_veta',.012); box((.46,.016,.44),(x,-.300,.42),'T_veta',.012); box((.54,.02,.13),(x,-.288,.79),'T_veta',.01); cyl(.012,.10,(x,-.312,.79),'iron',(0,90,0),10); cyl(.012,.10,(x+.20,-.314,.58),'iron',n=10)
box((2.40,.50,.09),(0,.03,.05),'black',.004); box((2.44,.64,.045),(0,-.01,.885),'dirty',.008); box((2.44,.02,.50),(0,.30,1.16),'offw',.002)
for i in range(13): box((.006,.006,.50),(-1.2+i*.2,.288,1.16),'linen',.001)
for z in(1.03,1.16,1.29): box((2.44,.006,.006),(0,.288,z),'linen',.001)
box((.50,.40,.02),(-.6,-.02,.905),'inox',.006); box((.42,.32,.03),(-.6,-.02,.895),'iron',.02); tube([(-.6,.20,.90),(-.6,.20,1.14)]+arc((-.6,.11,1.14),.09,0,170,8,'yz'),.012,'chrome')
box((.56,.50,.02),(.3,-.01,.915),'black',.006)
for a in(.17,.43):
    for b in(-.13,.12): cyl(.075,.014,(a,b,.930),'iron',n=20); cyl(.03,.02,(a,b,.935),'black',n=12)
box((.50,.02,.44),(.3,-.292,.40),'black',.01); box((.38,.012,.26),(.3,-.304,.42),'glass',.004); tube([(.10,-.33,.66),(.50,-.33,.66)],.010,'inox'); [cyl(.020,.03,(.12+i*.09,-.300,.79),'iron',(90,0,0),12) for i in range(5)]
lathe([(.10,0),(.12,.02),(.12,.13),(.115,.13),(.11,.03)],(.43,.12,.945),'inox',22); box((.22,.03,.02),(.62,.12,1.05),'black',.006)
for x in(-.9,-.3,.9): box((.595,.32,.62),(x,.14,1.80),'T_veta',.008); box((.54,.02,.56),(x,-.028,1.80),'T_veta',.012); box((.44,.016,.46),(x,-.040,1.80),'T_veta',.012); cyl(.012,.10,(x+.20,-.052,1.60),'iron',n=10)
box((.60,.42,.10),(.3,.09,1.56),'inox',.02); box((.24,.24,.50),(.3,.16,1.85),'inox',.01); box((.30,.20,.02),(-.05,-.05,.92),'T_veta',.006); box((.10,.22,.24),(.88,.12,1.03),'iron',.02); save('m_cocina')
box((.74,.66,1.82),(0,.02,.93),'dirty',.035); box((.72,.05,1.14),(0,-.335,1.27),'dirty',.02); box((.72,.05,.58),(0,-.335,.38),'dirty',.02); tube([(-.29,-.39,.86),(-.29,-.39,1.30)],.013,'inox'); tube([(-.29,-.39,.42),(-.29,-.39,.62)],.013,'inox'); box((.12,.004,.16),(.12,-.363,1.35),'paper',.001,(0,8,0)); box((.10,.004,.10),(-.05,-.363,1.62),'wlemon',.001,(0,-10,0)); save('m_nevera')
# librería, estante, cómoda, escritorio
rg=random.Random(11); BK=['wine','navy','olive','leather','linen','paper','terra','black']
def books(x0,x1,z,y=0,d=.18):
    x=x0
    while x<x1-.03:
        w=rg.uniform(.022,.05); h=rg.uniform(.19,.29)
        if rg.random()<.9: box((w,d,h),(x+w/2,y,z+h/2),rg.choice(BK),.003)
        else: x+=.05
        x+=w+.002
for s in(-1,1): box((.04,.32,2.0),(s*.55,0,1.0),'T_veta',.006)
box((1.08,.02,1.96),(0,.15,1.0),'T_veta',.004)
for z in(.06,.45,.84,1.23,1.62,1.98): box((1.12,.32,.035),(0,0,z),'T_veta',.005)
for z,a,b in((.078,-.52,.30),(.468,-.52,.52),(.858,-.20,.52),(1.248,-.52,.15),(1.638,-.52,.40)): books(a,b,z,.02)
lathe([(.05,0),(.08,.06),(.05,.15),(.03,.19)],(-.38,0,.858),'terra',18); box((.17,.10,.13),(.36,0,1.313),'black',.01); ball(.06,(.45,0,1.70),'brass'); save('m_libreria')
box((1.0,.24,.035),(0,-.12,0),'T_veta',.006)
for x in(-.38,.38): box((.025,.18,.025),(x,-.10,-.03),'iron',.003); box((.025,.025,.16),(x,-.015,-.09),'iron',.003)
books(-.46,.05,.018,-.12,.15); lathe([(.035,0),(.055,.05),(.05,.09)],(.22,-.12,.018),'offw',16)
for i in range(7): a=i*.9; leafm((.22,-.12,.10),(math.cos(a),math.sin(a),.5),.14,.03,'fina','leafm',.6)
box((.10,.07,.12),(.38,-.12,.078),'black',.008); save('m_estante')
box((1.1,.48,.80),(0,0,.46),'T_veta',.012); box((1.14,.52,.035),(0,0,.875),'T_veta',.008); legs(1.06,.44,.08,'T_veta',.03)
for z in(.21,.45,.69):
    for x in(-.265,.265): box((.50,.02,.21),(x,-.247,z),'T_veta',.01); ball(.016,(x,-.268,z),'brass')
box((.22,.02,.28),(-.32,.05,1.03),'T_veta',.004,(-10,0,0)); box((.18,.02,.24),(-.32,.040,1.03),'paper',.002,(-10,0,0)); cyl(.05,.10,(.30,0,.94),'offw',n=18); save('m_comoda')
box((1.25,.62,.04),(0,0,.735),'T_veta',.01); legs(1.21,.58,.72,'iron',.02); box((.38,.54,.40),(.40,.01,.51),'T_veta',.008)
for z in(.41,.61): box((.34,.02,.17),(.40,-.267,z),'T_veta',.008); box((.10,.014,.012),(.40,-.282,z),'iron',.003)
box((.36,.25,.018),(-.18,-.05,.764),'iron',.006); box((.32,.13,.004),(-.18,-.01,.775),'black',.001); box((.36,.012,.24),(-.18,.115,.88),'iron',.006,(-14,0,0)); box((.33,.004,.21),(-.18,.106,.88),'tvon',.001,(-14,0,0)); box((.06,.09,.02),(.10,-.06,.765),'black',.008)
cyl(.06,.015,(.46,.14,.765),'iron',n=20); tube([(.46,.14,.77),(.50,.16,.98),(.40,.06,1.12)],.008,'iron'); lathe([(.03,0),(.075,-.09),(.07,-.09),(.025,-.005)],(.38,.04,1.14),'olive',18); lathe([(.032,0),(.038,.08),(.036,.08),(.03,.01)],(-.50,-.10,.755),'wine',14); box((.20,.28,.012),(.22,.14,.762),'paper',.002,(0,0,7)); save('m_escritorio')
# cuadro, neón, acuario, recreativa, guitarra, billar, bar
box((.92,.035,.66),(0,0,0),'T_veta',.01); box((.82,.02,.56),(0,-.012,0),'paper',.003); box((.68,.008,.42),(0,-.024,0),'tvon',.001); link(mesh([(-.34,-.029,-.21),(-.05,-.029,.05),(.10,-.029,-.06),(.22,-.029,.08),(.34,-.029,-.04),(.34,-.029,-.21)],[(0,1,2,3,4,5),(5,4,3,2,1,0)]),'mt','olive'); cyl(.05,.004,(.16,-.029,.12),'terra',(90,0,0),20); save('m_cuadro')
box((.86,.03,.62),(0,0,0),'black',.02)
def ring(cx,cz,r,m,w,a0=0,a1=360,n=30): tube([(cx+r*math.cos(math.radians(a0+(a1-a0)*i/n)),-.035,cz+r*math.sin(math.radians(a0+(a1-a0)*i/n))) for i in range(n+1)],w,m,8)
ring(-.06,-.02,.235,'oro',.012); ring(-.06,-.02,.190,'oro',.006)
for a in range(0,360,45): c,s=math.cos(math.radians(a+12)),math.sin(math.radians(a+12)); tube([(-.06+.03*c,-.035,-.02+.03*s),(-.06+.175*c,-.035,-.02+.175*s)],.006,'oro',6)
tube([(.13,-.035,.15),(.20,-.035,.24),(.32,-.035,.25),(.27,-.035,.15),(.13,-.035,.15)],.010,'ledg',8); tube([(.13,-.035,.15),(.26,-.035,.21)],.006,'ledg',6)
save('m_neon')
box((1.20,.44,.66),(0,0,.33),'T_veta',.012); [box((.54,.02,.52),(s*.285,-.222,.33),'T_veta',.01) for s in(-1,1)]; [box((.012,.02,.12),(s*.05,-.24,.40),'brass',.003) for s in(-1,1)]
box((1.14,.38,.50),(0,0,.93),'clear',.006); box((1.12,.36,.40),(0,0,.89),'water',.004); box((1.12,.36,.05),(0,0,.71),'paper',.01); box((1.18,.42,.05),(0,0,1.20),'black',.01); box((.9,.10,.01),(0,0,1.17),'bulb',.002)
for x,z,c in((-.32,.92,'terra'),(.10,.86,'wlemon'),(.34,1.0,'terra')): ball(.045,(x,-.10,z),c,(1.4,.5,.9)); lathe([(.04,0),(1e-5,.06)],(x-.09,-.10,z),c,4,(0,90,0))
for x in(-.45,-.40,.20,.46): tube([(x,.05,.72),(x+.03,.05,.86),(x-.01,.05,1.02)],.012,'leafm')
box((.16,.12,.12),(-.12,.06,.79),'dirty',.03); save('m_acuario')
for s in(-1,1): link(mesh([(s*.34,-.36,0),(s*.34,.36,0),(s*.34,.36,1.80),(s*.34,-.10,1.80),(s*.34,-.24,1.62),(s*.34,-.10,1.42),(s*.34,-.12,1.10),(s*.34,-.40,.95),(s*.34,-.40,.80),(s*.34,-.36,.76)],[tuple(range(10)) if s<0 else tuple(range(9,-1,-1)),tuple(range(9,-1,-1)) if s<0 else tuple(range(10))]),'lado','black')
box((.66,.66,.78),(0,.02,.39),'black',.01); box((.66,.44,1.02),(0,.13,1.28),'black',.01); box((.58,.02,.44),(0,-.112,1.26),'tvon',.004,(-8,0,0)); box((.64,.30,.05),(0,-.24,.93),'iron',.01,(12,0,0)); box((.62,.08,.15),(0,-.17,1.71),'bulb',.01); box((.64,.02,.55),(0,-.325,.42),'navy',.004); box((.10,.02,.14),(-.12,-.34,.50),'iron',.004); box((.10,.02,.14),(.12,-.34,.50),'iron',.004)
tube([(-.17,-.26,.95),(-.17,-.27,1.04)],.010,'inox'); ball(.026,(-.17,-.27,1.05),'ledr')
for i,c in enumerate(('ledr','oro','ledg')): cyl(.022,.02,(.02+i*.075,-.25-(i%2)*.03,.965),c,n=14)
save('m_recreativa')
box((.52,.30,.46),(0,.12,.25),'black',.02); box((.46,.02,.30),(0,-.035,.20),'iron',.004); box((.46,.02,.07),(0,-.035,.42),'dirty',.004); [cyl(.013,.02,(-.18+i*.07,-.05,.42),'black',(90,0,0),10) for i in range(6)]
lathe([(1e-5,-.02),(.17,-.018),(.17,.018),(1e-5,.02)],(.02,-.17,.24),'leather',28,(74,0,0),(1,1.15,1)); lathe([(1e-5,-.021),(.125,-.019),(.125,.019),(1e-5,.021)],(.02,-.12,.46),'leather',26,(74,0,0)); box((.05,.022,.58),(.02,-.045,.80),'T_veta',.006,(-16,0,0)); box((.085,.025,.15),(.02,.05,1.13),'black',.01,(-16,0,0)); save('m_guitarra')
legs(2.3,1.24,.68,'T_veta',.07); box((2.42,1.36,.16),(0,0,.74),'T_veta',.03); box((2.10,1.04,.02),(0,0,.825),'felt',.002)
for s in(-1,1): box((2.42,.13,.09),(0,s*.615,.86),'T_veta',.025); box((.13,1.36,.09),(s*1.145,0,.86),'T_veta',.025); box((2.06,.03,.035),(0,s*.535,.85),'felt',.006); box((.03,1.0,.035),(s*1.065,0,.85),'felt',.006)
for x in(-1.05,0,1.05):
    for s in(-1,1): cyl(.055,.10,(x,s*.53,.866),'black',n=16)
save('m_billar')
k=0
for r_ in range(4):
    for i in range(r_+1): ball(.028,(.45+r_*.05,(i-r_/2)*.058,.863),['wine','wlemon','navy','olive','terra','black'][k%6],n=12); k+=1
ball(.028,(-.55,.05,.863),'offw',n=12); tube([(-.95,-.22,.846),(.18,.10,.846)],.011,'T_veta',8,.006); save('billar_bolas')
box((1.30,.42,1.02),(0,0,.53),'T_veta',.012); box((1.40,.54,.05),(0,-.02,1.065),'T_veta',.012); [box((.38,.02,.72),(x,-.215,.55),'T_veta',.012) for x in(-.42,0,.42)]; tube([(-.62,-.30,.16),(.62,-.30,.16)],.016,'brass')
for i,c in enumerate(('olive','leather','navy','terra','wlemon')): lathe([(.036,0),(.038,.16),(.014,.22),(.014,.29)],(-.48+i*.10,.08,1.09),c,14)
for i in range(3): lathe([(.030,0),(.036,.09),(.034,.09),(.028,.01)],(.18+i*.10,.06,1.09),'clear',14)
cyl(.09,.13,(.52,.04,1.155),'inox',n=22); save('m_bar')
# ventana de madera con cortinas
box((1.70,.10,.09),(0,0,.60),'T_veta',.01); box((1.80,.18,.05),(0,-.03,-.62),'T_veta',.01)
for s in(-1,1): box((.09,.10,1.24),(s*.81,0,0),'T_veta',.01)
box((.05,.07,1.14),(0,0,0),'T_veta',.006); box((1.56,.07,.04),(0,0,.12),'T_veta',.006); tube([(-1.08,-.10,.78),(1.08,-.10,.78)],.014,'iron')
for s in(-1,1):
    ball(.028,(s*1.09,-.10,.78),'iron')
    for i in range(7): box((.055,.05+.03*(i%2),1.62),(s*(.72+i*.052),-.10,-.04),'linen',.02)
save('ventana_casa')
# --- sala de blanqueo
box((.86,.80,1.32),(0,0,.70),'inox',.02); box((.88,.82,.07),(0,0,.035),'black',.004); box((.80,.02,.24),(0,-.402,1.18),'iron',.004); box((.20,.012,.09),(-.22,-.415,1.19),'ledr',.002); [cyl(.020,.03,(.06+i*.09,-.418,1.19),'black',(90,0,0),14) for i in range(3)]
lathe([(.265,0),(.30,.02),(.30,.06),(.24,.075),(.24,.0)],(0,-.395,.62),'chrome',36,(90,0,0)); cyl(.245,.06,(0,-.36,.62),'black',(90,0,0),30); box((.05,.05,.14),(.315,-.44,.62),'chrome',.01); box((.62,.012,.05),(0,-.404,.18),'iron',.003); [cyl(.012,.02,(x,-.405,z),'iron',(90,0,0),8) for x in(-.38,.38) for z in(.12,1.02)]; tube([(-.30,.34,1.36),(-.30,.42,1.55),(-.30,.42,2.6)],.035,'dirty',10); save('lavadora_ind')
cyl(.232,.012,(0,0,0),'glass',(90,0,0),30); save('ojo_buey')
rg=random.Random(5)
for i in range(16): a=i*2.4; r=.05+.14*rg.random(); box((.13,.006,.062),(r*math.cos(a),rg.uniform(-.02,.02),r*math.sin(a)),'bill' if i%3 else 'bill_b',.001,(rg.uniform(-25,25),rg.uniform(0,180),0))
save('billetes_tambor')
box((.155,.066,.030),(0,0,.015),'bill',.002); box((.150,.062,.0325),(0,0,.016),'bill_b',.001); box((.030,.069,.034),(0,0,.016),'band',.001); save('fajo')
for k in range(3):
    for i in range(3): box((.155,.066,.030),((k-1)*.0+.0,(i-1)*.072,.015+k*.032),'bill',.002,(0,0,rg.uniform(-3,3))); box((.030,.069,.0305),(0,(i-1)*.072,.015+k*.032),'band',.001,(0,0,0))
save('fajos')
box((.34,.28,.16),(0,0,.09),'iron',.02); box((.30,.22,.10),(0,.05,.21),'black',.02,(-14,0,0)); box((.13,.006,.05),(-.06,-.142,.11),'black',.002); box((.10,.008,.032),(-.06,-.145,.11),'ledg',.001); [cyl(.010,.012,(.05+i*.035,-.142,.11),'dirty',(90,0,0),8) for i in range(3)]
box((.16,.07,.05),(0,-.02,.285),'bill',.003,(-20,0,0)); box((.20,.12,.012),(0,-.19,.03),'black',.004); box((.155,.07,.018),(0,-.19,.045),'bill_b',.002); save('contadora')
box((.92,.80,1.55),(0,0,.80),'olive',.03); box((.80,.04,1.36),(0,-.405,.80),'olive',.02); box((.70,.02,1.24),(0,-.425,.80),'olive',.01); cyl(.085,.05,(.10,-.455,1.02),'black',(90,0,0),28); cyl(.065,.03,(.10,-.49,1.02),'chrome',(90,0,0),28); cyl(.03,.05,(.10,-.45,.76),'chrome',(90,0,0),16)
for a in(0,120,240): c,s=math.cos(math.radians(a+90)),math.sin(math.radians(a+90)); tube([(.10,-.48,.76),(.10+c*.12,-.48,.76+s*.12)],.012,'chrome'); ball(.02,(.10+c*.12,-.48,.76+s*.12),'chrome')
for z in(.30,.80,1.30): cyl(.022,.16,(-.42,-.42,z),'iron',n=12)
box((.18,.008,.07),(-.16,-.438,1.30),'brass',.002); save('caja_grande')
box((1.9,.75,.05),(0,0,.86),'inox',.008); legs(1.86,.71,.84,'iron',.022); box((1.8,.65,.03),(0,0,.24),'iron',.004); save('mesa_metal')
for s in(-1,1): box((.03,.42,.34),(s*.29,0,.36),'canvas',.01); box((.60,.03,.34),(0,s*.20,.36),'canvas',.01)
box((.58,.40,.03),(0,0,.19),'canvas',.004); legs(.60,.42,.18,'iron',.012)
for i in range(22): box((.13,.006,.062),(rg.uniform(-.20,.20),rg.uniform(-.13,.13),.42+rg.uniform(0,.10)),'bill' if i%3 else 'bill_b',.001,(rg.uniform(-50,50),rg.uniform(-40,40),rg.uniform(0,180)))
save('cesto_dinero')
box((.70,.32,.28),(0,0,.15),'canvas',.10); box((.60,.22,.05),(0,0,.27),'black',.02); tube([(-.18,-.16,.24)]+arc((0,-.17,.24),.18,180,0,10,'xz')+[(.18,-.16,.24)],.012,'black')
for i in range(7): box((.155,.066,.030),(-.20+.10*(i%5),-.03+.06*(i%2),.30+.012*(i%3)),'bill',.002,(rg.uniform(-14,14),rg.uniform(-14,14),rg.uniform(0,90)))
save('bolsa_dinero')
for x,c in((-.42,'wlemon'),(-.18,'navy'),(.08,'wine'),(.34,'navy')): box((.17,.11,.27),(x,0,.135),c,.02); box((.11,.004,.12),(x,-.057,.14),'offw',.001); cyl(.028,.035,(x+.04,0,.285),'offw',n=12)
save('detergentes')
box((.13,.004,.062),(0,0,-.040),'bill_b',.001); box((.012,.014,.045),(0,0,.0),'T_veta',.002); save('billete_tendido')
# puesto de los Agrios, azúcar, hielo y la caja del que ataca
box((2.2,.80,.05),(0,0,.96),'T_veta',.01); box((2.1,.05,.84),(0,-.36,.52),'T_veta',.008); [box((.05,.72,.84),(s*1.03,0,.52),'T_veta',.008) for s in(-1,1)]
for s in(-1,1): box((.06,.06,2.35),(s*1.06,-.34,1.17),'T_veta',.008); box((.06,.06,2.55),(s*1.06,.34,1.27),'T_veta',.008)
for i in range(8): box((.288,1.10,.03),(-1.008+i*.288,-.05,2.46),'wine' if i%2 else 'black',.004,(11,0,0)); box((.288,.02,.16),(-1.008+i*.288,-.60,2.30),'wine' if i%2 else 'black',.006)
box((1.5,.03,.42),(0,-.40,.60),'black',.01); lathe([(.09,0),(.13,.03),(.14,.24),(.10,.30),(.10,.33)],(-.70,.0,.985),'olive',20); lathe([(.09,0),(.13,.03),(.14,.24),(.10,.30),(.10,.33)],(-.36,.05,.985),'olive',20)
for i in range(5): lathe([(.030,0),(.038,.11),(.036,.11),(.028,.01)],(.10+i*.12,-.12+(i%2)*.10,.985),'clear',14); cyl(.032,.07,(.10+i*.12,-.12+(i%2)*.10,1.03),'olive')
box((.42,.30,.24),(.74,.10,1.10),'T_veta',.01); [ball(.045,(.62+.09*(i%3),.04+.10*(i//3),1.235),'wlemon',(1,1.15,1)) for i in range(6)]
save('puesto_agrio')
box((.62,.42,.40),(0,0,.24),'wine',.03); box((.64,.44,.07),(0,0,.47),'black',.02); [lathe([(.030,0),(.038,.11),(.036,.11),(.028,.01)],(-.18+i*.12,-.03,.505),'clear',14) for i in range(4)]; box((.40,.01,.16),(0,-.215,.26),'black',.003); save('nevera_agria')
lathe([(.10,0),(.14,.05),(.15,.13),(.12,.17),(.11,.17),(.13,.13)],(0,0,0),'offw',24); lathe([(.12,0),(.07,.05),(1e-5,.075)],(0,0,.15),'white',20); box((.065,.065,.065),(.17,-.10,.034),'white',.008,(0,0,20)); box((.06,.06,.06),(-.15,-.13,.032),'white',.008,(0,0,-15)); save('azucar')
for x,y,z,a in((-.07,-.03,.065,10),(.08,-.05,.065,-20),(0,.08,.065,40),(.01,-.01,.19,25)): box((.125,.125,.125),(x,y,z),'icey',.02,(0,0,a))
save('hielo')

# ingredientes del duelo
def np_interp(z):
    p=[(0,0),(.025,.045),(.10,.10),(.19,.135),(.25,.125),(.29,.05)]
    for (z0,r0),(z1,r1) in zip(p,p[1:]):
        if z<=z1: return r0+(r1-r0)*(z-z0)/(z1-z0)
    return .05
ball(.15,(0,0,.13),'wlemon',(1.32,1,1)); ball(.045,(.195,0,.13),'wlemon'); ball(.03,(-.195,0,.13),'wlemon'); leafm((-.19,0,.16),(-.5,-.4,.8),.17,.08,'ancha','leafm',.3); save('ing_limon')
tube([(0,0,0),(.01,0,.20),(-.01,0,.36)],.010,'leafg',6)
for z,l in((.10,.17),(.21,.16),(.31,.12)):
    for a in(20,200) if z!=.21 else(110,290): c,s=math.cos(math.radians(a)),math.sin(math.radians(a)); leafm((0,0,z),(c,s,.45),l,.115,'ancha','leafg',.35)
leafm((0,0,.35),(.3,-.6,.9),.12,.08,'ancha','leafg',.3); leafm((0,0,.35),(-.6,-.2,.9),.12,.08,'ancha','leafg',.3); save('ing_menta')
lathe([(1e-5,0),(.045,.025),(.10,.10),(.135,.19),(.125,.25),(.07,.285),(1e-5,.29)],(0,0,0),'berry',24)
for i in range(38): a=i*2.4; z=.04+.22*(i/38); r=np_interp(z); ball(.0075,(r*math.cos(a),r*math.sin(a),z),'wlemon',(1,1,1.5),n=6)
for a in range(0,360,60): leafm((0,0,.285),(math.cos(math.radians(a)),math.sin(math.radians(a)),.15),.12,.05,'fina','leafg',.5)
save('ing_fresa')
for k in range(7):
    z=.03+k*.036; r=[.045,.080,.100,.105,.095,.072,.035][k]; m=max(5,int(2*math.pi*r/.052))
    for i in range(m): a=2*math.pi*(i+.5*(k%2))/m; ball(.031,(r*math.cos(a),r*math.sin(a),z),'rasp',n=10)
ball(.075,(0,0,.13),'rasp',(1,1,1.4))
for a in range(0,360,72): leafm((0,0,.265),(math.cos(math.radians(a)),math.sin(math.radians(a)),.25),.09,.035,'fina','leafg',.5)
save('ing_frambuesa')

# --- máquinas del cultivo (versión 20)
box((.62,.10,.62),(0,0,0),'iron',.03); lathe([(.255,-.03),(.285,-.03),(.285,.06),(.255,.06)],(0,-.05,0),'inox',32,(90,0,0)); box((.10,.22,.10),(0,.12,-.16),'iron',.01)
for r in(.09,.165,.235): tube([(r*math.cos(a),-.115,r*math.sin(a)) for a in [i*math.pi/14 for i in range(29)]],.005,'inox',6)
for a in(0,45,90,135): c,s=math.cos(math.radians(a)),math.sin(math.radians(a)); tube([(-.27*c,-.115,-.27*s),(.27*c,-.115,.27*s)],.005,'inox',6)
save('ventilador')
cyl(.05,.05,(0,0,0),'black',(90,0,0),16)
for a in range(0,360,72): c,s=math.cos(math.radians(a)),math.sin(math.radians(a)); box((.17,.012,.095),(.125*c,0,.125*s),'dirty',.004,(22,-a,0))
save('aspas')
cyl(.018,.9,(0,0,.55),'iron',n=12); box((.26,.20,.13),(0,0,.10),'olive',.03); box((.10,.01,.04),(0,-.104,.12),'ledg',.002); cyl(.045,.10,(0,0,0),'inox',n=16)
for a in range(0,360,90): c,s=math.cos(math.radians(a)),math.sin(math.radians(a)); box((.24,.035,.008),(.13*c,.13*s,-.05),'chrome',.002,(12,0,a))
save('podadora')
box((.44,.62,.16),(0,0,.22),'olive',.03); [cyl(.095,.06,(sx*.23,sy*.21,.095),'black',(0,90,0),18) for sx in(-1,1) for sy in(-1,1)]; lathe([(.05,0),(.15,.16),(.17,.30),(.16,.30),(.14,.17),(.04,.02)],(0,.10,.32),'inox',24); cyl(.150,.03,(0,.10,.57),'T_soil'); tube([(0,-.10,.36),(0,-.28,.62),(0,-.46,.60),(0,-.52,.46)],.022,'iron'); cyl(.035,.09,(0,-.52,.43),'chrome',n=14); box((.10,.02,.05),(.10,-.315,.25),'ledg',.004)
save('sembradora')

# --- La Limonería
C.update({'jclasica':(.86,.62,.10,.25,0),'jmenta':(.24,.50,.13,.25,0),'jrosa':(.78,.15,.17,.25,0),'jgas':(.70,.76,.42,.2,0),'jgran':(.95,.78,.22,.7,0),'jsorb':(.95,.86,.52,.7,0),'jtarta':(.88,.50,.05,.35,0),'crust':(.45,.24,.08,.85,0),'teal':(.02,.13,.12,.5,0),'cream':(.62,.55,.42,.6,0)})
def vaso(m,r=.034,h=.12,fill=.88): lathe([(r*.8,0),(r,h),(r*.93,h),(r*.74,.006)],(0,0,0),'clear',18); lathe([(1e-5,.006),(r*.74,.006),(r*.74+(r*.93-r*.74)*fill,h*fill),(1e-5,h*fill)],(0,0,0),m,18)
def paja(c,h=.17): tube([(.008,0,.02),(-.012,.008,h)],.0035,c,6)
def rodaja(x,z): cyl(.022,.004,(x,0,z),'wlemon',(90,0,20),18); cyl(.017,.0045,(x,0,z),'offw',(90,0,20),18)
vaso('jclasica'); paja('wine'); rodaja(.034,.122); save('z_clasica')
vaso('jmenta'); paja('offw')
for a in(0,120,240): leafm((0,0,.108),(math.cos(math.radians(a)),math.sin(math.radians(a)),.7),.04,.022,'ancha','leafg',.3)
save('z_menta')
vaso('jrosa'); paja('offw'); ball(.014,(.026,0,.122),'berry',(1,1,1.2)); save('z_rosa')
lathe([(.028,0),(.031,.01),(.031,.085),(.013,.118),(.013,.145)],(0,0,0),'clear',18); lathe([(1e-5,.006),(.028,.006),(.028,.084),(.011,.112),(1e-5,.112)],(0,0,0),'jgas',18); cyl(.0155,.012,(0,0,.150),'wine',n=16); lathe([(.0318,.03),(.0318,.07)],(0,0,0),'cream',18); save('z_gas')
vaso('jgran',.038,.11,1.0); ball(.036,(0,0,.108),'jgran',(1,1,.8)); paja('ledr',.19); save('z_granizado')
lathe([(.022,0),(.024,.004),(.006,.012),(.006,.045),(.036,.085),(.034,.085),(.004,.05)],(0,0,0),'clear',18); ball(.031,(0,0,.092),'jsorb'); ball(.022,(.008,0,.122),'jsorb'); leafm((0,0,.135),(.4,.3,.6),.035,.018,'ancha','leafg',.3); save('z_sorbete')
import math as _m
w=[(0,0)]+[(.10*_m.cos(_m.radians(a)),.10*_m.sin(_m.radians(a))) for a in range(-24,25,8)]
def pie(z0,z1,m,k=1.0): n=len(w); v=[(x*k,y*k,z0) for x,y in w]+[(x*k,y*k,z1) for x,y in w]; link(mesh(v,[tuple(range(n))[::-1],tuple(range(n,2*n))]+[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)]),'pie',m)
cyl(.075,.006,(.05,0,.003),'offw',n=24); pie(.006,.018,'crust',1.05); pie(.018,.045,'jtarta'); pie(.045,.058,'offw',.98); ball(.010,(.075,0,.064),'offw'); save('z_tarta')
# máquina del obrador: bancada, depósito de cristal, prensa, mandos y bandeja
box((1.55,.75,.86),(0,0,.46),'inox',.02); box((1.60,.80,.05),(0,0,.90),'inox',.01); box((1.45,.02,.22),(0,-.385,.72),'iron',.004); box((.26,.01,.12),(-.45,-.400,.72),'ledg',.002); [cyl(.024,.03,(-.05+i*.11,-.405,.72),c,(90,0,0),14) for i,c in enumerate(('ledr','wlemon','black','black'))]; box((1.5,.70,.06),(0,.02,.03),'black',.004)
lathe([(.20,0),(.22,.02),(.22,.60),(.20,.62)],(-.48,.12,.93),'clear',28); cyl(.235,.06,(-.48,.12,1.57),'inox',n=28); cyl(.235,.05,(-.48,.12,.945),'inox',n=28); tube([(-.48,.12,1.60),(-.48,.12,1.78),(.12,.12,1.78),(.12,.12,1.52)],.030,'inox')
box((.46,.42,.50),(.12,.12,1.28),'teal',.03); box((.34,.02,.10),(.12,-.095,1.40),'offw',.004); cyl(.05,.16,(.12,.10,1.00),'chrome',n=16); lathe([(.10,0),(.24,.20),(.235,.20),(.09,.01)],(.12,.12,1.53),'inox',26)
[ball(.045,(.12+.10*math.cos(a),.12+.10*math.sin(a),1.70),'wlemon',(1,1.15,1)) for a in(0,1.3,2.5,3.8,5.1)]
box((.46,.42,.02),(.52,-.10,.935),'black',.006); [box((.46,.015,.03),(.52,-.10+s*.205,.955),'black',.003) for s in(-1,1)]; save('maquina_zumo')
box((.44,.32,.020),(0,0,.01),'black',.005); [box((.44,.015,.03),(0,s*.155,.03),'black',.003) for s in(-1,1)]; save('bandeja')
# caja registradora
box((.36,.34,.12),(0,0,.06),'teal',.02); box((.34,.22,.10),(0,.05,.16),'teal',.02,(-14,0,0)); box((.24,.02,.14),(0,.13,.27),'black',.01,(-10,0,0)); box((.20,.004,.10),(0,.118,.27),'tvon',.002,(-10,0,0))
for i in range(4):
    for k in range(3): box((.035,.025,.012),(-.10+i*.055,-.06+k*.045,.205+k*.012),'cream',.004,(-14,0,0))
save('caja_reg')
# nevera de productos (abierta por delante), mostrador, cartel de venta y mesa de terraza
box((1.18,.04,2.0),(0,.26,1.0),'dirty',.006); [box((.04,.54,2.0),(s*.57,0,1.0),'teal',.008) for s in(-1,1)]; box((1.18,.56,.16),(0,0,.08),'teal',.01); box((1.18,.56,.20),(0,0,1.98),'teal',.01); box((1.06,.02,.10),(0,-.275,1.98),'cream',.004)
for z in(.55,.98,1.41): box((1.10,.48,.018),(0,0,z),'clear',.003); box((1.10,.012,.03),(0,-.24,z),'inox',.003)
box((1.0,.03,.02),(0,-.20,1.865),'bulb',.002); save('nevera_tienda')
box((6.0,.62,.95),(0,0,.475),'T_veta',.01); box((6.2,.76,.06),(0,0,.98),'cream',.012); [box((.92,.02,.70),(-2.5+i*1.0,-.315,.50),'teal',.012) for i in range(6)]; box((6.0,.02,.10),(0,-.30,.06),'black',.003); save('mostrador')
[box((.09,.09,2.6),(s*.85,0,1.3),'T_veta',.01) for s in(-1,1)]; box((1.95,.05,1.15),(0,-.06,1.85),'offw',.01); box((1.95,.02,.36),(0,-.09,2.24),'wine',.004); save('cartel_venta')
cyl(.36,.03,(0,0,.74),'cream',n=30); cyl(.03,.72,(0,0,.37),'iron',n=14); cyl(.20,.02,(0,0,.01),'iron',n=24)
for a in(0,180): x=.62*math.cos(math.radians(a)); cyl(.17,.03,(x,0,.47),'teal',n=24); cyl(.018,.46,(x,0,.23),'iron',n=10); cyl(.13,.015,(x,0,.008),'iron',n=20)
save('mesa_tienda')

# --- versión 22: baúl, hacha, almacén del obrador y edificios lejanos
C.update({'yellow2':(.72,.45,.03,.5,0),'redsafe':(.48,.02,.02,.4,0),'sack':(.42,.33,.20,.95,0),'stone2':(.40,.38,.34,.9,0),'glasswin':(.08,.11,.15,.15,0),'plast':(.50,.47,.41,.9,0),'plast2':(.36,.24,.17,.9,0),'roofd':(.13,.07,.055,.9,0)})
box((1.20,.60,.46),(0,0,.25),'T_veta',.012)
for x in(-.46,.46): box((.07,.62,.48),(x,0,.25),'iron',.004)
box((1.24,.64,.05),(0,0,.03),'T_veta',.008); [box((1.22,.10,.04),(0,-.25+i*.125,.50+.07*math.cos((i-2)*.62)),'T_veta',.006,((i-2)*-16,0,0)) for i in range(5)]; box((.14,.03,.13),(0,-.315,.42),'brass',.01); [tube([(s*.62,-.10,.32),(s*.67,-.07,.24),(s*.67,.07,.24),(s*.62,.10,.32)],.012,'iron') for s in(-1,1)]
tube([(-.30,.33,.02),(-.22,.36,1.25)],.018,'T_oak'); box((.17,.02,.24),(-.31,.325,.13),'iron',.02); save('baul')
tube([(0,0,-.30),(0,.01,.02),(0,0,.34)],.017,'T_oak',10); box((.10,.040,.095),(-.005,0,.305),'iron',.008); box((.10,.024,.125),(.075,0,.303),'iron',.006); box((.045,.012,.165),(.135,0,.300),'inox',.004); save('hacha')
cyl(.13,.22,(0,0,.11),'T_bark',n=14); cyl(.118,.012,(0,0,.225),'T_oak',n=14); save('tocon')
[cyl(.055,.85,(-.12+.12*i,0,.06),'T_bark',(90,0,0),10) for i in range(3)]; [cyl(.05,.80,(-.06+.12*i,.02,.16),'T_bark',(90,0,0),10) for i in range(2)]; save('lena')
# estantería de almacén: montantes perforados y cuatro baldas
for sx in(-1,1):
    for sy in(-1,1): box((.045,.045,2.25),(sx*.92,sy*.25,1.125),'navy',.004)
    tube([(sx*.92,-.25,.30),(sx*.92,.25,.95)],.010,'navy',6); tube([(sx*.92,.25,1.2),(sx*.92,-.25,1.9)],.010,'navy',6)
for z in(.16,.78,1.40,2.02): box((1.88,.52,.035),(0,0,z),'T_oak',.004); [box((1.84,.03,.07),(0,s*.25,z-.03),'yellow2',.003) for s in(-1,1)]
save('rack_almacen')
# saco de azúcar, garrafas, carretilla, palé, fregadero, extintor, ficha de turnos
box((.44,.28,.58),(0,0,.29),'sack',.09); box((.30,.01,.24),(0,-.143,.31),'offw',.002); box((.40,.16,.05),(0,0,.585),'sack',.02); save('saco_azucar')
lathe([(.13,0),(.15,.03),(.15,.30),(.06,.40),(.05,.44)],(0,0,0),'clear',20); lathe([(1e-5,.01),(.135,.03),(.135,.26),(1e-5,.26)],(0,0,0),'jclasica',20); cyl(.055,.03,(0,0,.455),'navy',n=16); save('garrafa')
[tube([(s*.19,0,.16),(s*.19,.03,1.15),(s*.19,.16,1.28)],.016,'redsafe') for s in(-1,1)]; [tube([(-.19,.01,z),(.19,.01,z)],.012,'redsafe') for z in(.45,.80,1.12)]; box((.46,.26,.02),(0,-.14,.05),'inox',.004); [cyl(.11,.05,(s*.25,.05,.11),'black',(0,90,0),18) for s in(-1,1)]; save('carretilla')
[box((1.1,.12,.025),(0,-.40+i*.20,.135),'T_oak',.003) for i in range(5)]; [box((.10,.92,.09),(x,0,.075),'T_oak',.003) for x in(-.48,0,.48)]; [box((1.1,.12,.02),(0,y,.015),'T_oak',.003) for y in(-.4,0,.4)]; save('pale')
box((.80,.62,.05),(0,0,.90),'inox',.01); [box((.05,.05,.88),(sx*.36,sy*.27,.44),'inox',.006) for sx in(-1,1) for sy in(-1,1)]; box((.56,.42,.24),(0,-.02,.80),'inox',.02); box((.50,.36,.02),(0,-.02,.925),'iron',.01); box((.80,.03,.36),(0,.30,1.10),'inox',.006); tube([(0,.24,.92),(0,.24,1.25)]+arc((0,.13,1.25),.11,0,170,8,'yz'),.014,'chrome'); save('fregadero')
cyl(.075,.42,(0,0,.24),'redsafe',n=20); ball(.075,(0,0,.45),'redsafe',(1,1,.6)); cyl(.02,.08,(0,0,.53),'black',n=10); tube([(0,-.02,.56),(.10,-.05,.50),(.11,-.05,.20)],.012,'black'); box((.09,.004,.14),(0,-.076,.28),'offw',.002); save('extintor')
box((.62,.03,.86),(0,0,0),'T_veta',.006); box((.56,.02,.80),(0,-.012,0),'paper',.002); [box((.44,.004,.012),(0,-.024,.26-i*.085),'iron',.001) for i in range(7)]; box((.44,.004,.05),(0,-.024,.34),'wine',.001); save('tablon')
for x in(-.45,.45): tube([(x,0,0),(x,0,.28)],.006,'iron',6)
box((1.3,.16,.07),(0,0,-.03),'dirty',.01); box((1.2,.10,.02),(0,0,-.072),'bulb',.004); save('tubo_luz')
# herramienta del brazo del sótano
box((.16,.16,.20),(0,0,.10),'iron',.02); cyl(.055,.05,(0,0,-.02),'chrome',n=18)
for a in(0,120,240): c,s=math.cos(math.radians(a)),math.sin(math.radians(a)); tube([(.045*c,.045*s,-.03),(.11*c,.11*s,-.10),(.07*c,.07*s,-.20)],.011,'inox',8)
box((.06,.01,.03),(0,-.085,.13),'ledg',.002); save('pinza')
# edificios del pueblo, para verlos de lejos
def windows(w,d,z0,rows,cols,step=2.6):
    for r in range(rows):
        for c in range(cols):
            x=(c-(cols-1)/2)*w/cols
            for s in(-1,1): box((w/cols*.5,.08,1.3),(x,s*(d/2+.01),z0+r*step),'glasswin',.01)
        for c in range(3):
            y=(c-1)*d/3
            for s in(-1,1): box((.08,d/3*.5,1.3),(s*(w/2+.01),y,z0+r*step),'glasswin',.01)
box((15,11,13.5),(0,0,6.75),'plast',.05); box((15.5,11.5,.5),(0,0,13.6),'roofd',.05); box((3,2.5,2),(3,0,14.6),'plast2',.05); windows(15,11,2.0,5,6); save('bloque')
box((20,9,8.2),(0,0,4.1),'plast2',.05); box((20.5,9.5,.45),(0,0,8.3),'roofd',.05); windows(20,9,2.0,3,8); box((18,.6,.15),(0,-4.7,3.3),'wine',.02); save('bloque2')
for a in range(0,360,60): c,s=math.cos(math.radians(a)),math.sin(math.radians(a)); tube([(3.2*c,3.2*s,0),(2.3*c,2.3*s,13)],.16,'dirty',8)
for z,r in((4.2,2.95),(8.6,2.6)): tube([(r*math.cos(math.radians(a)),r*math.sin(math.radians(a)),z) for a in range(0,361,60)],.08,'dirty',6)
lathe([(1e-5,12.4),(2.2,13),(3.3,14.2),(3.3,18),(2.9,18.5),(1e-5,20.2)],(0,0,0),'offw',26); lathe([(3.33,15.2),(3.33,16.9)],(0,0,0),'yellow2',26); save('deposito_agua')
box((8,16,7),(0,0,3.5),'offw',.05); link(mesh([(-4.4,-8.3,7),(4.4,-8.3,7),(0,-8.3,11.5),(-4.4,8.3,7),(4.4,8.3,7),(0,8.3,11.5)],[(0,1,2),(5,4,3),(0,2,5,3),(2,1,4,5),(0,3,4,1)]),'tejado','roofd'); box((3.6,3.6,13),(0,-8.6,6.5),'offw',.05); link(mesh([(-2.1,-10.7,13),(2.1,-10.7,13),(2.1,-6.5,13),(-2.1,-6.5,13),(0,-8.6,19.5)],[(0,1,4),(1,2,4),(2,3,4),(3,0,4),(3,2,1,0)]),'aguja','roofd'); box((1.1,.1,2.2),(0,-10.42,9.5),'glasswin',.02); box((1.8,.1,3),(0,-10.42,1.5),'wine',.02); [box((.08,1.0,2.8),(s*4.02,-4.5+i*4,3.8),'glasswin',.02) for s in(-1,1) for i in range(3)]; save('iglesia')
