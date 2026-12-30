class_name CellarView
extends Node3D
## Dibuja el sótano. Está lejos del jardín, en su propio rincón del mundo.

const AT := Vector3(-300, 0, 0)
const POTS: Array[Vector3] = [Vector3(-1.9, 0, -2.3), Vector3(-0.6, 0, -2.3), Vector3(-3.2, 0, -2.3), Vector3(0.7, 0, -2.3),
	Vector3(-1.9, 0, -0.3), Vector3(-0.6, 0, -0.3), Vector3(-3.2, 0, -0.3), Vector3(0.7, 0, -0.3)]
const PACK := Vector3(-1.7, 0, 2.95)
const CROSS := Vector3(0.8, 0, 2.95)
const DESK := Vector3(3.95, 0, -0.6)
# Dos estanterías en la pared izquierda: bolsas listas y hojas.
const BAG_RACK := Vector3(-4.22, 0, 0.35)
const LEAF_RACK := Vector3(-4.22, 0, 2.15)
const LADDER := Vector3(3.9, 0, -2.75)
const ENTRY := Vector3(3.2, 0.02, -1.9)

var cellar: Cellar
var packing := ""  # planta que se está embolsando
var _pots: Array[Dictionary] = []
var _racks := {"bags": {}, "leaves": {}}
var _empty: Array[Node3D] = []
var _loose := {}


func _ready() -> void:
	position = AT
	_room()
	for i in POTS.size():
		_make_pot(i)


func _room() -> void:
	var brick := Props.mat("cellarwall")
	Props.box(self, Vector3(9.4, 0.2, 7.4), Vector3(0, -0.1, 0), Props.mat("cellarfloor"))
	Props.box(self, Vector3(9.4, 0.2, 7.4), Vector3(0, 2.8, 0), Props.mat("T_dark"))
	for z in [-3.6, 3.6]:
		Props.box(self, Vector3(9.4, 2.9, 0.2), Vector3(0, 1.4, z), brick)
		Props.wall(self, Vector3(9.4, 3, 0.4), Vector3(0, 1.5, z))
	for x in [-4.6, 4.6]:
		Props.box(self, Vector3(0.2, 2.9, 7.4), Vector3(x, 1.4, 0), brick)
		Props.wall(self, Vector3(0.4, 3, 7.4), Vector3(x, 1.5, 0))
	Props.wall(self, Vector3(12, 1, 10), Vector3(0, -0.5, 0))
	for x in [-3.0, 0.0, 3.0]:
		Props.box(self, Vector3(0.16, 0.2, 7.2), Vector3(x, 2.62, 0), Props.mat("T_dark"))
	for solid: Array in [["mesa_bolsas", PACK, PI, Vector3(1.75, 2, 0.8)], ["mesa_cruces", CROSS, PI, Vector3(1.75, 2, 0.8)], ["mesa_ordenador", DESK, -PI / 2, Vector3(0.8, 2, 1.4)],
			["estante", BAG_RACK, PI / 2, Vector3(0.6, 2, 1.7)], ["estante", LEAF_RACK, PI / 2, Vector3(0.6, 2, 1.7)], ["bidon", Vector3(4.0, 0, 2.9), 0.0, Vector3(0.6, 2, 0.6)], ["bidon", Vector3(3.3, 0, 3.05), 1.0, Vector3(0.6, 2, 0.6)]]:
		Props.make("props/" + solid[0], self, solid[1], solid[2])
		Props.wall(self, solid[3], solid[1] + Vector3(0, 1, 0))
	Props.make("props/escalera", self, LADDER + Vector3(0, 0, -0.55)).rotation.x = -0.12
	Props.make("props/caja", self, Vector3(2.35, 0, 3.05), 0.4)
	_make_racks()
	Props.make("props/silla", self, Vector3(3.1, 0, -0.55), PI / 2 + 0.3)
	Props.make("props/cuadro2", self, Vector3(-0.4, 1.8, 3.46), PI)
	for at: Array in [[Vector3(-0.4, 2.62, 1.9), 2.6, 7.5], [Vector3(3.3, 2.62, -0.8), 1.15, 6.0]]:
		Props.make("props/lampara_techo", self, at[0])
		var o := OmniLight3D.new()
		o.position = at[0] + Vector3(0, -0.72, 0)
		o.light_color = Color(1.0, 0.82, 0.58)
		o.light_energy = at[1]
		o.omni_range = at[2]
		o.shadow_enabled = at[1] > 2.0
		add_child(o)


