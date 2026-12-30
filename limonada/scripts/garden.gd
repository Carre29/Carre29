class_name Garden
extends Node3D
## Dibuja el estado de Sim: huerto, puesto, clientes, ladrón. No cambia nada.

const LAPTOP := Sim.STAND + Vector3(-0.95, 0.76, -0.05)
const PRESS := Sim.STAND + Vector3(0.95, 0.76, -0.05)
const HATCH := Vector3(7.6, 0, -1.2)
const FRUIT_AT: Array[Vector3] = [Vector3(0.12, 1.08, 0.64), Vector3(-0.52, 1.30, 0.42), Vector3(0.62, 1.34, 0.26), Vector3(0.24, 1.60, 0.52), Vector3(-0.64, 1.02, 0.10)]

var sim: Sim
var _plots: Array[Dictionary] = []
var _people := {}
var _thief: Person
var _fence: Node3D
var _business: Node3D
var _glasses: Array[Node3D] = []
var _crate: Array[Node3D] = []
var _boards: Array[Node3D] = []
var _awning: Node3D
var _hand_press: Node3D
var _juicer: Node3D
var _price: Label3D
var _lid: Node3D
var _glow: OmniLight3D
var _soil := {}
var _buyers := {}
var _cop: Person


func _ready() -> void:
	Scenery.build(self)
	for i in Sim.PLOTS.size():
		_make_plot(i)
	_make_stand()
	_make_hatch()


# Superficie de tierra con surcos, baja en los bordes.
static func _soil_mesh() -> ArrayMesh:
	var n := 28
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var noise := FastNoiseLite.new()
	noise.frequency = 1.3
	for z in n + 1:
		for x in n + 1:
			var p := Vector2(x, z) / n - Vector2(0.5, 0.5)
			var h := 0.13 + 0.03 * sin(p.y * TAU * 5.0) + 0.04 * noise.get_noise_2d(p.x * 6, p.y * 6)
			st.set_uv(p + Vector2(0.5, 0.5))
			st.add_vertex(Vector3(p.x * Scenery.CELL, h, p.y * Scenery.CELL))
	for z in n:
		for x in n:
			var a := z * (n + 1) + x
			for k in [a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1]:
				st.add_index(k)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


func _soil_mat(wet: int) -> StandardMaterial3D:
	if not _soil.has(wet):
		var m := StandardMaterial3D.new()
		Props.texture_set(m, "soil")
		m.albedo_color = [Color(1.5, 1.35, 1.15), Color(1.05, 0.98, 0.92), Color(0.68, 0.60, 0.56)][wet]
		_soil[wet] = m
	return _soil[wet]


func _make_plot(i: int) -> void:
	var root := Node3D.new()
	root.position = Sim.PLOTS[i]
	add_child(root)
	var bed := Node3D.new()
	root.add_child(bed)
	var soil := MeshInstance3D.new()
	soil.mesh = _soil_mesh()
	soil.rotation.y = PI * (i % 2)
	bed.add_child(soil)
	var c := Scenery.CELL
	var edges := {}
	for d: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var along_x := absf(d.z) > 0.5
		edges[d] = Props.box(bed, Vector3(c + 0.06 if along_x else 0.05, 0.2, 0.05 if along_x else c + 0.06), d * c / 2 + Vector3(0, 0.08, 0), Props.mat("T_dark"))
	var lawn := Scenery.grass_patch(self, Sim.PLOTS[i], Vector2(c - 0.25, c - 0.25), 110, func(_p: Vector3) -> bool: return true)
	var tree := Props.make("props/limonero", root, Vector3(0, 0.05, 0), i * 2.1)
	var young := Props.make("props/plantel", root, Vector3(0, 0.05, 0), i * 1.3)
	var fruit: Array[Node3D] = []
	for pos in FRUIT_AT:
		var holder := Node3D.new()
		root.add_child(holder)
		holder.position = pos
		Props.make("props/limon", holder, Vector3(0, -0.07, 0), pos.x * 9.0, 1.25)
		# Otro al lado contrario, para que se vean desde cualquier sitio.
		Props.make("props/limon", holder, Vector3(-2.0 * pos.x, 0.05, -2.0 * pos.z), pos.x * 5.0, 1.25)
		fruit.append(holder)
	var bugs: Array[Node3D] = []
	for k in 14:
		var b := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.018
		s.height = 0.05
		s.radial_segments = 8
		s.rings = 4
		b.mesh = s
		b.material_override = Props.color(Color(0.06, 0.07, 0.03) if k % 3 else Color(0.35, 0.10, 0.03), 0.3)
		root.add_child(b)
		bugs.append(b)
	var spr := Node3D.new()
	root.add_child(spr)
	Props.make("props/aspersor", spr, Vector3(0.85, 0.02, 0.85), 0.0, 1.2)
	drops(spr, Vector3(0.85, 0.42, 0.85), true)
	_plots.append({"bed": bed, "soil": soil, "edges": edges, "lawn": lawn, "tree": tree, "young": young, "fruit": fruit,
		"bugs": bugs, "spr": spr, "status": Props.label(root, "", Vector3(0, 2.2, 0), 34)})


