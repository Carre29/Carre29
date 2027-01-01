class_name StoreView
extends Node3D
## La Limonería por fuera y por dentro: tienda, obrador y campo. Solo dibuja lo que dice Store.

const W := 12.0
const SHOP_D := 8.0
const DEEP := 15.0
const HIGH := 3.2
const OFFICE := Vector3(2.45, 0, 8.55)
const TAGS := {"clasica": "Clásica", "menta": "Menta", "rosa": "Rosa", "gas": "Con gas", "granizado": "Granizado", "sorbete": "Sorbete", "tarta": "Tarta"}
const ROOM := Rect2(-5.9, 0.1, 11.8, 14.8)
const SPOTS: Array[Vector3] = [Vector3(-4.6, 0, 1.7), Vector3(4.6, 0, 1.7), Vector3(-4.6, 0, 3.2), Vector3(-4.3, 0, -1.2), Vector3(4.3, 0, -1.2)]

var sim: Sim
var _closed: Node3D
var _open: Node3D
var _name: Label3D
var _board: Label3D
var _slots := {}  # producto: {root, tag, items}
var _machines: Array[Dictionary] = []
var _crates: Array[Node3D] = []
var _trees: Array[Node3D] = []
var _soil: Array[Node3D] = []
var _fruit: MultiMeshInstance3D
var _fruit_base: Array[Transform3D] = []
var _fruit_is := ""
var _pile: Array[Node3D] = []
var _deco: Node3D
var _settled := {}  # caja de la mudanza: lo que aparece al colocarla
var _deco_is := -1
var _people := {}
var _crew := {}
var _lights: Array[OmniLight3D] = []


func _ready() -> void:
	position = Store.AT
	_build_shell()
	_build_shop()
	_build_works()
	_build_field()


func _wall(size: Vector3, at: Vector3, m: Material) -> void:
	Props.box(self, size, at, m)
	Props.wall(self, size + Vector3(0.08, 0, 0.08), at)


