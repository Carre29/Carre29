"""Monta personas a partir de los datos CC0 de MakeHuman y las exporta a GLB.
Uso: python3 person.py <nombre> ..."""
import sys, os, math, json, numpy as np, bpy
from mathutils import Matrix, Vector
from PIL import Image, ImageEnhance
sys.path.insert(0, os.path.dirname(__file__)); import mh
OUT = os.environ.get('OUT', 'out'); TMP = os.environ.get('TMPD', 'tmp'); os.makedirs(OUT, exist_ok=True); os.makedirs(TMP, exist_ok=True)

P = {  # sexo, raza, edad 0 joven..1 mayor, músculo/peso -1..1, altura -1..1, piel, pelo, tinte pelo, ropa, tinte ropa, zapatos
 'ana':   ('female','caucasian',.10,-.1,-.2, .0,'young_caucasian_female','ponytail01',(1,1,1),'female_casualsuit01',None,'shoes02'),
 'marta': ('female','caucasian',.45, .0, .5,-.2,'middleage_caucasian_female','bob01',(.75,.6,.5),'female_casualsuit02',None,'shoes05'),
 'lucia': ('female','african',.10,-.1, .0,-.1,'young_african_female','afro01',(1,1,1),'female_casualsuit02',None,'shoes05'),
 'mei':   ('female','asian',  .15,-.1,-.3,-.2,'young_asian_female','bob02',(.22,.18,.17),'toigo_halter_dress_midi',None,'shoes02'),
 'paco':  ('male','caucasian',.55, -.2, .7,.1,'middleage_caucasian_male','short04',(.8,.8,.8),'male_casualsuit04',None,'shoes01'),
 'luis':  ('male','caucasian',.10, .0, .0, .05,'young_caucasian_male','short02',(1,1,1),'male_casualsuit06',None,'shoes04'),
 'omar':  ('male','african',  .15, .1, .1, .1,'young_african_male','short04',(.35,.3,.3),'male_casualsuit02',None,'shoes01'),
 'kenji': ('male','asian',    .20, .0,-.1, .0,'young_asian_male','short01',(.45,.4,.4),'male_casualsuit05',None,'shoes04'),
 'jordi': ('male','caucasian',.90,-.3, .3,-.2,'old_caucasian_male','short04',(2.2,2.3,2.4),'male_casualsuit03',None,'shoes01'),
 'padre': ('male','caucasian',.70, -.2, .7,-.1,'middleage_caucasian_male','short04',(1.5,1.5,1.5),'male_casualsuit01',None,'shoes04'),
 'madre': ('female','caucasian',.65, .0, .4,-.2,'middleage_caucasian_female','toigo_curled_under_bob',(1,1,1),'female_elegantsuit01',None,'shoes05'),
 'ladron':('male','caucasian',.20, .1,-.2, .0,'young_caucasian_male','short04',(.25,.22,.2),'male_casualsuit04','dark','shoes01'),
}
# Logotipos que hay que borrar y zonas de camiseta, en fracción de la textura
LOGO = {'female_casualsuit01':[(.70,.14,.88,.32)],'female_casualsuit02':[(.70,.14,.88,.32)],'male_casualsuit04':[(.485,.09,.63,.24)],
        'male_casualsuit06':[(.19,.10,.31,.18),(.44,.11,.64,.21)],'male_casualsuit02':[(.485,.09,.63,.24)]}
TEE = {'female_casualsuit01':[(0,0,1,.41),(.725,.41,1,.87)],'female_casualsuit02':[(0,0,1,.40),(.725,.56,1,.87)],'male_casualsuit04':[(0,0,1,.41)],
       'male_casualsuit06':[(0,0,1,.43)],'male_casualsuit02':[(0,0,1,.41),(.70,.41,1,1)]}
SHIRT = {'ana':(.80,.60,.24),'marta':(.42,.52,.45),'lucia':(.70,.27,.22),'paco':(.27,.36,.27),'luis':(.82,.81,.77),'omar':(.50,.52,.55)}
KEEP = ['root','spine05','spine04','spine03','spine02','spine01','neck01','neck02','neck03','head'] + [b+s for s in ('.L','.R') for b in
  ('pelvis','clavicle','shoulder01','upperarm01','upperarm02','lowerarm01','lowerarm02','wrist','upperleg01','upperleg02','lowerleg01','lowerleg02','foot')]