static func environment() -> Environment:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.01, 0.01, 0.015)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.50, 0.46, 0.60)
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_white = 6.0
	e.ssao_enabled = true
	e.ssao_radius = 0.7
	e.glow_enabled = true
	e.glow_intensity = 0.55
	e.glow_bloom = 0.04
	e.glow_hdr_threshold = 0.9
	return e


## Hueco de cada planta en su estantería (cinco por balda).
static func slot(rack: Vector3, plant: String) -> Vector3:
	var i := Cellar.PLANTS.keys().find(plant)
	return rack + Vector3(0.02, 1.22 if i < 5 else 0.70, 0.62 - (i % 5) * 0.31)


func _make_racks() -> void:
	for k: String in Cellar.PLANTS:
		for part: Array in [["bags", BAG_RACK, "b_"], ["leaves", LEAF_RACK, "h_"]]:
			var at := slot(part[1], k)
			var list: Array[Node3D] = []
			for n in 6:
				var off := Vector3(0.10 - (n / 2) * 0.10, 0, 0.062 * (1 if n % 2 else -1)) if part[0] == "bags" else Vector3(0.05 - (n % 2) * 0.10, (n / 2) * 0.05, 0.03 * (n % 3 - 1))
				list.append(Props.make("props/" + part[2] + k, self, at + off, PI / 2 + n * (0.1 if part[0] == "bags" else 2.0), 1.05 if part[0] == "bags" else 1.15))
			var tag := Sprite3D.new()
			tag.texture = load("res://assets/ui/p_%s.png" % k)
			tag.pixel_size = 0.13 / 192.0
			tag.position = at + Vector3(0.235, -0.055, 0)
			tag.rotation.y = PI / 2
			tag.shaded = false
			add_child(tag)
			var count := Props.label(self, "", at + Vector3(0.24, -0.055, -0.115), 26, Color.WHITE, false)
			count.rotation.y = PI / 2
			count.shaded = false
			count.outline_size = 8
			count.outline_modulate = Color(0.05, 0.05, 0.08)
			_racks[part[0]][k] = [list, tag, count]
	# Carteles en el orden del trabajo, para no perderse.
	# Pintado en el suelo: en la pared lo taparían los focos.
	var floor_text := Props.label(self, "1  CULTIVO", Vector3(-1.25, 0.012, 0.32), 80, Color(0.98, 0.78, 0.18), false)
	floor_text.rotation.x = -PI / 2
	floor_text.shaded = false
	_sign("2  HOJAS", LEAF_RACK + Vector3(-0.22, 2.12, 0), PI / 2, Color(0.16, 0.42, 0.22))
	_sign("3  EMBOLSAR", PACK + Vector3(0, 2.12, 0.52), PI, Color(0.72, 0.42, 0.10))
	_sign("4  BOLSAS", BAG_RACK + Vector3(-0.22, 2.12, 0), PI / 2, Color(0.14, 0.32, 0.60))
	_sign("CRUCES", CROSS + Vector3(0.35, 2.12, 0.52), PI, Color(0.60, 0.16, 0.30))
	_sign("PEDIDOS Y COMPRAS", Vector3(4.47, 2.12, DESK.z), -PI / 2, Color(0.20, 0.22, 0.26))
	# Alfombrilla de goma: aquí se cultiva y por fuera se anda.
	Props.box(self, Vector3(5.3, 0.012, 3.1), Vector3(-1.25, 0.008, -1.5), Props.color(Color(0.13, 0.11, 0.17)))
	for z in [-3.02, 0.06]:
		Props.box(self, Vector3(5.3, 0.014, 0.05), Vector3(-1.25, 0.009, z), Props.color(Color(0.95, 0.75, 0.15)))
	for x in [-3.88, 1.38]:
		Props.box(self, Vector3(0.05, 0.014, 3.1), Vector3(x, 0.009, -1.5), Props.color(Color(0.95, 0.75, 0.15)))
	# En la mesa: bolsitas vacías y las hojas que tocan ahora.
	for i in 6:
		_empty.append(Props.make("props/bolsitas_vacias", self, PACK + Vector3(-0.12 - (i % 3) * 0.13, 0.866, -0.16 + (i / 3) * 0.12), i * 0.2, 1.1))
	for k: String in Cellar.PLANTS:
		_loose[k] = Props.make("props/h_" + k, self, PACK + Vector3(0.45, 0.935, 0.0), 0.6, 1.3)


