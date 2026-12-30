class_name Garden
extends Node3D
## Dibuja el estado de Sim: plantas, puesto, clientes, ladrón. No cambia nada.

const PRESS := Vector3(5.6, 0, 1.6)
const LAPTOP := Vector3(1.2, 0.95, 7.2)
const HATCH := Vector3(7.6, 0, -4.2)

var sim: Sim
var _plots: Array[Dictionary] = []
var _people := {}
var _thief: Node3D
var _fence: Node3D
var _glasses: Array[Node3D] = []
var _signs: Array[Node3D] = []
var _hand_press: Node3D
var _juicer: Node3D
var _lid: Node3D
var _glow: OmniLight3D
var _sprinklers: Array[Node3D] = []


func _ready() -> void:
	Scenery.build(self)
	for i in Sim.PLOTS.size():
		_make_plot(i)
	_make_stand()
	_make_press()
	_make_hatch()


func _make_plot(i: int) -> void:
	var root := Node3D.new()
	root.position = Sim.PLOTS[i]
	add_child(root)
	var soil := Shapes.box(root, Vector3(2.0, 0.16, 2.0), Vector3(0, 0.05, 0), Color("7a5236"))
	var sale := Node3D.new()
	root.add_child(sale)
	Shapes.box(sale, Vector3(0.08, 0.7, 0.08), Vector3(0, 0.35, 0), Scenery.WOOD)
	Shapes.box(sale, Vector3(0.9, 0.4, 0.06), Vector3(0, 0.75, 0), Scenery.CREAM)
	var l := Shapes.label(sale, "EN VENTA", Vector3(0, 0.75, 0.04), 32, Color("3b2f2a"), false)
	l.outline_size = 0
	var tree := Node3D.new()
	root.add_child(tree)
	Shapes.tube(tree, 0.13, 0.08, 1.1, Vector3(0, 0.6, 0), Color("80583a"))
	Shapes.ball(tree, 0.7, Vector3(0, 1.55, 0), Color("4f9e45"))
	Shapes.ball(tree, 0.5, Vector3(0.38, 1.3, 0.22), Color("5cb04e"))
	Shapes.ball(tree, 0.48, Vector3(-0.38, 1.35, -0.1), Color("57a84a"))
	var fruit: Array[Node3D] = []
	var spots := [Vector3(0.1, 1.5, 0.72), Vector3(-0.42, 1.35, 0.5), Vector3(0.62, 1.4, 0.62), Vector3(0.3, 2.0, 0.5), Vector3(-0.3, 1.85, 0.6)]
	for pos: Vector3 in spots:
		var f := Shapes.ball(tree, 0.13, pos, Color("ffe135"))
		f.scale = Vector3(1, 1.25, 1)
		fruit.append(f)
	var bugs: Array[Node3D] = []
	for k in 7:
		var b := Node3D.new()
		tree.add_child(b)
		Shapes.ball(b, 0.09, Vector3.ZERO, Color("8a2be2"))
		Shapes.ball(b, 0.06, Vector3(0, 0.02, 0.09), Color("2b1035"))
		bugs.append(b)
	var spr := Node3D.new()
	root.add_child(spr)
	Shapes.tube(spr, 0.05, 0.05, 0.5, Vector3(0.85, 0.3, 0.85), Color("6f7d8c"))
	_drops(spr, Vector3(0.85, 0.55, 0.85), true)
	_sprinklers.append(spr)
	var status := Shapes.label(root, "", Vector3(0, 2.75, 0), 44)
	_plots.append({"soil": soil, "sale": sale, "tree": tree, "fruit": fruit, "bugs": bugs, "status": status})


