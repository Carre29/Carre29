class_name Garden
extends Node3D
## Dibuja el estado de Sim: huerto, puesto, reparto, clientes, ladrón. No cambia nada.

const LAPTOP := Sim.STAND + Vector3(-0.95, 0.76, -0.05)
const PRESS := Sim.STAND + Vector3(0.95, 0.76, -0.05)
const SHED := Vector3(8.0, 0, -1.4)
const HATCH := SHED + Vector3(-0.35, 0, -1.15)
const SHED_DOOR := SHED + Vector3(-1.8, 0, 0.75)
# Dos estanterías para cajas de limones: pared del fondo y pared derecha.
const STORE_RACKS: Array[Vector3] = [SHED + Vector3(1.48, 0, 1.0), SHED + Vector3(0.35, 0, 1.88)]
const STORE_AT := SHED + Vector3(1.1, 1.0, 1.5)
const RIVAL := Vector3(-3.0, 0, 19.3)  # puesto de los Agrios, enfrente
const JAR := Vector3(0.45, 0, 7.35)  # mesita de la limonada especial
const PORCH := Vector3(3.6, 0.16, -4.75)
const FRUIT_AT: Array[Vector3] = [Vector3(0.12, 1.08, 0.64), Vector3(-0.52, 1.30, 0.42), Vector3(0.62, 1.34, 0.26), Vector3(0.24, 1.60, 0.52), Vector3(-0.64, 1.02, 0.10)]

var sim: Sim
var talking := false  # papá en la puerta
var press_step := 0  # 0 nada, 1 limones cortados, 2 y 3 bajando la palanca
var _plots: Array[Dictionary] = []
var _people := {}
var _boxes := {}
var _buyers := {}
var _staff := {}
var _keepers: Array[Person] = []
var _thief: Person
var _cop: Person
var _dad: Person
var _fence: Node3D
var _cameras: Node3D
var _alarm: Node3D
var _truck: Node3D
var _business: Node3D
var _glasses: Array[Node3D] = []
var _crate: Array[Node3D] = []
var _shelf := {}
var _boards: Array[Node3D] = []
var _awning: Node3D
var _bulbs: Node3D
var _hand_press: Node3D
var _lever: Node3D
var _halves: Node3D
var _juicer: Node3D
var _price: Label3D
var _door: Node3D
var _door_wall: StaticBody3D
var _hatch_root: Node3D
var _lid: Node3D
var _rug: Node3D
var _hint: OmniLight3D
var _store: Array[Node3D] = []
var _herbs: Array = []
var _rain: CPUParticles3D
var _soil := {}
var _moved := -1
var _jar_table: Node3D
var _jar: Node3D
var _table: Node3D
var _chest: Node3D
var _spare: Node3D  # cajón de los jardineros cuando ya no hay mesa
var _jar_icon: Sprite3D
var _outside := {}
var _style: Node3D
var _pool: Node3D
var _pool_lid: Node3D
var _duck: Node3D
var _party_lights: Array[OmniLight3D] = []
var _guests := {}
var _rival: Node3D
var _agrios := {}  # stand y attack: {node, level, icon}
var _runner: Person
var _style_now := ""
var _tapes: Array[Node3D] = []
var _mail: Sprite3D


func _ready() -> void:
	Scenery.build(self)
	for i in Sim.PLOTS.size():
		_make_plot(i)
	_make_stand()
	_make_shelf()
	_make_chest()
	_make_shed()
	_make_rain()
	_make_jar()
	_spare = Props.make("props/caja", self, Sim.CRATE, 0.12, 1.15)
	for i in 6:
		Props.make("props/limon", _spare, Vector3(-0.14 + (i % 3) * 0.13, 0.08, -0.06 + (i / 3) * 0.13), i * 1.0)
	_make_pool()
	_mail = icon(self, MAILBOX + Vector3(0, 1.75, 0), 0.40)
	for at in TAPES:
		_tapes.append(make_tape(self, at))
	for i in 3:
		var bed := Node3D.new()
		bed.position = Sim.HERBS[i]
		add_child(bed)
		Props.solid(bed, Vector3(0.95, 0.5, 0.7))
		_herbs.append([bed, Props.make("props/mata_" + ["menta", "fresa", "frambuesa"][i], bed), icon(bed, Vector3(0, 1.15, 0), 0.34)])
	_truck = Props.make("props/camion", self, Vector3(0, -0.12, 12.2), -PI / 2)
	_truck.hide()
	for k: String in Sim.SHOPS:
		var p := Person.create("jordi" if k == "jardin" else "marta")
		add_child(p)
		p.position = Sim.shop_point(k, Vector3(0, 0, -1.75))
		_keepers.append(p)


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


## Icono flotante: se entiende en cualquier idioma.
static func icon(parent: Node3D, pos: Vector3, size := 0.42) -> Sprite3D:
	var s := Sprite3D.new()
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.pixel_size = size / 192.0
	s.position = pos
	s.shaded = false
	parent.add_child(s)
	return s


static func show_icon(s: Sprite3D, n: String, now: float) -> void:
	s.visible = n != ""
	if n != "":
		s.texture = load("res://assets/ui/i_%s.png" % n)
		s.offset.y = 10.0 * sin(now * 3.0)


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
	Props.solid(tree, Vector3(0.45, 2, 0.45))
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
		"bugs": bugs, "spr": spr, "status": icon(root, Vector3(0, 2.2, 0))})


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
	p.initial_velocity_min = 2.0 if always else 1.2
	p.initial_velocity_max = 3.2 if always else 2.0
	p.position = pos
	p.emitting = always
	parent.add_child(p)
	return p