static func drops(parent: Node3D, pos: Vector3, always: bool, col := Color(0.75, 0.88, 0.95, 0.75)) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var m := SphereMesh.new()
	m.radius = 0.008
	m.height = 0.03
	m.radial_segments = 6
	m.rings = 3
	p.mesh = m
	var mt := StandardMaterial3D.new()
	mt.albedo_color = col
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.roughness = 0.1
	p.material_override = mt
	p.amount = 60
	p.lifetime = 0.7
	p.direction = Vector3(-0.7, 1, -0.7) if always else Vector3(0, 0, -1)
	p.spread = 28 if always else 14
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 3.2
	p.position = pos
	p.emitting = always
	parent.add_child(p)
	return p


func _make_stand() -> void:
	var s := Node3D.new()
	s.position = Sim.STAND
	add_child(s)
	Props.make("props/mesa", s)
	Props.make("props/silla", s, Vector3(-0.75, 0, -0.95), 0.35)
	Props.wall(self, Vector3(2.65, 2, 0.8), Sim.STAND + Vector3(0, 1, 0))
	# Todo esto aparece al empezar el negocio.
	_business = Node3D.new()
	s.add_child(_business)
	Props.make("props/portatil", _business, LAPTOP - Sim.STAND, PI, 1.15)
	_hand_press = Props.make("props/exprimidor", _business, PRESS - Sim.STAND, PI)
	_juicer = Props.make("props/exprimidora", _business, PRESS - Sim.STAND, PI)
	Props.make("props/jarra", _business, Vector3(0.52, 0.763, 0.05), 0.6)
	for i in 12:
		_glasses.append(Props.make("props/vaso", _business, Vector3(-0.42 + (i % 6) * 0.13, 0.763, 0.22 - (i / 6) * 0.13), i * 1.7))
	var crate := Props.make("props/caja", _business, Vector3(1.75, 0, -0.1), 0.25, 1.15)
	for i in 24:
		var l := Props.make("props/limon", crate, Vector3(-0.165 + (i % 4) * 0.11, 0.065 + (i / 12) * 0.075, -0.10 + (i / 4 % 3) * 0.10), 0.0, 0.95)
		l.rotation = Vector3(1.45, 1.57 + sin(i * 1.9) * 0.4, 0.2)
		_crate.append(l)
	var board := Props.box(_business, Vector3(1.9, 0.42, 0.025), Vector3(0, 0.47, 0.39), Props.mat("T_fence"))
	Props.label(board, "LIMONADA", Vector3(-0.27, 0.0, 0.016), 62, Color(0.55, 0.36, 0.03), false)
	_price = Props.label(board, "", Vector3(0.64, 0.0, 0.016), 42, Color(0.2, 0.2, 0.2), false)
	for i in 2:
		var b := Props.make("props/pizarra", _business, Vector3(-2.2 if i == 0 else 3.1, 0, 0.75), 0.3 if i == 0 else -0.3)
		var t := Props.label(b, "LIMONADA\nFRESCA\n\nhecha aquí", Vector3(0, 0.55, 0.205), 34, Color(0.95, 0.93, 0.85), false)
		t.rotation.x = deg_to_rad(-14)
		_boards.append(b)
	_awning = Props.make("props/toldo", _business)


func _make_hatch() -> void:
	var h := Props.make("props/trampilla_marco", self, HATCH)
	_lid = Node3D.new()
	_lid.position = Vector3(0, 0.10, -0.79)
	h.add_child(_lid)
	Props.make("props/trampilla_tapa", _lid)
	_glow = OmniLight3D.new()
	_glow.light_color = Color(0.62, 0.32, 1.0)
	_glow.omni_range = 5
	_glow.position = Vector3(0, 0.6, 0)
	h.add_child(_glow)


# ------------------------------------------------------------ Cada fotograma ---