func _sign(text: String, pos: Vector3, turn: float, back: Color) -> void:
	var b := Props.box(self, Vector3(0.24 + text.length() * 0.085, 0.27, 0.03), pos, Props.color(back))
	b.rotation.y = turn
	var l := Props.label(b, text, Vector3(0, 0, 0.018), 44, Color(0.98, 0.96, 0.90), false)
	l.shaded = false


func _draw_racks() -> void:
	for part: Array in [["bags", cellar.bags], ["leaves", cellar.leaves]]:
		for k: String in Cellar.PLANTS:
			var n: int = part[1].get(k, 0)
			var r: Array = _racks[part[0]][k]
			for i in r[0].size():
				r[0][i].visible = i < n
			r[1].visible = cellar.known.has(k)
			r[2].text = "×%d" % n if n > 0 else ""
	for i in _empty.size():
		_empty[i].visible = i < ceili(cellar.bags_empty / 9.0)
	for k: String in _loose:
		_loose[k].visible = k == packing


func _make_pot(i: int) -> void:
	var root := Node3D.new()
	root.position = POTS[i]
	add_child(root)
	Props.make("props/maceta", root)
	Props.make("props/foco", root, Vector3(0, 2.05, 0))
	var light := SpotLight3D.new()
	light.position = Vector3(0, 1.98, 0)
	light.rotation.x = -PI / 2
	light.light_color = Color(0.68, 0.28, 1.0)
	light.light_energy = 5.0
	light.spot_range = 2.8
	light.spot_angle = 48
	root.add_child(light)
	var holder := Node3D.new()
	holder.position.y = 0.34
	root.add_child(holder)
	_pots.append({"root": root, "holder": holder, "light": light, "shown": "", "status": Garden.icon(root, Vector3(0, 1.62, 0), 0.26)})


func update() -> void:
	_draw_racks()
	for i in _pots.size():
		var v := _pots[i]
		v.root.visible = i < cellar.pot_count()
		var p: Dictionary = cellar.pots[i]
		v.light.light_energy = 8.0 if cellar.up.lamp > 0 else 5.0
		var show: String = "" if p.plant == "" else "p_brote" if p.growth < 0.22 else "p_" + p.plant
		if show != v.shown:
			v.shown = show
			for c in v.holder.get_children():
				c.queue_free()
			if show != "":
				Props.make("props/" + show, v.holder, Vector3.ZERO, i * 1.3)
		var grown: float = clampf((p.growth - 0.22) / 0.78, 0.0, 1.0)
		v.holder.scale = Vector3.ONE * (lerpf(0.7, 1.5, p.growth / 0.22) if show == "p_brote" else lerpf(0.35, 1.0, grown))
		Garden.show_icon(v.status, "" if p.plant == "" else "listo" if p.growth >= 1.0 else "agua" if p.water <= 0.0 else "", Time.get_ticks_msec() / 1000.0 + i)