func _make_stand() -> void:
	var s := Node3D.new()
	s.position = Sim.STAND
	add_child(s)
	_table = s
	Props.make("props/mesa", s)
	Props.make("props/silla", s, Vector3(-1.05, 0, -0.95), 0.35)
	Props.solid(s, Vector3(2.65, 2, 0.8))
	# Todo esto aparece al empezar el negocio.
	_business = Node3D.new()
	s.add_child(_business)
	Props.make("props/portatil", _business, LAPTOP - Sim.STAND, PI, 1.15)
	_hand_press = Props.make("props/exprimidor", _business, PRESS - Sim.STAND, PI)
	_lever = Props.make("props/exprimidor_palanca", _hand_press, Vector3(0, 0.42, -0.09))
	_halves = Node3D.new()
	_business.add_child(_halves)
	for x in [-0.1, 0.04]:
		Props.make("props/medio_limon", _halves, PRESS - Sim.STAND + Vector3(-0.3 + x, 0.045, -0.12), x * 9.0)
	_juicer = Props.make("props/exprimidora", _business, PRESS - Sim.STAND, PI)
	Props.make("props/jarra", _business, Vector3(0.45, 0.763, 0.08), 0.6)
	for i in 12:
		_glasses.append(Props.make("props/vaso", _business, Vector3(-0.42 + (i % 6) * 0.13, 0.763, 0.22 - (i / 6) * 0.13), i * 1.7))
	var crate := Props.make("props/caja", _business, Sim.CRATE - Sim.STAND, 0.12, 1.15)
	for i in 36:
		var l := Props.make("props/limon", crate, Vector3(-0.165 + (i % 4) * 0.11, 0.065 + (i / 12) * 0.075, -0.10 + (i / 4 % 3) * 0.10), 0.0, 0.95)
		l.rotation = Vector3(1.45, 1.57 + sin(i * 1.9) * 0.4, 0.2)
		_crate.append(l)
	var board := Props.box(_business, Vector3(1.9, 0.42, 0.025), Vector3(0, 0.47, 0.39), Props.mat("T_fence"))
	Props.label(board, "LIMONADA", Vector3(-0.27, 0.0, 0.016), 62, Color(0.55, 0.36, 0.03), false)
	_price = Props.label(board, "", Vector3(0.64, 0.0, 0.016), 42, Color(0.2, 0.2, 0.2), false)
	for i in 2:
		var b := Props.make("props/pizarra", _business, Vector3(-2.2 if i == 0 else 7.6, 0, 1.0), 0.3 if i == 0 else -0.3)
		var t := Props.label(b, "LIMONADA\nFRESCA\n\nhecha aquí", Vector3(0, 0.55, 0.205), 34, Color(0.95, 0.93, 0.85), false)
		t.rotation.x = deg_to_rad(-14)
		_boards.append(b)
	_awning = Props.make("props/toldo", _business)
	_bulbs = Node3D.new()
	_business.add_child(_bulbs)
	for i in 15:
		var x := -1.4 + i * 0.2
		var m := StandardMaterial3D.new()
		m.albedo_color = [Color(1.0, 0.75, 0.25), Color(1.0, 0.35, 0.25), Color(0.35, 0.85, 0.45)][i % 3]
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = 2.2
		var b := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.035
		sp.height = 0.08
		b.mesh = sp
		b.material_override = m
		b.position = Vector3(x, 1.96 - 0.10 * absf(sin(i * PI / 5.0)), 0.70)
		_bulbs.add_child(b)
	var glow := OmniLight3D.new()
	glow.position = Vector3(0, 1.8, 0.8)
	glow.light_color = Color(1.0, 0.75, 0.4)
	glow.light_energy = 0.7
	glow.omni_range = 3.5
	_bulbs.add_child(glow)


# Baúl del huerto: herramientas, limoneros por plantar e insecticida.
func _make_chest() -> void:
	_chest = Props.make("props/baul", self, Sim.CHEST, -PI / 2)
	Props.solid(_chest, Vector3(1.25, 0.7, 0.65))
	_shelf.spray = []
	_shelf.sapling = []
	for i in 3:
		_shelf.sapling.append(Props.make("props/plantel", _chest, Vector3(-0.38 + i * 0.38, 0, 0.62), i * 2.0, 0.8))
	for i in 3:
		_shelf.spray.append(Props.make("props/insecticida", _chest, Vector3(-0.40 + i * 0.22, 0.58, 0.0), 0.3 * i, 1.1))
	_shelf.can = Props.make("props/regadera", _chest, Vector3(0.95, 0, 0.1), -0.6, 1.0)