bm, ba = mh.load('base.pack'); tm, ta = mh.load('targets.pack')
BASE = ba['positions'].reshape(-1,3)
def target(name):
    start, n, sc = tm['targets'][name]; s = slice(start, start+n)
    idx = np.cumsum(ta['idx'][s].astype(np.int64)) if DELTA else ta['idx'][s].astype(np.int64)
    d = np.stack([(ta[c+'lo'][s].astype(np.uint16) | (ta[c+'hi'][s].astype(np.uint16) << 8)) for c in 'xyz'],1)
    d = np.cumsum(d.astype(np.uint16),0).astype(np.uint16).view(np.int16) if XYZDELTA else d.view(np.int16)
    return idx, d*sc
DELTA, XYZDELTA = True, True

def shape(sex, race, age, mus, wei, hei):
    v = BASE.astype(np.float64).copy()
    def add(name, w):
        if w > 1e-3 and name in tm['targets']:
            i, d = target(name); np.add.at(v, i, d*w)
    ages = {'young': 1-age, 'old': age}
    tri = lambda x, n: {'min'+n: max(0,-x), 'average'+n: 1-abs(x), 'max'+n: max(0,x)}
    for a, wa in ages.items():
        add(f'macrodetails/{race}-{sex}-{a}', wa)
        for m, wm in tri(mus,'muscle').items():
            for g, wg in tri(wei,'weight').items():
                add(f'macrodetails/universal-{sex}-{a}-{m}-{g}', wa*wm*wg)
                add(f'macrodetails/proportions/{sex}-{a}-{m}-{g}-idealproportions', wa*wm*wg*.4)
                for h, wh in tri(hei,'height').items():
                    add(f'macrodetails/height/{sex}-{a}-{m}-{g}-{h}', wa*wm*wg*wh)
                add(f'breast/{sex}-{a}-{m}-{g}-averagecup-averagefirmness', wa*wm*wg)
    return v

def b(v): v = np.asarray(v); return np.stack([v[:,0], -v[:,2], v[:,1]],1)*.1  # a metros y ejes de Blender

# ----- pesos reducidos a los huesos importantes
bones = {x['name']: x for x in bm['bones']}; names = [x['name'] for x in bm['bones']]
def anc(n):
    while n not in KEEP: n = bones[n]['parent']
    return n
CMAP = np.array([KEEP.index(anc(n)) for n in names])
W = np.zeros((len(BASE), len(KEEP)))
off = ba['wOff']; rows = np.repeat(np.arange(len(BASE)), np.diff(off.astype(np.int64)))
np.add.at(W, (rows, CMAP[ba['wBone']]), ba['wVal'])