func _build_shell() -> void:
	var brick := Props.mat("ladrillo_claro")
	var inside := Props.mat("muro")
	var beam := Props.mat("viga")
	Props.box(self, Vector3(W, 0.03, SHOP_D), Vector3(0, 0, SHOP_D / 2), Props.mat("suelo_casa"))
	Props.box(self, Vector3(W, 0.03, DEEP - SHOP_D), Vector3(0, 0, (DEEP + SHOP_D) / 2), Props.mat("suelo_obrador"))
	Props.box(self, Vector3(W + 0.5, 0.22, DEEP + 0.5), Vector3(0, HIGH + 0.11, DEEP / 2), Props.mat("techo"))
	Props.box(self, Vector3(W + 0.7, 0.55, 0.3), Vector3(0, HIGH + 0.2, -0.15), beam)
	# Fachada: zócalo de ladrillo, dos escaparates y la puerta en medio
	for s in [-1, 1]:
		_wall(Vector3(0.45, HIGH, 0.25), Vector3(5.78 * s, HIGH / 2, 0), brick)
		_wall(Vector3(0.35, HIGH, 0.25), Vector3(1.07 * s, HIGH / 2, 0), brick)
		_wall(Vector3(4.3, 0.75, 0.25), Vector3(3.4 * s, 0.375, 0), brick)
		Props.box(self, Vector3(4.3, 0.55, 0.25), Vector3(3.4 * s, HIGH - 0.275, 0), brick)
		Props.box(self, Vector3(4.4, 0.07, 0.36), Vector3(3.4 * s, 0.78, 0), beam)
		for x in [1.27, 3.4, 5.53]:
			Props.box(self, Vector3(0.08, 1.9, 0.10), Vector3(x * s, 1.7, 0), beam)
		Props.box(self, Vector3(4.3, 0.08, 0.10), Vector3(3.4 * s, 2.62, 0), beam)
		Props.wall(self, Vector3(4.3, 3, 0.2), Vector3(3.4 * s, 1.5, 0))
		# Laterales, ladrillo por fuera y yeso por dentro
		Props.box(self, Vector3(0.12, HIGH, DEEP), Vector3(6.0 * s, HIGH / 2, DEEP / 2), brick)
		Props.box(self, Vector3(0.05, HIGH, DEEP), Vector3(5.92 * s, HIGH / 2, DEEP / 2), inside)
		Props.box(self, Vector3(0.04, 1.0, SHOP_D), Vector3(5.88 * s, 0.5, SHOP_D / 2), Props.mat("zocalo"))
		Props.wall(self, Vector3(0.4, HIGH, DEEP), Vector3(6.05 * s, HIGH / 2, DEEP / 2))
	Props.box(self, Vector3(1.8, 0.75, 0.25), Vector3(0, HIGH - 0.375, 0), brick)
	# Entre tienda y obrador, y la pared del fondo: hueco de paso a la derecha
	for z in [SHOP_D, DEEP]:
		var m := inside if z == SHOP_D else brick
		_wall(Vector3(10.2, HIGH, 0.14), Vector3(-0.9, HIGH / 2, z), m)
		_wall(Vector3(0.4, HIGH, 0.14), Vector3(5.8, HIGH / 2, z), m)
		Props.box(self, Vector3(1.5, HIGH - 2.25, 0.14), Vector3(5.0, (HIGH + 2.25) / 2, z), m)
		for x in [4.24, 5.62]:
			Props.box(self, Vector3(0.09, 2.3, 0.22), Vector3(x, 1.15, z), beam)
		Props.box(self, Vector3(1.47, 0.09, 0.22), Vector3(4.93, 2.29, z), beam)
	for z in [2.7, 5.3]:
		Props.box(self, Vector3(W, 0.2, 0.18), Vector3(0, HIGH - 0.1, z), beam)
	_name = Props.label(self, "", Vector3(0, HIGH + 0.2, -0.32), 100, Color(0.98, 0.90, 0.62), false)
	_name.rotation.y = PI
	_name.shaded = false
	# Mientras está en venta: tablones y cartel
	_closed = Node3D.new()
	add_child(_closed)
	for x in [-3.4, 0.0, 3.4]:
		for i in 5:
			var plank := Props.box(_closed, Vector3(4.2 if x != 0.0 else 1.8, 0.26, 0.05), Vector3(x, 0.55 + i * 0.46, -0.16), Props.mat("T_fence"))
			plank.rotation.z = 0.045 * sin(i * 2.3 + x)
	Props.wall(_closed, Vector3(1.8, 3, 0.3), Vector3(0, 1.5, 0))
	Props.make("props/cartel_venta", _closed, Vector3(-2.6, 0, -1.0), PI)
	for l: Array in [["EN VENTA", 2.24, 62, Color(0.98, 0.93, 0.80)], ["Local con obrador y campo", 1.93, 30, Color(0.15, 0.13, 0.12)], [Sim.euros(Store.COST), 1.60, 64, Color(0.50, 0.08, 0.08)]]:
		var t := Props.label(_closed, l[0], Vector3(-2.6, l[1], -1.12), l[2], l[3], false)
		t.rotation.y = PI


func _glass() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.75, 0.88, 0.90, 0.13)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.05
	m.metallic_specular = 0.8
	return m


