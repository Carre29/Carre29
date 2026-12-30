class_name CellarView
extends Node3D
## Dibuja el sótano. Está lejos del jardín, en su propio rincón del mundo.

const AT := Vector3(-300, 0, 0)
const POTS: Array[Vector3] = [Vector3(-1.9, 0, -2.3), Vector3(-0.6, 0, -2.3), Vector3(-3.2, 0, -2.3), Vector3(0.7, 0, -2.3),
	Vector3(-1.9, 0, -0.3), Vector3(-0.6, 0, -0.3), Vector3(-3.2, 0, -0.3), Vector3(0.7, 0, -0.3)]
const PACK := Vector3(-1.7, 0, 2.95)
const CROSS := Vector3(0.8, 0, 2.95)
const DESK := Vector3(3.95, 0, -0.6)
const LADDER := Vector3(3.9, 0, -2.75)
const ENTRY := Vector3(3.2, 0.02, -1.9)

var cellar: Cellar
var _pots: Array[Dictionary] = []
var _bulb: OmniLight3D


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
			["estanteria", Vector3(-4.2, 0, 1.6), PI / 2, Vector3(0.5, 2, 1.35)], ["bidon", Vector3(4.0, 0, 2.9), 0.0, Vector3(0.6, 2, 0.6)], ["bidon", Vector3(3.3, 0, 3.05), 1.0, Vector3(0.6, 2, 0.6)]]:
		Props.make("props/" + solid[0], self, solid[1], solid[2])
		Props.wall(self, solid[3], solid[1] + Vector3(0, 1, 0))
	Props.make("props/escalera", self, LADDER + Vector3(0, 0, -0.55)).rotation.x = -0.12
	Props.make("props/caja", self, Vector3(-3.9, 0, 3.0), 0.4)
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
		_bulb = o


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
	_pots.append({"root": root, "holder": holder, "light": light, "shown": "", "status": Props.label(root, "", Vector3(0, 1.72, 0), 26)})


func update() -> void:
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
		v.status.text = "" if p.plant == "" else "¡Lista!" if p.growth >= 1.0 else "Necesita agua" if p.water <= 0.0 else ""
		v.status.modulate = Color(0.75, 1.0, 0.6) if p.growth >= 1.0 else Color(0.6, 0.85, 1.0)