func update(dt: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	_business.visible = sim.started
	for i in _plots.size():
		_draw_plot(i, now)
	for i in _glasses.size():
		_glasses[i].visible = i < sim.glasses
	for i in _crate.size():
		_crate[i].visible = i < sim.lemons
	for i in _boards.size():
		_boards[i].visible = sim.up.sign > 0
	_awning.visible = sim.up.sign > 1
	_price.text = Sim.euros(sim.price)
	_hand_press.visible = sim.up.juicer == 0
	_juicer.visible = sim.up.juicer > 0
	_juicer.rotation.z = sin(now * 50) * 0.008 if sim.juicer_running() else 0.0
	if sim.up.fence > 0 and _fence == null:
		_fence = Scenery.fence(self)
	_lid.rotation.x = lerp_angle(_lid.rotation.x, -1.9 if sim.hatch_open else 0.0, minf(1.0, dt * 2))
	_glow.light_energy = 0.9 * (1.0 + 0.3 * sin(now * 2)) if sim.hatch_open else 0.0
	_draw_people(dt)
	_draw_secret(dt)


func _draw_plot(i: int, now: float) -> void:
	var p := sim.plots[i]
	var v := _plots[i]
	v.bed.visible = p.owned
	v.lawn.visible = not p.owned
	if p.owned:
		v.soil.material_override = _soil_mat(0 if p.water <= 0.0 else 1 if p.water < 0.35 else 2)
		for d: Vector3 in v.edges:
			v.edges[d].visible = not _owned_at(Sim.PLOTS[i] + d * Scenery.CELL)
	v.young.visible = p.planted and p.growth < 0.35
	v.tree.visible = p.planted and p.growth >= 0.35
	v.young.scale = Vector3.ONE * lerpf(0.8, 1.5, p.growth / 0.35)
	var size := lerpf(0.35, 1.0, clampf((p.growth - 0.35) / 0.65, 0.0, 1.0))
	v.tree.scale = Vector3.ONE * size
	v.spr.visible = p.owned and sim.up.sprinkler > 0
	for k in v.fruit.size():
		v.fruit[k].visible = k < p.ripe
	for k in v.bugs.size():
		var b: Node3D = v.bugs[k]
		b.visible = p.bugs > 0.0 and k < 4 + p.bugs * 10
		if b.visible:
			var a: float = now * (0.8 + k * 0.11) + k * 1.9
			b.position = Vector3(cos(a) * 0.72, 1.2 * size + sin(a * 1.7 + k) * 0.45, sin(a) * 0.72)
	var text := ""
	var col := Color.WHITE
	if p.planted:
		if p.bugs > 0.0:
			text = "¡Bichos!"
			col = Color(1.0, 0.55, 0.35)
		elif p.water <= 0.0:
			text = "Necesita agua"
			col = Color(0.6, 0.85, 1.0)
		elif p.ripe >= Sim.MAX_RIPE:
			text = "Listo para recoger"
			col = Color(1.0, 0.87, 0.3)
	v.status.text = text
	v.status.modulate = col
	v.status.position.y = lerpf(0.9, 2.15, p.growth)


# Compradores de los pedidos aceptados y policía de paso.
func _draw_secret(dt: float) -> void:
	var seen := {}
	for o in sim.cellar.orders:
		if not o.accepted:
			continue
		seen[o.id] = true
		if not _buyers.has(o.id):
			var n := Person.create("raro1" if o.look % 2 else "raro2")
			n.position = o.pos
			# Se ve a través de las paredes para saber adónde ir.
			n.say.no_depth_test = true
			n.say.fixed_size = true
			n.say.pixel_size = 0.0011
			n.say.modulate = Color.WHITE
			n.say.outline_modulate = Color(0.30, 0.10, 0.45)
			n.say.outline_size = 14
			add_child(n)
			_buyers[o.id] = n
		var who: Person = _buyers[o.id]
		who.say.text = "Pedido: %d × %s" % [o.qty, Cellar.PLANTS[o.plant].name]
		who.move(o.pos, dt, 0.0 if o.place == 0 else -PI / 2 if o.place == 1 else PI)
	for id: int in _buyers.keys():
		if not seen.has(id):
			_buyers[id].queue_free()
			_buyers.erase(id)
	if sim.cellar.cop.is_empty():
		if _cop:
			_cop.queue_free()
			_cop = null
	else:
		if not _cop:
			_cop = Person.create("poli")
			_cop.position = sim.cellar.cop.pos
			add_child(_cop)
		_cop.move(sim.cellar.cop.pos, dt)


func _owned_at(pos: Vector3) -> bool:
	for k in Sim.PLOTS.size():
		if Sim.PLOTS[k].distance_to(pos) < 0.5:
			return sim.plots[k].owned
	return false


func _draw_people(dt: float) -> void:
	var seen := {}
	var first := true
	for c in sim.customers:
		seen[c.id] = true
		if not _people.has(c.id):
			var n := Person.create(Person.LOOKS[c.look % Person.LOOKS.size()])
			n.position = c.pos
			add_child(n)
			_people[c.id] = n
		var who: Person = _people[c.id]
		who.say.modulate = Color.WHITE
		who.say.text = ""
		if c.say_t > 0.0:
			who.say.text = c.say
		elif c.state == "queue":
			# Solo habla el primero de la cola, para que no se pisen los textos.
			if first:
				who.say.text = "Una limonada, por favor" if c.patience > 0.4 else "¿Me atiendes ya?"
			first = false
			if c.patience <= 0.4:
				who.say.modulate = Color(1.0, 0.6, 0.45)
		who.move(c.pos, dt, PI if c.state == "queue" else NAN)
	for id: int in _people.keys():
		if not seen.has(id):
			_people[id].queue_free()
			_people.erase(id)
	if sim.thief.is_empty():
		if _thief:
			_thief.queue_free()
			_thief = null
	else:
		if not _thief:
			_thief = Person.create("ladron")
			_thief.position = sim.thief.pos
			_thief.say.text = "¡Ladrón!"
			_thief.say.modulate = Color(1.0, 0.4, 0.3)
			add_child(_thief)
		_thief.move(sim.thief.pos, dt, PI, "sneak")