func _build_shop() -> void:
	_open = Node3D.new()
	add_child(_open)
	for s in [-1, 1]:
		Props.box(_open, Vector3(4.2, 1.8, 0.02), Vector3(3.4 * s, 1.72, 0), _glass())
	Props.make("props/mostrador", _open, Store.COUNTER, PI)
	Props.wall(_open, Vector3(6.0, 2, 0.7), Store.COUNTER + Vector3(0, 1, 0))
	Props.make("props/caja_reg", _open, Store.REGISTER + Vector3(0, 1.01, 0.05))
	Props.box(_open, Vector3(1.5, 0.012, 0.8), Vector3(0, 0.022, 0.75), Props.color(Color(0.13, 0.11, 0.09), 1.0))
	for k: String in Store.PRODUCTS:
		var root := Props.make("props/nevera_tienda", _open, Store.slot(k), PI)
		var items: Array[Node3D] = []
		for i in 12:
			items.append(Props.make("props/z_" + k, root, Vector3(-0.38 + (i % 4) * 0.25, [0.99, 1.42, 0.56][i / 4], -0.04), i * 1.3, 1.25))
		var tag := Props.label(root, "", Vector3(0, 1.98, 0.295), 30, Color(0.16, 0.13, 0.10), false)
		tag.shaded = false
		var glow := OmniLight3D.new()
		glow.position = Vector3(0, 1.75, 0.35)
		glow.light_color = Color(1.0, 0.92, 0.78)
		glow.light_energy = 0.5
		glow.omni_range = 1.6
		if k in ["menta", "gas", "sorbete"]:
			root.add_child(glow)
		_slots[k] = {"root": root, "tag": tag, "items": items}
	Props.wall(_open, Vector3(9.4, 3, 0.6), Vector3(-0.9, 1.5, 7.6))
	# Pizarra con la carta, colgada sobre las neveras
	Props.box(_open, Vector3(5.4, 0.86, 0.06), Vector3(-0.7, 2.68, 7.25), Props.mat("viga"))
	Props.box(_open, Vector3(5.24, 0.72, 0.02), Vector3(-0.7, 2.68, 7.21), Props.color(Color(0.05, 0.08, 0.07)))
	_board = Props.label(_open, "", Vector3(-0.7, 2.68, 7.19), 30, Color(0.95, 0.92, 0.80), false)
	_board.rotation.y = PI
	_board.shaded = false
	for at: Array in [[Vector3(-2.6, HIGH - 0.05, 3.4), true], [Vector3(2.6, HIGH - 0.05, 3.4), false], [Vector3(0, HIGH - 0.05, 6.4), false], [Vector3(-2.4, HIGH - 0.05, 11.2), true], [Vector3(2.4, HIGH - 0.05, 11.2), false]]:
		Props.make("props/lampara_techo", _open, at[0])
		var o := OmniLight3D.new()
		o.position = at[0] + Vector3(0, -0.72, 0)
		o.light_color = Color(1.0, 0.82, 0.58)
		o.light_energy = 1.25
		o.omni_range = 6.0
		o.shadow_enabled = at[1]
		_open.add_child(o)
		_lights.append(o)


func _build_works() -> void:
	for i in 4:
		var root := Props.make("props/maquina_zumo", _open, Store.machine_at(i), PI)
		var liquid := CylinderMesh.new()
		liquid.top_radius = 0.195
		liquid.bottom_radius = 0.195
		liquid.height = 1.0
		var tank := MeshInstance3D.new()
		tank.mesh = liquid
		root.add_child(tank)
		var tray := Node3D.new()
		root.add_child(tray)
		tray.position = Vector3(0.52, 0.945, 0.10)
		var text := Props.label(root, "", Vector3(0.12, 1.40, 0.109), 17, Color(0.12, 0.12, 0.12), false)
		_machines.append({"root": root, "tank": tank, "tray": tray, "text": text, "is": ""})
	Props.wall(_open, Vector3(9.6, 3, 0.8), Vector3(-1.2, 1.5, 14.35))
	_furnish_works()