def tex(name, fn=None, size=1024):
    if name.startswith('hair'): size = 512
    im = Image.open(mh.ROOT+'textures/'+name); im.load()
    alpha = im.mode in ('RGBA','LA','P')
    im = im.convert('RGBA' if alpha else 'RGB')
    if max(im.size) > size: im = im.resize((size*im.width//max(im.size), size*im.height//max(im.size)), Image.LANCZOS)
    if fn: im = fn(im)
    p = os.path.abspath(f'{TMP}/{WHO}_{os.path.splitext(name)[0]}.{"png" if alpha else "jpg"}')
    im.save(p, **({} if alpha else {'quality': 88})); return p

def material(name, diffuse, normal=None, rough=.8, mask=False):
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; bsdf = nt.nodes['Principled BSDF']
    t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(diffuse)
    nt.links.new(t.outputs[0], bsdf.inputs['Base Color'])
    bsdf.inputs['Roughness'].default_value = rough
    if mask:
        c = nt.nodes.new('ShaderNodeMath'); c.operation = 'GREATER_THAN'; c.inputs[1].default_value = .45
        nt.links.new(t.outputs[1], c.inputs[0]); nt.links.new(c.outputs[0], bsdf.inputs['Alpha'])
    m.use_backface_culling = not mask
    if normal:
        n = nt.nodes.new('ShaderNodeTexImage'); n.image = bpy.data.images.load(normal); n.image.colorspace_settings.name = 'Non-Color'
        k = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(n.outputs[0], k.inputs[1]); nt.links.new(k.outputs[0], bsdf.inputs['Normal'])
    return m

def make(name, verts, sizes, fv, fuv, uvs, weights, mat, keepface=None):
    ends = np.cumsum(sizes); starts = ends-sizes
    faces, loops = [], []
    for i,(s,e) in enumerate(zip(starts, ends)):
        f = list(dict.fromkeys(fv[s:e].tolist()))
        if len(f) < 3 or (keepface is not None and not keepface[i]): continue
        faces.append(f); u = {}
        for k in range(s,e): u.setdefault(int(fv[k]), int(fuv[k]))
        loops += [u[x] for x in f]
    used = np.unique(np.concatenate([np.array(f) for f in faces])); re = -np.ones(len(verts), int); re[used] = np.arange(len(used))
    me = bpy.data.meshes.new(name); me.from_pydata(verts[used].tolist(), [], [[int(re[x]) for x in f] for f in faces]); 
    ul = me.uv_layers.new(name='UV'); ul.data.foreach_set('uv', uvs.reshape(-1,2)[loops].astype(np.float32).ravel())
    me.materials.append(mat); me.polygons.foreach_set('use_smooth', [True]*len(faces)); me.update()
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o)
    w = weights[used]
    top = np.argsort(-w,1)[:,:4]
    for j,b_ in enumerate(KEEP):
        g = o.vertex_groups.new(name=b_)
        for r,c in zip(*np.where(top == j)):
            if w[r,j] > .01: g.add([int(r)], float(w[r,j]), 'REPLACE')
    return o

def proxy(file, v):
    m, a = mh.load(file); r = a['refs'].reshape(-1,3).astype(int); w = a['weights'].reshape(-1,3); o = a['offsets'].reshape(-1,3)
    sc = np.array([abs(v[p,i]-v[q,i])/d for i,(p,q,d) in enumerate(m['scale'])])
    return m, a, (v[r]*w[:,:,None]).sum(1)+o*sc, (W[r]*w[:,:,None]).sum(1)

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
            for n_ in ('lowerarm02.','wrist.'): put(n_+s, Matrix.Rotation(math.radians(32*side), 3, axis), f)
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
    global WHO; WHO = who
    sex, race, age, mus, wei, hei, skin, hair, hdye, outfit, dye, shoes = P[who]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    v = shape(sex, race, age, mus, wei, hei)
    cat = json.load(open(mh.ROOT+'catalog.json'))
    parts, hidden = [], np.zeros(len(BASE), bool)
    def cloth(im):
        import cv2
        W_, H_ = im.size; a = np.asarray(im).copy()
        for x0,y0,x1,y1 in LOGO.get(outfit, []):
            mk = np.zeros((H_,W_),'uint8'); mk[int(y0*H_):int(y1*H_), int(x0*W_):int(x1*W_)] = 255
            soft = cv2.inpaint(a, mk, 5, cv2.INPAINT_TELEA); rnd = np.random.default_rng(1).normal(0,3,(H_,W_,1))
            a = np.where(mk[...,None] > 0, np.clip(soft+rnd,0,255), a).astype('uint8')
        if who in SHIRT:
            for x0,y0,x1,y1 in TEE[outfit]:
                s = np.s_[int(y0*H_):int(y1*H_), int(x0*W_):int(x1*W_)]
                l = a[s].astype(float).max(-1, keepdims=True); l = l/np.median(l)
                a[s] = (l.clip(.4,1.25)*np.array(SHIRT[who])*235).clip(0,255)
        im = Image.fromarray(a)
        if dye == 'dark':
            g = np.asarray(im.convert('L')).astype(float); g = (g/ max(1,g.mean())*34).clip(0,120)
            return Image.fromarray(np.stack([g*.95,g*.97,g*1.08],-1).clip(0,255).astype('uint8'))
        if dye:
            h = np.asarray(im.convert('HSV')).copy(); h[...,0] = (h[...,0].astype(int)+dye[0]//2) % 256; return Image.fromarray(h,'HSV').convert('RGB')
        return im
    def tint(im):
        a = np.asarray(im).astype(float).copy(); a[...,:3] = (a[...,:3]*np.array(hdye)).clip(0,255); return Image.fromarray(a.astype('uint8'), im.mode)
    lst = [('outfits',outfit,cloth),('shoes',shoes,cloth if dye=='dark' else None),('hair',hair,tint)]
    lst += [('eyebrows','eyebrow001' if sex=='female' else 'eyebrow006',None),('eyelashes','eyelashes01',None)]
    for kind, id_, fn in lst:
        c = next(x for x in cat[kind] if x['id'] == id_); m, a, pv, pw = proxy(c['file'], v); mt = c['material']
        if len(a.get('deleteVerts',[])): hidden[a['deleteVerts'].astype(int)] = True
        mat = material(kind, tex(mt['diffuse'], fn), tex(mt['normal'],None,512) if mt.get('normal') else None, mt['roughness'], mt['alpha'] != 'opaque')
        parts.append(make(kind, b(pv), a['faceSizes'].astype(int), a['faceVerts'], a['faceUVs'], a['uvs'], pw, mat))
    m, a, pv, pw = proxy('proxies/eyes_low-poly.pack', v)
    parts.append(make('eyes', b(pv), a['faceSizes'].astype(int), a['faceVerts'], a['faceUVs'], a['uvs'], pw, material('eyes', tex('eyes_brown.png' if race!='caucasian' or who in ('paco','padre','madre') else 'eyes_bluegreen.png',lambda i:i.convert('RGB'),256), None, .15)))
    fv = ba['faceVerts'].reshape(-1,4).astype(int); body = (ba['regions'][fv] < 200).all(1); vis = body & ~hidden[fv].all(1)
    sk = next(x for x in cat['skins'] if x['id'] == skin)['material']
    parts.append(make('skin', b(v), np.full(len(fv),4), ba['faceVerts'], ba['faceUVs'], ba['uvs'], W, material('skin', tex(sk['diffuse'], lambda im: Image.fromarray((np.asarray(im)*(np.array([1,.9,.82]) if race!='african' else np.array([1.12,1.05,1]))).clip(0,255).astype('uint8'))), None, .6), vis))
    # suelo en z = 0
    J = {k: Vector(b(v[ix].mean(0)[None])[0]) for k, ix in bm['joints'].items()}
    lowz = min((o.matrix_world @ x.co).z for o in parts for x in o.data.vertices)
    arm = bpy.data.objects.new('Armature', bpy.data.armatures.new('Armature')); bpy.context.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode='EDIT'); eb = arm.data.edit_bones
    up = Vector((0,0,-lowz)); jp = {}
    for n in KEEP:
        x = eb.new(n); x.head = J[bones[n]['head']]+up; x.tail = J[bones[n]['tail']]+up; jp[n] = x.head.copy()
        if bones[n]['parent']: x.parent = eb[anc(bones[n]['parent'])]
    bpy.ops.object.mode_set(mode='OBJECT')
    for o in parts:
        for x in o.data.vertices: x.co.z -= lowz
        o.parent = arm; md = o.modifiers.new('a','ARMATURE'); md.object = arm
    height = max(x.co.z for o in parts for x in o.data.vertices)
    animate(arm, jp)
    f = f'{OUT}/{who}.glb'
    bpy.ops.export_scene.gltf(filepath=os.path.abspath(f), export_format='GLB', export_animation_mode='NLA_TRACKS', export_image_format='AUTO', export_yup=True, export_def_bones=False, export_optimize_animation_size=True)
    print('HECHO', who, round(height,2), 'm', sum(len(o.data.polygons) for o in parts), 'caras', os.path.getsize(f)//1024, 'KB')
r = ba['regions']
if __name__ == '__main__':
    for w in sys.argv[1:]: build(w)