# El limonero cae hacia un lado, queda la leña un rato y luego desaparece.
func fell(i: int) -> void:
	var at := Sim.PLOTS[i]
	var tree := Props.make("props/limonero", self, at + Vector3(0, 0.05, 0), i * 2.1)
	var t := tree.create_tween()
	t.tween_property(tree, "rotation:z", 1.45, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_interval(0.5)
	t.tween_property(tree, "scale", Vector3.ONE * 0.02, 0.35)
	t.tween_callback(tree.queue_free)
	for k: Array in [["tocon", Vector3.ZERO], ["lena", Vector3(-0.75, 0, 0.3)]]:
		var n := Props.make("props/" + k[0], self, at + k[1], i * 1.3)
		var w := n.create_tween()
		w.tween_interval(14.0)
		w.tween_property(n, "scale", Vector3.ONE * 0.02, 0.5)
		w.tween_callback(n.queue_free)
	var dust := drops(self, at + Vector3(-1.0, 0.3, 0), false, Color(0.30, 0.50, 0.18, 0.9))
	dust.one_shot = true
	dust.amount = 70
	dust.direction = Vector3.UP
	dust.spread = 70
	dust.emitting = true
	get_tree().create_timer(3.0).timeout.connect(dust.queue_free)


# Estantería con lo que queda: se ve de un vistazo.
func _make_shelf() -> void:
	var s := Props.make("props/estante", self, Sim.SHELF, -PI / 2)
	Props.solid(s, Vector3(1.7, 2, 0.6))
	_shelf = {"cups": [], "root": s}
	for i in 14:
		_shelf.cups.append(Props.make("props/pila_vasos", s, Vector3(-0.62 + (i % 7) * 0.205, 0.70 if i < 7 else 1.22, 0.08 - (i / 7) * 0.18), i * 1.1, 1.35))


# El trastero del abuelo: almacén de limones. La trampilla está dentro, bajo la alfombra.
func _make_shed() -> void:
	Props.make("props/trastero", self, SHED)
	for w: Array in [[Vector3(3.6, 3, 0.2), Vector3(0, 1.5, -2.2)], [Vector3(3.6, 3, 0.2), Vector3(0, 1.5, 2.2)], [Vector3(0.2, 3, 4.4), Vector3(1.8, 1.5, 0)],
			[Vector3(0.2, 3, 2.4), Vector3(-1.8, 1.5, -1.0)], [Vector3(0.2, 3, 0.9), Vector3(-1.8, 1.5, 1.75)], [Vector3(0.5, 3, 1.65), Vector3(1.5, 1.5, 1.0)], [Vector3(1.65, 3, 0.5), Vector3(0.35, 1.5, 1.9)]]:
		Props.wall(self, w[0], SHED + w[1])
	for k in 2:
		var turn := -PI / 2 if k == 0 else PI
		var rack := Props.make("props/estante", self, STORE_RACKS[k], turn, 0.98)
		for i in 6:
			_store.append(Props.make("props/caja_limones", rack, Vector3(-0.38 + (i % 2) * 0.76, 0.18 + (i / 2) * 0.52, 0.0), 0.0, 1.02))
	_rug = Node3D.new()
	_rug.position = HATCH
	add_child(_rug)
	Props.box(_rug, Vector3(2.0, 0.03, 2.0), Vector3(0, 0.02, 0), Props.mat("carpet"))
	for s in [-1, 1]:
		Props.box(_rug, Vector3(2.0, 0.034, 0.16), Vector3(0, 0.02, 0.82 * s), Props.color(Color(0.85, 0.72, 0.45)))
	# Un resplandor morado se cuela por debajo de la puerta... y de la alfombra.
	_hint = OmniLight3D.new()
	_hint.light_color = Color(0.65, 0.3, 1.0)
	_hint.omni_range = 2.4
	_hint.position = SHED_DOOR + Vector3(-0.25, 0.12, 0)
	add_child(_hint)
	_door = Node3D.new()
	_door.position = SHED_DOOR + Vector3(0, 0, 0.54)
	add_child(_door)
	Props.make("props/trastero_puerta", _door)
	_door_wall = StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.2, 3, 1.1)
	cs.shape = bs
	_door_wall.add_child(cs)
	_door_wall.position = SHED_DOOR + Vector3(0, 1.5, 0)
	add_child(_door_wall)
	_hatch_root = Props.make("props/trampilla_marco", self, HATCH, 0.0, 0.92)
	_lid = Node3D.new()
	_lid.position = Vector3(0, 0.10, -0.79)
	_hatch_root.add_child(_lid)
	Props.make("props/trampilla_tapa", _lid)
	Props.make("props/bidon", self, SHED + Vector3(1.4, 0, -1.8), 0.4, 0.8)
	_make_stairs()
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.8, 0.55)
	lamp.light_energy = 0.8
	lamp.omni_range = 3.6
	lamp.position = SHED + Vector3(0, 2.0, 0.3)
	add_child(lamp)


# Mesita con la jarra especial: el icono dice de qué es.
## La jarra especial está junto a donde vendes.
static func jar_at(s: Sim) -> Vector3:
	return Store.AT + Store.JAR if s.shop.owned else JAR


func _make_jar() -> void:
	_jar_table = Node3D.new()
	_jar_table.position = JAR
	add_child(_jar_table)
	Props.make("props/mesita_especial", _jar_table)
	_jar = Props.make("props/jarra_especial", _jar_table, Vector3(0, 0.89, 0), 0.5)
	_jar_icon = icon(_jar_table, Vector3(0, 1.40, 0), 0.30)


# Lo que se compra para el jardín: [modelo, sitio, giro, tamaño, hueco].
const MAILBOX := Vector3(9.4, 0, 7.05)
const POOL := Rect2(-4.0, -22.8, 8.0, 4.6)  # en metros, x y z
const POOL_DEEP := -1.25
const WATER := -0.13
const BAR := Vector3(7.0, 0, -17.4)
const FLOWERS := Vector3(7.2, 0, -20.6)
const GRILL := Vector3(6.9, 0, -23.6)
const MUSIC := Vector3(-7.0, 0, -18.0)
const STYLE_AT := Vector3(-1.35, 0, 7.85)
# Las cuatro cintas de arriba; la quinta está en el sótano.
const TAPES: Array[Vector3] = [Vector3(-3.35, 0.02, 7.55), SHED + Vector3(1.4, 0.72, -1.8), Vector3(30.7, 0.02, 0.12), Vector3(16.42, 0.02, 19.3)]
const YARD := {
	"gnome": ["gnomo", Vector3(5.3, 0, 1.6), 0.3, 1.0, Vector3.ZERO],
	"bbq": ["barbacoa", GRILL, -PI / 2, 1.0, Vector3(0.9, 1.2, 0.9)],
	"car": ["coche2", Vector3(-15.0, -0.12, 11.9), PI / 2, 1.0, Vector3(4.4, 2.0, 1.9)],
}