# Almacén y rincón de despacho: estanterías llenas, sacos, garrafas, fregadero, tubos de luz...
func _furnish_works() -> void:
	# Tres estanterías de cajas contra la pared izquierda: se llenan con los limones que hay.
	for r in 2:
		var rack := Props.make("props/rack_almacen", _open, Vector3(-5.55, 0, 9.75 + r * 2.0), PI / 2)
		Props.solid(rack, Vector3(1.95, 2.2, 0.55))
		for k in 12:
			var lemon := Props.make("props/caja_limones", rack, Vector3(-0.62 + (k % 3) * 0.62, [0.18, 0.80, 1.42, 2.04][k / 3], 0), 0.04 * sin(k * 2.0 + r), 1.12)
			_crates.append(lemon)
	# Contra la pared de la tienda: género, azúcar y garrafas
	for r in 2:
		var rack := Props.make("props/rack_almacen", _open, Vector3(-3.6 + r * 2.1, 0, 8.42))
		Props.solid(rack, Vector3(1.95, 2.2, 0.55))
		for k in 7:
			Props.make("props/pila_vasos", rack, Vector3(-0.72 + k * 0.24, 1.42, 0.06 * (k % 2)), k * 1.3, 1.35)
		for k in 3:
			Props.make("props/saco_azucar" if r == 0 else "props/garrafa", rack, Vector3(-0.58 + k * 0.58, 0.18, 0), 0.15 * (k - 1), 0.92)
			Props.make("props/garrafa" if r == 0 else "props/caja_envio", rack, Vector3(-0.58 + k * 0.58, 0.80, 0), 0.2 * k, 0.95 if r == 0 else 0.55)
		for k in 4:
			Props.make("props/jarra" if r == 0 else "props/saco", rack, Vector3(-0.66 + k * 0.44, 2.04, 0), k * 0.9, 1.1 if r == 0 else 0.62)
	# Palé con sacos y una carretilla
	Props.solid(Props.make("props/pale", _open, Vector3(-5.2, 0, 13.1), 0.06), Vector3(1.1, 0.9, 0.95))
	for k in 5:
		Props.make("props/saco_azucar", _open, Vector3(-5.5 + (k % 3) * 0.32, 0.15 + (k / 3) * 0.36, 13.1), PI / 2 + 0.1 * k, 0.85)
	Props.solid(Props.make("props/carretilla", _open, Vector3(-3.9, 0, 9.2), 2.5), Vector3(0.5, 1.2, 0.4))
	# Mesa de trabajo en medio
	Props.solid(Props.make("props/mesa_metal", _open, Vector3(-2.3, 0, 10.75)), Vector3(1.9, 0.95, 0.75))
	for k in 2:
		Props.make("props/bandeja", _open, Vector3(-2.85 + k * 0.5, 0.89, 10.75), 0.1 * k)
	Props.make("props/medio_limon", _open, Vector3(-1.75, 0.91, 10.7), 0.4)
	Props.make("props/medio_limon", _open, Vector3(-1.62, 0.91, 10.85), 2.0)
	Props.make("props/cuchillo", _open, Vector3(-1.9, 0.91, 10.9), 1.1)
	Props.solid(Props.make("props/fregadero", _open, Vector3(3.75, 0, 14.5), PI), Vector3(0.8, 1, 0.62))
	Props.make("props/extintor", _open, Vector3(5.72, 0.75, 9.6), -PI / 2)
	Props.make("props/tablon", _open, Vector3(5.86, 1.6, 11.4), -PI / 2)
	for p: Array in [[Vector3(5.86, 1.65, 13.0), -PI / 2, "LÁVATE\nLAS MANOS", Color("1d5f5a")], [Vector3(-1.2, 2.66, 14.90), PI, "OBRADOR", Color("8c3b2e")], [Vector3(-5.86, 2.72, 10.7), PI / 2, "LIMONES", Color("b98a14")]]:
		Scenery._poster(_open, p[0], p[1], p[2], p[3], Color("f4ead0"), 40)
	# Tubos de luz, conducto de ventilación y tuberías hasta las máquinas
	for x in [-3.6, 0.0]:
		for z in [10.2, 12.6]:
			Props.make("props/tubo_luz", _open, Vector3(x, HIGH - 0.30, z))
	var steel := Props.color(Color(0.50, 0.51, 0.52), 0.35)
	Props.box(_open, Vector3(10.6, 0.34, 0.42), Vector3(-0.4, HIGH - 0.2, 13.75), steel)
	for k in 4:
		Props.box(_open, Vector3(0.30, 0.10, 0.30), Vector3(-4.7 + k * 2.35, HIGH - 0.42, 13.75), Props.color(Color(0.16, 0.16, 0.17)))
		Props.box(_open, Vector3(0.05, 1.5, 0.05), Vector3(-5.18 + k * 2.35, 2.45, 14.72), steel)
	# Despacho: aquí acaban las cajas de la mudanza
	Props.solid(Props.make("props/mesa_metal", _open, OFFICE, 0.0), Vector3(1.9, 0.95, 0.75))
	Props.make("props/m_silla", _open, OFFICE + Vector3(0.1, 0, 0.85), PI)
	_settled = {
		"mv_portatil": [Props.make("props/portatil", _open, OFFICE + Vector3(0.1, 0.89, 0.02), 0.0, 1.15)],
		"mv_vasos": [Props.make("props/jarra", _open, OFFICE + Vector3(-0.65, 0.89, 0.0), 0.6), Props.make("props/pila_vasos", _open, OFFICE + Vector3(-0.42, 0.89, 0.12), 0.0, 1.3)],
		"mv_cocina": [Props.make("props/exprimidor", _open, OFFICE + Vector3(0.72, 0.89, -0.05), 0.0), Props.make("props/cuchillo", _open, OFFICE + Vector3(0.50, 0.90, 0.2), 0.7)],
		"mv_abuelo": [Props.make("props/cuadro1", _open, Vector3(OFFICE.x - 0.45, 1.75, 8.10), 0.0, 1.1), Props.make("props/cuadro2", _open, Vector3(OFFICE.x + 0.45, 1.70, 8.10), 0.0, 1.0)],
	}