func _drops(parent: Node3D, pos: Vector3, always: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var m := SphereMesh.new()
	m.radius = 0.03
	m.height = 0.06
	m.radial_segments = 6
	m.rings = 3
	p.mesh = m
	p.material_override = Shapes.mat(Color("8fd3ff"))
	p.amount = 24
	p.lifetime = 0.7
	p.direction = Vector3(-0.7, 1, -0.7) if always else Vector3(0, 0, -1)
	p.spread = 25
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
	Shapes.box(s, Vector3(3.2, 0.1, 0.9), Vector3(0, 0.9, 0), Scenery.WOOD)
	Shapes.box(s, Vector3(3.1, 0.8, 0.06), Vector3(0, 0.45, 0.4), Color("ffd23f"))
	for x in [-1.5, 1.5]:
		Shapes.box(s, Vector3(0.1, 2.5, 0.1), Vector3(x, 1.25, 0.35), Color.WHITE)
	for i in 8:
		var strip := Shapes.box(s, Vector3(0.42, 0.06, 1.3), Vector3(-1.47 + i * 0.42, 2.5, 0.35), Color("ffd23f") if i % 2 else Color.WHITE)
		strip.rotation.x = 0.18
	var l := Shapes.label(s, "LIMONADA", Vector3(0, 0.5, 0.45), 90, Color("3b2f2a"), false)
	l.outline_size = 0
	# Portátil
	var lap := Node3D.new()
	lap.position = LAPTOP - Sim.STAND
	lap.rotation.y = PI
	s.add_child(lap)
	Shapes.box(lap, Vector3(0.5, 0.03, 0.34), Vector3(0, 0.02, 0), Color("3a3f4d"))
	var lid := Shapes.box(lap, Vector3(0.5, 0.34, 0.03), Vector3(0, 0.2, -0.18), Color("3a3f4d"))
	lid.rotation.x = -0.2
	var scr := Shapes.box(lap, Vector3(0.44, 0.28, 0.01), Vector3(0, 0.2, -0.16), Color("9be8ff"), true)
	scr.rotation.x = -0.2
	for i in 12:
		var g := Node3D.new()
		g.position = Vector3(0.1 + (i % 6) * 0.22, 0.95, -0.15 + (i / 6) * 0.25)
		s.add_child(g)
		Shapes.tube(g, 0.055, 0.07, 0.18, Vector3(0, 0.09, 0), Color("ffe96b"))
		Shapes.tube(g, 0.012, 0.012, 0.16, Vector3(0.02, 0.22, 0), Color("e8504a"))
		_glasses.append(g)
	Shapes.wall(self, Vector3(3.3, 2, 0.9), Sim.STAND + Vector3(0, 1, 0))
	for i in 2:
		var board := Node3D.new()
		board.position = Vector3(-1.6 if i == 0 else 6.6, 0, 8.0)
		add_child(board)
		Shapes.box(board, Vector3(0.1, 1.9, 0.1), Vector3(0, 0.95, -0.06), Scenery.WOOD)
		Shapes.box(board, Vector3(1.7, 0.9, 0.08), Vector3(0, 1.7, 0), Color("ffd23f"))
		var t := Shapes.label(board, "¡LIMONADA\nFRESCA!", Vector3(0, 1.7, 0.05), 56, Color("3b2f2a"), false)
		t.outline_size = 0
		_signs.append(board)


func _make_press() -> void:
	var t := Node3D.new()
	t.position = PRESS
	add_child(t)
	Shapes.box(t, Vector3(1.6, 0.1, 0.9), Vector3(0, 0.85, 0), Scenery.WOOD)
	for x in [-0.7, 0.7]:
		for z in [-0.35, 0.35]:
			Shapes.box(t, Vector3(0.09, 0.8, 0.09), Vector3(x, 0.4, z), Color("8a5a30"))
	_hand_press = Node3D.new()
	_hand_press.position = Vector3(0, 0.9, 0)
	t.add_child(_hand_press)
	Shapes.tube(_hand_press, 0.24, 0.2, 0.08, Vector3(0, 0.04, 0), Color("9fd8c8"))
	Shapes.tube(_hand_press, 0.11, 0.02, 0.17, Vector3(0, 0.15, 0), Color("c5efe4"))
	_juicer = Node3D.new()
	_juicer.position = Vector3(0, 0.9, 0)
	t.add_child(_juicer)
	Shapes.box(_juicer, Vector3(0.5, 0.6, 0.45), Vector3(0, 0.3, 0), Color("e8504a"))
	Shapes.tube(_juicer, 0.14, 0.26, 0.3, Vector3(0, 0.75, 0), Color(0.8, 0.95, 1.0, 0.5))
	Shapes.ball(_juicer, 0.12, Vector3(0, 0.75, 0), Color("ffe135"))
	Shapes.tube(_juicer, 0.03, 0.03, 0.15, Vector3(0, 0.3, 0.28), Color("d0d5da"))
	for i in 4:
		Shapes.ball(t, 0.1, Vector3(-0.6 + (i % 2) * 0.2, 0.98, -0.15 + (i / 2) * 0.22), Color("ffe135"))
	Shapes.wall(self, Vector3(1.6, 2, 0.9), PRESS + Vector3(0, 1, 0))


func _make_hatch() -> void:
	var h := Node3D.new()
	h.position = HATCH
	add_child(h)
	Shapes.box(h, Vector3(2.0, 0.14, 2.0), Vector3(0, 0.03, 0), Color("6d6a75"))
	Shapes.box(h, Vector3(1.6, 0.02, 1.6), Vector3(0, 0.105, 0), Color("5a1f96"), true)
	_lid = Node3D.new()
	_lid.position = Vector3(0, 0.13, -0.8)
	h.add_child(_lid)
	for i in 4:
		Shapes.box(_lid, Vector3(0.39, 0.07, 1.6), Vector3(-0.6 + i * 0.4, 0.03, 0.8), Color("6b4326") if i % 2 else Color("7a4e2d"))
	for z in [0.3, 1.3]:
		Shapes.box(_lid, Vector3(1.62, 0.04, 0.14), Vector3(0, 0.08, z), Color("4a4a52"))
	Shapes.box(_lid, Vector3(0.22, 0.12, 0.26), Vector3(0, 0.13, 1.45), Color("d9a520"))
	_glow = OmniLight3D.new()
	_glow.light_color = Color("b56bff")
	_glow.omni_range = 6
	_glow.position = Vector3(0, 0.8, 0)
	h.add_child(_glow)


# ------------------------------------------------------------ Cada fotograma ---

func update(dt: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	for i in _plots.size():
		_draw_plot(i, now)
	for i in _glasses.size():
		_glasses[i].visible = i < sim.glasses
	for i in _signs.size():
		_signs[i].visible = i < sim.up.sign
	_hand_press.visible = sim.up.juicer == 0
	_juicer.visible = sim.up.juicer > 0
	_juicer.rotation.z = sin(now * 40) * 0.02 if sim.juicer_running() else 0.0
	if sim.up.fence > 0 and _fence == null:
		_fence = Scenery.fence(self)
	_lid.rotation.x = lerp_angle(_lid.rotation.x, -1.9 if sim.hatch_open else 0.0, minf(1.0, dt * 2))
	_glow.light_energy = (0.9 if sim.hatch_open else 0.2) * (1.0 + 0.3 * sin(now * 2))
	_draw_people(dt, now)


func _draw_plot(i: int, now: float) -> void:
	var p := sim.plots[i]
	var v := _plots[i]
	v.sale.visible = not p.owned
	var dry := Color("a88762")
	v.soil.material_override = Shapes.mat(Color("8fae62") if not p.owned else dry if p.water <= 0.0 else Color("8a6440") if p.water < 0.35 else Color("5c3d28"))
	v.tree.visible = p.planted
	_sprinklers[i].visible = p.planted and sim.up.sprinkler > 0
	v.tree.scale = Vector3.ONE * lerpf(0.25, 1.0, p.growth)
	v.tree.rotation.z = sin(now * 1.3 + i) * 0.02
	for k in v.fruit.size():
		v.fruit[k].visible = k < p.ripe
	for k in v.bugs.size():
		var b: Node3D = v.bugs[k]
		b.visible = p.bugs > 0.0 and k < 2 + p.bugs * 5
		if b.visible:
			var a: float = now * (0.7 + k * 0.13) + k * 1.9
			b.position = Vector3(cos(a) * 0.85, 1.5 + sin(a * 1.7 + k) * 0.55, sin(a) * 0.85)
			b.rotation.y = -a
	var text := ""
	var color := Color.WHITE
	if p.planted:
		if p.bugs > 0.0:
			text = "¡BICHOS!"
			color = Color("e79bff")
		elif p.water <= 0.0:
			text = "SECO"
			color = Color("8fd3ff")
		elif p.ripe >= Sim.MAX_RIPE:
			text = "¡LLENO!"
			color = Color("ffe135")
	v.status.text = text
	v.status.modulate = color
	v.status.position.y = lerpf(1.0, 2.6, p.growth)


func _draw_people(dt: float, now: float) -> void:
	var seen := {}
	var first := true
	for c in sim.customers:
		seen[c.id] = true
		if not _people.has(c.id):
			var n := Shapes.person(c.look)
			n.position = c.pos
			n.set_meta("say", Shapes.label(n, "", Vector3(0, 2.4, 0), 40))
			add_child(n)
			_people[c.id] = n
		var node: Node3D = _people[c.id]
		var say: Label3D = node.get_meta("say")
		say.modulate = Color.WHITE
		if c.say_t > 0.0:
			say.text = c.say
		elif c.state == "queue":
			# Solo habla el primero de la cola, para que no se pisen los textos.
			say.text = "" if not first else "Una limonada" if c.patience > 0.4 else "¡Date prisa!"
			first = false
			if c.patience <= 0.4:
				say.modulate = Color("ff9d7a")
		else:
			say.text = ""
		_walk(node, c.pos, dt, now, PI if c.state == "queue" else NAN)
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
			_thief = Shapes.person(1, true)
			_thief.position = sim.thief.pos
			Shapes.label(_thief, "¡LADRÓN!", Vector3(0, 2.4, 0), 52, Color("ff6b5e"))
			add_child(_thief)
		_walk(_thief, sim.thief.pos, dt, now, NAN)


func _walk(n: Node3D, to: Vector3, dt: float, now: float, still_angle: float) -> void:
	var step := to - n.position
	var moving := step.length() > 0.3 * dt
	n.position = to
	if moving:
		n.rotation.y = lerp_angle(n.rotation.y, atan2(step.x, step.z), minf(1.0, dt * 10))
	elif not is_nan(still_angle):
		n.rotation.y = lerp_angle(n.rotation.y, still_angle, minf(1.0, dt * 6))
	var swing := sin(now * 9 + n.get_instance_id() % 7) * 0.6 if moving else 0.0
	n.get_node("LegL").rotation.x = swing
	n.get_node("LegR").rotation.x = -swing