## Cinta de casete con un destello, para que se vea al pasar cerca.
static func make_tape(parent: Node3D, at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = at
	parent.add_child(n)
	Props.make("props/cinta", n, Vector3.ZERO, at.x * 2.0, 1.7)
	var l := OmniLight3D.new()
	l.light_color = Color(0.45, 0.85, 1.0)
	l.light_energy = 0.9
	l.omni_range = 0.9
	l.position.y = 0.25
	n.add_child(l)
	return n


## Altura del suelo: baja en rampa al entrar en la piscina.
static func floor_at(p: Vector3) -> float:
	if not POOL.has_point(Vector2(p.x, p.z)):
		return 0.0
	var edge := minf(minf(p.x - POOL.position.x, POOL.end.x - p.x), minf(p.z - POOL.position.y, POOL.end.y - p.z))
	return POOL_DEEP * smoothstep(0.0, 0.75, edge)


# Hasta que se compra, el hueco está tapado con césped.
func _make_pool() -> void:
	var mid := Vector3(POOL.get_center().x, 0, POOL.get_center().y)
	_pool_lid = Props.box(self, Vector3(POOL.size.x, 0.2, POOL.size.y), mid + Vector3(0, -0.1, 0), Props.mat("grass"))
	_pool = Node3D.new()
	_pool.position = mid
	add_child(_pool)
	var tile := Props.color(Color(0.36, 0.72, 0.82), 0.3)
	var stone := Props.mat("T_concrete")
	var w := POOL.size.x
	var d := POOL.size.y
	Props.box(_pool, Vector3(w, 0.1, d), Vector3(0, POOL_DEEP - 0.05, 0), tile)
	for i in 9:
		Props.box(_pool, Vector3(0.03, 0.004, d), Vector3(-4.0 + i * 1.0, POOL_DEEP + 0.004, 0), Props.color(Color(0.25, 0.58, 0.72)))
	for s in [-1, 1]:
		Props.box(_pool, Vector3(w, 1.3, 0.1), Vector3(0, -0.65, s * (d / 2 - 0.03)), tile)
		Props.box(_pool, Vector3(0.1, 1.3, d), Vector3(s * (w / 2 - 0.03), -0.65, 0), tile)
		Props.box(_pool, Vector3(w, 0.10, 0.02), Vector3(0, -0.10, s * (d / 2 - 0.085)), Props.color(Color(0.10, 0.30, 0.55)))
		# Bordillo y solárium
		Props.box(_pool, Vector3(w + 0.7, 0.07, 0.35), Vector3(0, 0.02, s * (d / 2 + 0.175)), Props.color(Color(0.93, 0.91, 0.86)))
		Props.box(_pool, Vector3(0.35, 0.07, d), Vector3(s * (w / 2 + 0.175), 0.02, 0), Props.color(Color(0.93, 0.91, 0.86)))
		Props.box(_pool, Vector3(w + 2.9, 0.04, 1.1), Vector3(0, 0.0, s * (d / 2 + 0.9)), stone)
		Props.box(_pool, Vector3(1.1, 0.04, d + 0.7), Vector3(s * (w / 2 + 0.9), 0.0, 0), stone)
	var water := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = POOL.size
	water.mesh = plane
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/water.gdshader")
	water.material_override = m
	water.position.y = WATER
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pool.add_child(water)
	# Escalerilla, pato y tumbonas
	for s in [-1, 1]:
		for y: Array in [[Vector3(0.04, 1.5, 0.04), Vector3(3.93, -0.35, 0.24 * s)], [Vector3(0.45, 0.04, 0.04), Vector3(4.13, 0.40, 0.24 * s)], [Vector3(0.04, 0.42, 0.04), Vector3(4.34, 0.2, 0.24 * s)]]:
			Props.box(_pool, y[0], y[1], Props.color(Color(0.85, 0.87, 0.9), 0.2))
	_duck = Props.make("props/pato", _pool, Vector3(-2.4, WATER + 0.05, 1.1))
	for i in 3:
		Props.solid(Props.make("props/tumbona", _pool, Vector3(-2.6 + i * 2.6, 0.02, -4.35), PI), Vector3(0.7, 0.8, 1.9))
	Props.solid(Props.make("props/sombrilla", _pool, Vector3(-1.3, 0, -4.7)), Vector3(0.3, 2, 0.3))
	Props.solid(Props.make("props/sombrilla", _pool, Vector3(1.3, 0, -4.7)), Vector3(0.3, 2, 0.3))
	Props.solid(Props.make("props/barra", self, BAR, -PI / 2), Vector3(2.5, 2, 1.0)).add_to_group("fiesta")
	Props.solid(Props.make("props/mesa_flores", self, FLOWERS, -PI / 2), Vector3(1.3, 1.2, 0.65)).add_to_group("fiesta")
	Props.solid(Props.make("props/e_retro", self, MUSIC, PI / 2), Vector3(0.85, 1.5, 0.6)).add_to_group("fiesta")
	# Bombillas de lado a lado
	for row in 2:
		for i in 15:
			var k := i / 14.0
			var bulb := Props.color([Color(1.0, 0.80, 0.35), Color(1.0, 0.45, 0.55), Color(0.45, 0.85, 1.0)][i % 3], 0.32)
			bulb.emission_enabled = true
			bulb.emission = bulb.albedo_color
			bulb.emission_energy_multiplier = 1.8
			Props.box(_pool, Vector3(0.09, 0.12, 0.09), Vector3(lerpf(-5.8, 5.8, k), 2.9 - 1.6 * k * (1.0 - k), -3.2 + row * 6.4), bulb)
		for s in [-1, 1]:
			Props.box(_pool, Vector3(0.09, 3.0, 0.09), Vector3(5.8 * s, 1.5, -3.2 + row * 6.4), Props.mat("T_dark"))
			Props.wall(_pool, Vector3(0.25, 3.0, 0.25), Vector3(5.8 * s, 1.5, -3.2 + row * 6.4))
	for x in [-3.0, 3.0]:
		var o := OmniLight3D.new()
		o.position = Vector3(x, 2.3, 0)
		o.light_color = Color(1.0, 0.82, 0.58)
		o.omni_range = 7.5
		_pool.add_child(o)
		_party_lights.append(o)


# Invitados: bailan, piden con un icono y, si les das una flor, se les nota.
# Los Agrios: su puesto enfrente de tu casa y, si atacan, uno de ellos con su nevera.
func _draw_rival(dt: float, now: float) -> void:
	var r := sim.rival
	var here: bool = r.on and r.truce == 0
	if here and _rival == null:
		_rival = Node3D.new()
		_rival.position = RIVAL
		add_child(_rival)
		Props.make("props/puesto_agrio", _rival, Vector3.ZERO, PI)
		var sign := Props.label(_rival, "LOS AGRIOS", Vector3(0, 0.60, -0.425), 60, Color(0.93, 0.80, 0.35), false)
		sign.rotation.y = PI
		sign.pixel_size = 0.0036
		Props.wall(_rival, Vector3(2.2, 2, 0.9), Vector3(0, 1, 0))
	if _rival:
		_rival.visible = here
		_rival.process_mode = Node.PROCESS_MODE_INHERIT if here else Node.PROCESS_MODE_DISABLED
	var spots := {}
	if here and not sim.is_night():
		spots.stand = [RIVAL + Vector3(0, 0, 0.75), PI]
	if not r.attack.is_empty():
		spots.attack = [Cellar.PLACES[r.attack.place].pos, Cellar.PLACES[r.attack.place].face]
	for k: String in ["stand", "attack"]:
		var who: Dictionary = _agrios.get(k, {})
		if not who.is_empty() and (not spots.has(k) or who.level != r.level):
			who.node.queue_free()
			_agrios.erase(k)
			who = {}
		if not spots.has(k):
			continue
		if who.is_empty():
			var p := Person.create(r.boss().look)
			p.position = spots[k][0]
			add_child(p)
			p.dress(r.boss().wear)
			who = {"node": p, "level": r.level}
			_agrios[k] = who
			if k == "attack":
				Props.make("props/nevera_agria", p, Vector3(0.75, 0, 0.1))
				who.icon = icon(p, Vector3(0, 2.5, 0), 0.5)
				who.icon.texture = load("res://assets/ui/i_aviso.png")
		var n: Person = who.node
		n.say.position.y = 2.95 if k == "stand" else n.say.position.y
		var turn := int(now / 6.0) % 4
		n.gesture = "talk" if turn == 0 else ""
		n.say.text = (r.boss().say if k == "stand" else "¡Limonada de verdad, a mitad de precio!") if turn == 0 else ""
		n.move(spots[k][0], dt, spots[k][1])


func _draw_party(dt: float, now: float) -> void:
	var on: bool = sim.home.has("pool")
	Props.toggle(_pool, on)
	_pool_lid.visible = not on
	for n: Node3D in get_tree().get_nodes_in_group("fiesta"):
		Props.toggle(n, on)
	if not on:
		return
	_duck.position = Vector3(-2.4 + 0.5 * sin(now * 0.31), WATER + 0.05 + 0.025 * sin(now * 1.7), 1.1 + 0.3 * sin(now * 0.23))
	_duck.rotation = Vector3(0.05 * sin(now * 1.3), now * 0.12, 0.05 * cos(now * 1.1))
	var dark := clampf((sim.hour() - 17.0) / 3.0, 0.0, 1.0)
	for i in _party_lights.size():
		var o := _party_lights[i]
		o.light_energy = 1.6 * dark
		o.light_color = Color.from_hsv(fmod(now * 0.12 + i * 0.5, 1.0), 0.55, 1.0) if sim.party and sim.party.loud else Color(1.0, 0.82, 0.58)
	var seen := {}
	if sim.party:
		for g in sim.party.guests:
			seen[g.id] = true
			if not _guests.has(g.id):
				var n := Person.create(Person.of(g.look))
				n.position = g.pos
				add_child(n)
				_guests[g.id] = {"who": n, "icon": icon(n, Vector3(0, 2.45, 0), 0.46)}
			var who: Person = _guests[g.id].who
			var at: Vector3 = g.pos + Vector3(0, floor_at(g.pos), 0)
			who.say.text = g.say if g.say_t > 0.0 else ""
			who.lift = 0.0
			who.calm = 1.0
			var sign: Sprite3D = _guests[g.id].icon
			sign.visible = g.want != ""
			if g.want != "":
				sign.texture = load("res://assets/ui/%s.png" % {"limonada": "w_limonada", "hamburguesa": "w_hamburguesa", "flor": "w_flor", "musica": "w_musica"}[g.want])
				sign.modulate = Color.WHITE if g.t > 9.0 or fmod(now * 3.0, 1.0) < 0.6 else Color(1.0, 0.5, 0.4)
				sign.offset.y = 8.0 * sin(now * 3.0 + g.id)
			var face := atan2(POOL.get_center().x - g.pos.x, POOL.get_center().y - g.pos.z)
			who.set_mood(g.mood)
			if g.fx != "":
				Effects.show(who, {"plant": g.fx, "t": 1.0, "on": g.fx_t, "pos": at}, dt, face)
				continue
			who.gesture = "" if not g.path.is_empty() else "happy" if sim.party.loud and int(now * 0.7 + g.id * 1.7) % 3 > 0 else ""
			who.move(at, dt, face)
	for id: int in _guests.keys():
		if not seen.has(id):
			_guests[id].who.queue_free()
			_guests.erase(id)


func _draw_home() -> void:
	if _style_now != sim.style:
		_style_now = sim.style
		if _style:
			_style.queue_free()
			_style = null
		if sim.style != "":
			_style = Props.make("props/e_" + sim.style, self, STYLE_AT)
			Props.solid(_style, Vector3(0.7, 1.2, 0.6))
	for i in _tapes.size():
		_tapes[i].visible = sim.hatch_open and not sim.cellar.tapes.has(i)
	if _moved != int(sim.flat):
		_moved = int(sim.flat)
		for g: String in ["mudado", "sin_mudar"]:
			for n: Node3D in get_tree().get_nodes_in_group(g):
				n.visible = (g == "mudado") == sim.flat
	_jar_table.visible = sim.cellar.delivered >= Sim.SPECIAL_AFTER
	_jar_table.position = jar_at(sim)
	if _style:
		_style.position = Store.AT + Vector3(-5.1, 0, -0.9) if sim.shop.owned else STYLE_AT
		_style.rotation.y = PI if sim.shop.owned else 0.0
	_jar.visible = sim.special.left > 0 and sim.special.on
	_jar_icon.visible = _jar.visible
	if _jar.visible:
		_jar_icon.texture = load("res://assets/ui/p_%s.png" % sim.special.plant)
	for k: String in YARD:
		if sim.home.has(k) and not _outside.has(k):
			var d: Array = YARD[k]
			_outside[k] = Props.make("props/" + d[0], self, d[1], d[2], d[3])
			if d[4] != Vector3.ZERO:
				Props.wall(self, d[4], d[1] + Vector3(0, d[4].y / 2, 0))


func _make_rain() -> void:
	_rain = drops(self, Vector3(0, 9, 3), false, Color(0.80, 0.88, 1.0, 0.55))
	(_rain.mesh as SphereMesh).height = 0.55
	(_rain.mesh as SphereMesh).radius = 0.007
	_rain.amount = 1400
	_rain.lifetime = 1.0
	_rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_rain.emission_box_extents = Vector3(16, 0.5, 12)
	_rain.direction = Vector3(0.05, -1, 0)
	_rain.spread = 2
	_rain.initial_velocity_min = 7.0
	_rain.initial_velocity_max = 9.0
	_rain.scale_amount_min = 1.5
	_rain.scale_amount_max = 2.2


# Escalera de verdad que baja a oscuras. Entras por -X, así que baja hacia +X.
func _make_stairs() -> void:
	var well := Node3D.new()
	well.position = HATCH
	add_child(well)
	var brick := Props.color(Color(0.20, 0.13, 0.11))
	for s in [-1, 1]:
		Props.box(well, Vector3(1.7, 3.0, 0.12), Vector3(0, -1.505, 0.765 * s), brick)
		Props.box(well, Vector3(0.12, 3.0, 1.7), Vector3(0.765 * s, -1.505, 0), brick)
	Props.box(well, Vector3(1.7, 0.1, 1.7), Vector3(0, -2.95, 0), Props.color(Color(0.03, 0.025, 0.025)))
	for i in 8:
		# Cada peldaño, más oscuro que el anterior.
		var k := 1.0 - i / 8.0
		Props.box(well, Vector3(0.30, 0.09, 1.42), Vector3(-0.62 + i * 0.175, -0.28 - i * 0.30, 0), Props.color(Color(0.34, 0.24, 0.17) * (0.10 + 0.90 * k * k)))


# ------------------------------------------------------------ Cada fotograma ---

func update(dt: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	Scenery.set_hour(get_tree(), sim.hour(), clampf((sim.day_t - Sim.DAY_TIME) / 14.0, 0.0, 1.0))
	# Con la tienda comprada, aquí no queda nada del negocio: solo lo que no hayas cortado.
	var here := not sim.shop.owned
	_business.visible = sim.started
	Props.toggle(_table, here)
	Props.toggle(_shelf.root, here)
	Props.toggle(_chest, sim.started and (here or sim.orchard() > 0))
	_spare.visible = not here and sim.orchard() > 0
	for i in _plots.size():
		_draw_plot(i, now)
	# El vaso sigue en la mesa hasta que el cliente lo coge.
	var held := sim.customers.filter(func(c: Dictionary) -> bool: return c.state == "take" and not c.cup).size()
	for i in _glasses.size():
		_glasses[i].visible = i < sim.glasses + held
	for i in _crate.size():
		_crate[i].visible = i < sim.lemons
	for i in _boards.size():
		_boards[i].visible = sim.up.sign > 0
	_awning.visible = sim.up.sign > 1
	_bulbs.visible = sim.up.sign > 2
	_price.text = Sim.euros(sim.price)
	_hand_press.visible = sim.up.juicer == 0
	_halves.visible = press_step > 0 and sim.up.juicer == 0
	_lever.rotation.x = lerpf(_lever.rotation.x, 0.75 if press_step >= 2 else 0.0, minf(1.0, dt * 14))
	_juicer.visible = sim.up.juicer > 0
	_juicer.rotation.z = sin(now * 50) * 0.008 if sim.juicer_running() else 0.0
	_draw_home()
	_draw_party(dt, now)
	_draw_rival(dt, now)
	show_icon(_mail, "carta" if sim.jobs.any(func(j: Dictionary) -> bool: return not j.accepted) else "", now)
	_draw_shelf()
	_draw_security(now)
	_draw_delivery(dt)
	_door.rotation.y = lerp_angle(_door.rotation.y, 2.7 if sim.shed_open else 0.0, minf(1.0, dt * 4))
	_door_wall.process_mode = Node.PROCESS_MODE_DISABLED if sim.shed_open else Node.PROCESS_MODE_INHERIT
	(_door_wall.get_child(0) as CollisionShape3D).disabled = sim.shed_open
	_hatch_root.visible = sim.rug_moved
	_rug.position = _rug.position.lerp(HATCH + (Vector3(0.0, 0, 1.75) if sim.rug_moved else Vector3.ZERO), minf(1.0, dt * 5))
	_rug.scale = _rug.scale.lerp(Vector3(1, 1, 0.35) if sim.rug_moved else Vector3.ONE, minf(1.0, dt * 5))
	_hint.light_energy = 0.0 if sim.hatch_open or not sim.started else maxf(0.0, sin(now * 1.1) + 0.35 * sin(now * 7.0)) * 1.4
	if sim.shed_open:
		_hint.position = HATCH + Vector3(0, 0.15, 0)
	for i in _store.size():
		_store[i].visible = i < sim.store
	for i in _herbs.size():
		var h: Array = _herbs[i]
		Props.toggle(h[0], i < sim.up.flavor and here)
		if h[0].visible:
			var g: float = sim.herbs[i].growth
			h[1].scale = Vector3(1.0, lerpf(0.45, 1.0, g), 1.0)
			show_icon(h[2], "listo" if g >= 1.0 else "", now + i)
	_rain.emitting = not sim.happening.is_empty() and sim.happening.kind == "lluvia"
	_lid.rotation.x = lerp_angle(_lid.rotation.x, -1.9 if sim.hatch_open else 0.0, minf(1.0, dt * 2))
	_draw_people(dt)
	_draw_staff(dt)
	_draw_secret(dt)
	for i in _keepers.size():
		_keepers[i].move(_keepers[i].position, dt, Sim.SHOPS.values()[i].turn)


func _draw_shelf() -> void:
	var need := {"cups": ceili(sim.cups / 10.0), "spray": ceili(sim.spray / 5.0), "sapling": sim.saplings}
	for k: String in need:
		for i in _shelf[k].size():
			_shelf[k][i].visible = i < need[k]
	_shelf.can.visible = sim.up.can > 0


func _draw_security(now: float) -> void:
	if sim.up.fence > 0 and _fence == null:
		_fence = Scenery.fence(self)
	if sim.up.fence > 1 and _cameras == null:
		_cameras = Node3D.new()
		add_child(_cameras)
		for at: Array in [[Vector3(-5.6, 2.75, -5.45), 0.4], [Vector3(6.1, 2.2, 0.95), -0.9]]:
			Props.make("props/camara", _cameras, at[0], at[1], 1.4)
	if sim.up.fence > 2 and _alarm == null:
		_alarm = Props.make("props/alarma", self, Vector3(1.75, 2.3, -5.4), 0.0, 1.5)
	if _cameras:
		for c: Node3D in _cameras.get_children():
			c.rotation.y += sin(now * 0.6) * 0.002


func _draw_delivery(dt: float) -> void:
	_truck.visible = not sim.truck.is_empty()
	if _truck.visible:
		_truck.position.x = sim.truck.x if absf(_truck.position.x - sim.truck.x) > 4.0 else lerpf(_truck.position.x, sim.truck.x, 1.0 - exp(-14.0 * dt))
	var seen := {}
	for b: Dictionary in sim.boxes:
		seen[b.id] = true
		if not _boxes.has(b.id):
			var n := Props.make("props/caja_limones" if b.items.has(Sim.LEMON_BOX) else "props/caja_envio", self, b.pos, b.id * 0.7)
			n.scale = Vector3.ONE * 0.2
			n.create_tween().tween_property(n, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_boxes[b.id] = n
	for id: int in _boxes.keys():
		if not seen.has(id):
			_boxes[id].queue_free()
			_boxes.erase(id)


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
	Props.toggle(v.tree, p.planted and p.growth >= 0.35)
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
	var what := ""
	if p.planted:
		what = "bicho" if p.bugs > 0.0 else "agua" if p.water <= 0.0 else "limon" if p.ripe >= Sim.MAX_RIPE else ""
	show_icon(v.status, what, now + i)
	v.status.position.y = lerpf(0.9, 2.2, p.growth)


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
			var n := Person.create(Person.of(c.look))
			n.position = c.pos
			add_child(n)
			_people[c.id] = n
		var who: Person = _people[c.id]
		who.say.modulate = Color.WHITE
		who.say.text = ""
		who.gesture = ""
		if c.say_t > 0.0:
			who.say.text = c.say
		elif c.state == "queue":
			# Solo habla el primero de la cola, para que no se pisen los textos.
			if first:
				who.say.text = ("¡Qué sed! Pago %s" % Sim.euros(c.price) if c.vip else "Una limonada, por favor") if c.patience > 0.4 else "¿Me atiendes ya?"
				if c.vip:
					who.say.modulate = Color(1.0, 0.85, 0.3)
			first = false
		if c.state == "queue" and c.patience <= 0.4:
			who.say.modulate = Color(1.0, 0.6, 0.45)
			c.mood = "angry"
		if c.state == "react":
			who.gesture = c.mood
		elif c.state in ["take", "down"]:
			who.gesture = "take" if c.state == "take" else "fall"
		if c.cup:
			who.hold_cup()
		who.set_mood(c.mood)
		who.lift = _flight(c)
		var fx: String = c.get("fx", "")
		if fx != "" and c.state in ["react", "leave"]:
			# Ha tomado la especial: se le nota toda la calle abajo.
			Effects.show(who, {"plant": fx, "t": 1.0 if c.state == "react" else 0.0, "on": c.get("fx_t", 0.0), "pos": c.pos}, dt, PI if c.state == "react" else NAN)
			continue
		who.move(c.pos, dt, PI if c.state in ["queue", "react", "take"] else NAN)
	_drop_missing(_people, seen)
	if sim.thief.is_empty():
		if _thief:
			_thief.queue_free()
			_thief = null
	else:
		var t := sim.thief
		if not _thief:
			_thief = Person.create(Person.of(t.look))
			_thief.position = t.pos
			add_child(_thief)
		_thief.gesture = {"steal": "pick", "down": "fall"}.get(t.state, "")
		_thief.lift = _flight(t)
		_thief.set_mood("angry" if t.state in ["down", "flee"] else "")
		_thief.move(t.pos, dt, PI if t.state == "steal" else NAN, "run" if t.state == "flee" else "walk")


# Con el bate de goma salen por los aires y luego caen.
static func _flight(who: Dictionary) -> float:
	return 2.6 * sin(PI * clampf((2.3 - who.t) / 1.3, 0.0, 1.0)) if who.state == "down" and who.get("fly", false) else 0.0


func _drop_missing(list: Dictionary, seen: Dictionary) -> void:
	for id: Variant in list.keys():
		if not seen.has(id):
			list[id].queue_free()
			list.erase(id)


func _draw_staff(dt: float) -> void:
	var seen := {}
	var crew := []
	for i: int in sim.staff.picker:
		crew.append(["picker%d" % i, sim.pickers[i], ["luis", "omar", "paco", "kenji"][i]])
	if sim.staff.seller:
		crew.append(["seller", sim.seller, "lucia"])
	for c: Array in crew:
		if sim.is_night():
			break
		seen[c[0]] = true
		var w: Dictionary = c[1]
		if not _staff.has(c[0]):
			var n := Person.create(c[2])
			n.position = w.pos
			add_child(n)
			_staff[c[0]] = n
		var who: Person = _staff[c[0]]
		who.say.text = CellarView._level_text(sim.levels["seller" if c[0] == "seller" else "picker"])
		who.gesture = "pick" if w.state == "pick" or (w.state == "herb" and w.path.is_empty()) else "serve" if w.state == "serve" else ""
		who.move(w.pos, dt, PI if w.state == "pick" else 0.0)
	_drop_missing(_staff, seen)
	if talking and _dad == null:
		_dad = Person.create("padre")
		_dad.position = PORCH
		add_child(_dad)
	elif not talking and _dad:
		_dad.queue_free()
		_dad = null
	if _dad:
		_dad.gesture = "talk"
		_dad.move(PORCH, dt, 0.0)


# Compradores de los pedidos aceptados y policía de paso.
func _draw_secret(dt: float) -> void:
	var seen := {}
	for o in sim.cellar.orders:
		if o.accepted:
			seen[o.id] = true
			var who := _buyer(o)
			who.say.text = ("%s\n" % Cellar.who_name(o.who) if o.get("who", "") != "" else "") + "%d × %s" % [o.qty, Cellar.PLANTS[o.plant].name]
			who.move(o.pos, dt, _faces(o.place))
	for l in sim.cellar.leaving:
		seen[l.id] = true
		var who := _buyer(l)
		who.say.text = ""
		who.gesture = ""
		if not l.happy:
			who.set_mood("angry")
			who.move(l.pos, dt, _faces(l.place))
		elif l.t > Cellar.SHOW_TIME:
			who.gesture = "take"
			if l.t < Cellar.SHOW_TIME + Cellar.TAKE_TIME * 0.5:
				who.hold_cup("b_" + l.plant)
			who.move(l.pos, dt, _faces(l.place))
		else:
			Effects.show(who, l, dt, _faces(l.place))
	_drop_missing(_buyers, seen)
	# El repartidor aparece junto al comprador cuando le toca.
	var with_ := sim.cellar._order(sim.cellar.runner.id)
	var near: bool = not with_.is_empty() and with_.pos == Cellar.PLACES[with_.place].pos
	if near and _runner == null:
		_runner = Person.create("luis")
		_runner.position = with_.pos + Vector3(1.6, 0, 0.4)
		add_child(_runner)
	elif not near and _runner:
		_runner.queue_free()
		_runner = null
	if _runner:
		_runner.say.text = "Tu repartidor"
		_runner.gesture = "serve" if sim.cellar.runner.t < 1.5 else ""
		_runner.move(with_.pos + Vector3(0.95, 0, 0.1), dt, -PI / 2)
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


static func _faces(place: int) -> float:
	return Cellar.PLACES[place].face


func _buyer(o: Dictionary) -> Person:
	if not _buyers.has(o.id):
		var story: String = o.get("who", "")
		var n := Person.create(Cellar.STORY[story].look if Cellar.STORY.has(story) else "paco" if story == "mayorista" else "raro1" if o.look % 2 else "raro2")
		n.position = o.pos
		# Se ve a través de las paredes para saber adónde ir.
		n.say.no_depth_test = true
		n.say.fixed_size = true
		n.say.pixel_size = 0.0011
		n.say.outline_modulate = Color(0.30, 0.10, 0.45)
		n.say.outline_size = 14
		add_child(n)
		_buyers[o.id] = n
	return _buyers[o.id]