func _build_field() -> void:
	var fence := Props.mat("T_fence")
	for i in 9:
		Props.make("props/valla", self, Vector3(-8.8 + i * 2.2, 0, 28.6), PI, 1.1)
	for s in [-1, 1]:
		for i in 6:
			Props.make("props/valla", self, Vector3(9.8 * s, 0, 16.4 + i * 2.2), PI / 2 * s, 1.1)
		Props.wall(self, Vector3(0.4, 4, 14.0), Vector3(9.8 * s, 2, 21.8))
		Props.wall(self, Vector3(4.0, 4, 0.4), Vector3(8.0 * s, 2, 14.9))
	Props.wall(self, Vector3(20, 4, 0.4), Vector3(0, 2, 28.6))
	for r in 3:
		_soil.append(Props.box(self, Vector3(17.6, 0.06, 1.25), Vector3(0, 0.02, 19.2 + r * 3.3), Props.mat("T_soil")))
	for i in Store.ROW * 3:
		_trees.append(Props.solid(Props.make("props/limonero", self, Store.tree_at(i), i * 2.1, 0.98), Vector3(0.45, 2, 0.45)))
	# Todos los limones del campo se dibujan de una vez.
	var lemon := Props.make("props/limon")
	var part: MeshInstance3D = lemon.find_children("*", "MeshInstance3D", true, false)[0]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = part.mesh
	mm.instance_count = Store.ROW * 3 * Store.RIPE * 2
	_fruit = MultiMeshInstance3D.new()
	_fruit.multimesh = mm
	_fruit.material_override = Props.mat("T_lemon")
	add_child(_fruit)
	lemon.free()
	for i in Store.ROW * 3:
		for k in Store.RIPE * 2:
			var at: Vector3 = Garden.FRUIT_AT[(k / 2) % Garden.FRUIT_AT.size()]
			if k / 2 >= Garden.FRUIT_AT.size():
				at = Vector3(-at.z, at.y + 0.12, at.x)
			if k % 2:
				at = Vector3(-at.x, at.y + 0.05, -at.z)
			_fruit_base.append(Transform3D(Basis(Vector3.UP, k * 1.7).scaled(Vector3.ONE * 1.25), Store.tree_at(i) + at))
	Props.make("props/caja", self, Store.CRATE, 0.1, 1.5)
	for i in 10:
		_pile.append(Props.make("props/limon", self, Store.CRATE + Vector3(-0.22 + (i % 4) * 0.14, 0.30 + (i / 8) * 0.07, -0.12 + (i / 4 % 2) * 0.2), i * 1.3, 1.3))
	Props.wall(self, Vector3(0.9, 1, 0.7), Store.CRATE + Vector3(0, 0.5, 0))


# ------------------------------------------------------------------- Cada fotograma ---

func update(dt: float) -> void:
	var s := sim.shop
	_closed.visible = not s.owned
	_closed.process_mode = Node.PROCESS_MODE_DISABLED if s.owned else Node.PROCESS_MODE_INHERIT
	_open.visible = s.owned
	_name.text = "LA LIMONERÍA" if s.owned else ""
	var near: bool = get_viewport().get_camera_3d() != null and get_viewport().get_camera_3d().global_position.distance_to(global_position + Vector3(0, 0, 10)) < 60.0
	_draw_trees(s)
	if not s.owned or not near:
		_drop(_people, {})
		_drop(_crew, {})
		return
	for l in _lights:
		l.light_energy = 1.0 + (0.8 if sim.hour() > 18.0 else 0.0)
	var menu := []
	for k: String in Store.PRODUCTS:
		var v: Dictionary = _slots[k]
		var has: bool = s.known.has(k)
		var n := s.have(k, sim)
		v.tag.text = "%s: %d" % [TAGS[k], n] if has else "Sin receta"
		for i in v.items.size():
			v.items[i].visible = has and i < ceili(12.0 * n / s.display())
		if has:
			menu.append("%s  %s" % [Store.PRODUCTS[k].name, Sim.euros(s.price[k])])
	var lines := PackedStringArray()
	for i in range(0, menu.size(), 2):
		lines.append("      ".join(menu.slice(i, i + 2)))
	_board.text = "\n".join(lines)
	_board.font_size = 44 if menu.size() < 5 else 37
	for i in 4:
		_draw_machine(i, s)
	for i in _crates.size():
		_crates[i].visible = i < ceili(float(_crates.size()) * s.lemons / s.storage())
	for k: String in _settled:
		for n: Node3D in _settled[k]:
			n.visible = s.placed.has(k)
	if _deco_is != s.up.deco:
		_build_deco(s.up.deco)
	_draw_people(dt, s)
	_draw_crew(dt, s)


func _draw_machine(i: int, s: Store) -> void:
	var v := _machines[i]
	v.root.visible = i < s.machine_count()
	if not v.root.visible:
		return
	var m: Dictionary = s.machines[i]
	var on: bool = m.t > 0.0 and m.tray < Store.TRAY
	v.root.position = Store.machine_at(i) + (Vector3(sin(Time.get_ticks_msec() * 0.06 + i), 0, 0) * 0.003 if on else Vector3.ZERO)
	v.tank.visible = m.product != ""
	if m.product != "":
		var full: float = 0.15 + 0.40 * (1.0 - m.t / Store.PRODUCTS[m.product].time)
		v.tank.scale.y = full
		v.tank.position = Vector3(-0.48, 0.96 + full / 2, -0.12)
		v.tank.material_override = Props.color(Store.PRODUCTS[m.product].color, 0.25)
	v.text.text = "Sin receta" if m.product == "" else TAGS[m.product]
	var now := "%s %d" % [m.was, m.tray]
	if v["is"] != now:
		v["is"] = now
		for c in v.tray.get_children():
			c.queue_free()
		if m.was != "":
			for k: int in m.tray:
				Props.make("props/z_" + m.was, v.tray, Vector3(-0.165 + (k % 4) * 0.11, 0.0, -0.12 + (k / 4) * 0.12), k * 1.1)


func _draw_trees(s: Store) -> void:
	var now := str(s.tree_count(), s.trees.map(func(t: Dictionary) -> int: return t.ripe))
	if now == _fruit_is:
		return
	_fruit_is = now
	for i in _trees.size():
		Props.toggle(_trees[i], i < s.tree_count())
		for k in Store.RIPE * 2:
			var on: bool = i < s.tree_count() and k / 2 < s.trees[i].ripe
			_fruit.multimesh.set_instance_transform(i * Store.RIPE * 2 + k, _fruit_base[i * Store.RIPE * 2 + k] if on else Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
	for r in 3:
		_soil[r].visible = r * Store.ROW < s.tree_count()


func _build_deco(n: int) -> void:
	_deco_is = n
	if _deco:
		_deco.free()
	_deco = Node3D.new()
	_open.add_child(_deco)
	var solid := func(at: Vector3, r: float) -> void: Props.wall(_deco, Vector3(r, 1.4, r), at + Vector3(0, 0.7, 0))
	if n >= 1:
		for i in 2:
			Props.make("props/mesa_tienda", _deco, SPOTS[i], PI / 2)
			solid.call(SPOTS[i], 0.75)
		for x in [-5.4, 5.4]:
			Props.solid(Props.make("props/m_planta", _deco, Vector3(x, 0, 0.7), x), Vector3(0.45, 1, 0.45))
	if n >= 2:
		for i in range(2, 5):
			Props.make("props/mesa_tienda", _deco, SPOTS[i], 0.4 * i)
			solid.call(SPOTS[i], 0.75)
		for x in [-4.3, 4.3]:
			Props.solid(Props.make("props/sombrilla", _deco, Vector3(x, 0, -1.2)), Vector3(0.3, 2, 0.3))
		Props.make("props/m_cuadro", _deco, Vector3(5.86, 1.75, 3.4), -PI / 2)
	if n >= 3:
		Props.make("props/m_neon", _deco, Vector3(-5.84, 1.95, 2.5), PI / 2, 1.5)
		var o := OmniLight3D.new()
		o.position = Vector3(-5.3, 1.9, 2.5)
		o.light_color = Color(1.0, 0.75, 0.2)
		o.light_energy = 1.4
		o.omni_range = 3.5
		_deco.add_child(o)
		for i in 16:
			var b := Props.box(_deco, Vector3(0.07, 0.10, 0.07), Vector3(-5.6 + i * 0.747, HIGH - 0.28 - 0.10 * sin(PI * fmod(i * 0.25, 1.0)), -0.32), Props.color(Color(1.0, 0.85, 0.5)))
			var glow := StandardMaterial3D.new()
			glow.albedo_color = Color.from_hsv(i * 0.13, 0.35, 1.0)
			glow.emission_enabled = true
			glow.emission = glow.albedo_color
			b.material_override = glow


func _draw_people(dt: float, s: Store) -> void:
	var seen := {}
	var first := true
	for c in s.clients:
		seen[c.id] = true
		if not _people.has(c.id):
			var n := Person.create(Person.of(c.look))
			n.position = c.pos - global_position
			add_child(n)
			_people[c.id] = {"who": n, "cup": false}
		var who: Person = _people[c.id].who
		who.say.modulate = Color.WHITE
		who.say.text = c.say if c.say_t > 0.0 else ""
		who.gesture = "take" if c.state == "take" else ""
		if c.state == "queue":
			if first and c.say_t <= 0.0:
				who.say.text = "Quiero %s" % Store.PRODUCTS[c.want].short if c.patience > 0.4 else "¿Me atiendes? Quiero %s" % Store.PRODUCTS[c.want].short
				who.say.modulate = Color(1.0, 0.85, 0.3) if c.vip else Color.WHITE if c.patience > 0.4 else Color(1.0, 0.6, 0.45)
			first = false
		if c.cup and not _people[c.id].cup:
			_people[c.id].cup = true
			who.hold_cup()
		who.set_mood(c.mood)
		var at: Vector3 = c.pos - global_position
		if c.fx != "" and c.state == "leave":
			Effects.show(who, {"plant": c.fx, "t": 0.0, "on": c.fx_t, "pos": at}, dt, NAN)
			continue
		who.move(at, dt, 0.0 if c.state in ["queue", "take"] else NAN)
	_drop(_people, seen)


func _draw_crew(dt: float, s: Store) -> void:
	var seen := {}
	if not sim.is_night():
		for i: int in s.staff.clerk:
			var busy: bool = s.clerk.k != ""
			_worker("clerk%d" % i, ["lucia", "mei"][i], Store.AT + Store.CLERK + Vector3(-0.5 + i * 1.3, 0, 0), dt, PI, "serve" if busy and i == 0 else "", seen, "")
	for i: int in s.staff.maker:
		_worker("maker%d" % i, ["jordi", "ana"][i], s.makers[i].pos, dt, 0.0, "", seen, s.makers[i].k if s.makers[i].n > 0 else "")
	if not sim.is_night():
		for i: int in s.staff.farmer:
			_worker("farmer%d" % i, ["paco", "kenji", "marta"][i], s.farmers[i].pos, dt, 0.0, "pick" if s.farmers[i].state == "pick" else "", seen, "")
	_drop(_crew, seen)


func _worker(key: String, look: String, pos: Vector3, dt: float, face: float, gesture: String, seen: Dictionary, carry: String) -> void:
	seen[key] = true
	if not _crew.has(key):
		var n := Person.create(look)
		n.position = pos - global_position
		add_child(n)
		var tray := Node3D.new()
		n.add_child(tray)
		tray.position = Vector3(0, 1.02, 0.36)
		_crew[key] = {"who": n, "tray": tray, "carry": ""}
	var v: Dictionary = _crew[key]
	if v.carry != carry:
		v.carry = carry
		for c in v.tray.get_children():
			c.queue_free()
		if carry != "":
			Props.make("props/bandeja", v.tray)
			for k in 8:
				Props.make("props/z_" + carry, v.tray, Vector3(-0.165 + (k % 4) * 0.11, 0.02, -0.06 + (k / 4) * 0.12))
	v.who.gesture = gesture
	v.who.move(pos - global_position, dt, face)


func _drop(list: Dictionary, seen: Dictionary) -> void:
	for k: Variant in list.keys():
		if not seen.has(k):
			list[k].who.queue_free()
			list.erase(k)
