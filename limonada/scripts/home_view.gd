class_name HomeView
extends Node3D
## Tu casa por dentro. Los muebles están donde los pone el jugador (sim.furni).

const AT := Vector3(-300, 0, 80)
const ENTRY := Vector3(3.6, 0.02, 2.5)
const EXIT := Vector3(3.6, 1.1, 3.85)
const MATTRESS := Vector3(-3.9, 0, -2.85)
const WINDOWS := [[Vector3(-1.9, 1.62, -3.95), 0.0], [Vector3(-4.95, 1.62, 1.6), PI / 2], [Vector3(-2.6, 1.62, 3.95), PI]]

var sim: Sim
var ghost_id := -1  # mueble que se está colocando
var _made := {}  # id: {node, key, light}
var _mattress: Node3D
var _panes: Array[StandardMaterial3D] = []
var _beams: Array[SpotLight3D] = []
var _bulbs: Array[OmniLight3D] = []
var _guests: Array[Person] = []
var _ghost: Node3D
var _ghost_is := ""
var _pad: MeshInstance3D
var _ok := Props.color(Color(0.25, 0.9, 0.4), 0.9)
var _bad := Props.color(Color(0.95, 0.25, 0.2), 0.9)


func _ready() -> void:
	position = AT
	var w := Sim.ROOM.x
	var d := Sim.ROOM.y
	var wall := Props.mat("muro")
	var panel := Props.mat("zocalo")
	var dark := Props.mat("viga")
	Props.box(self, Vector3(w + 0.2, 0.2, d + 0.2), Vector3(0, -0.1, 0), Props.mat("suelo_casa"))
	Props.box(self, Vector3(w + 0.2, 0.2, d + 0.2), Vector3(0, 2.85, 0), Props.mat("techo"))
	Props.wall(self, Vector3(w + 3, 1, d + 3), Vector3(0, -0.5, 0))
	for s in [-1, 1]:
		var z: float = d / 2 * s
		var x: float = w / 2 * s
		Props.box(self, Vector3(w + 0.2, 2.8, 0.1), Vector3(0, 1.38, z + 0.05 * s), wall)
		Props.box(self, Vector3(0.1, 2.8, d + 0.2), Vector3(x + 0.05 * s, 1.38, 0), wall)
		# Zócalo de madera, listón y rodapié
		for part: Array in [[0.92, 0.46, 0.02, panel], [0.05, 0.94, 0.045, dark], [0.13, 0.065, 0.035, dark], [0.07, 2.72, 0.05, dark]]:
			Props.box(self, Vector3(w, part[0], part[2]), Vector3(0, part[1], z - part[2] / 2 * s), part[3])
			Props.box(self, Vector3(part[2], part[0], d), Vector3(x - part[2] / 2 * s, part[1], 0), part[3])
		Props.wall(self, Vector3(w + 0.6, 3, 0.4), Vector3(0, 1.5, z + 0.2 * s))
		Props.wall(self, Vector3(0.4, 3, d + 0.6), Vector3(x + 0.2 * s, 1.5, 0))
	for x in [-3.3, 0.0, 3.3]:
		Props.box(self, Vector3(0.16, 0.18, d), Vector3(x, 2.67, 0), dark)
	Props.make("props/puerta_casa", self, Vector3(EXIT.x, 0, d / 2 - 0.05), PI)
	Props.box(self, Vector3(0.95, 0.018, 0.58), Vector3(EXIT.x, 0.01, 3.45), Props.color(Color(0.13, 0.11, 0.09), 1.0))
	Props.box(self, Vector3(0.085, 0.13, 0.015), Vector3(EXIT.x - 0.85, 1.2, d / 2 - 0.03), Props.color(Color(0.62, 0.59, 0.52)))
	var cross := _pane_shape()
	for at: Array in WINDOWS:
		var n := Node3D.new()
		n.position = at[0]
		n.rotation.y = at[1]
		add_child(n)
		var m := StandardMaterial3D.new()
		m.emission_enabled = true
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_panes.append(m)
		Props.box(n, Vector3(1.6, 1.2, 0.02), Vector3(0, 0, -0.02), m)
		Props.make("props/ventana_casa", n)
		# El sol entra inclinado y dibuja la ventana en el suelo.
		var beam := SpotLight3D.new()
		beam.position = Vector3(0.2, 0.45, 0.12)
		beam.rotation = Vector3(-0.72, PI + 0.22, 0)
		beam.spot_range = 7.0
		beam.spot_angle = 27.0
		beam.spot_attenuation = 0.4
		beam.shadow_enabled = true
		beam.light_projector = cross
		n.add_child(beam)
		_beams.append(beam)
	for x in [-1.7, 1.7]:
		Props.make("props/lampara_techo", self, Vector3(x, 2.72, -0.1), 0.0, 0.85)
		var o := OmniLight3D.new()
		o.position = Vector3(x, 2.0, -0.1)
		o.light_color = Color(1.0, 0.84, 0.64)
		o.omni_range = 6.5
		o.omni_attenuation = 1.3
		o.shadow_enabled = x < 0
		add_child(o)
		_bulbs.append(o)
	_mattress = Props.make("props/colchon", self, MATTRESS)
	_pad = Props.box(self, Vector3(1, 0.012, 1), Vector3.ZERO, _ok)
	_pad.hide()


# Hueco de la ventana, con su cruz, para la luz que entra.
static func _pane_shape() -> ImageTexture:
	var im := Image.create(128, 128, false, Image.FORMAT_RGB8)
	for y in 128:
		for x in 128:
			var bar := absi(x - 64) < 4 or absi(y - 52) < 3 or x < 16 or x > 111 or y < 22 or y > 105
			im.set_pixel(x, y, Color.BLACK if bar else Color.WHITE)
	return ImageTexture.create_from_image(im)


static func environment() -> Environment:
	var e := CellarView.environment()
	e.ambient_light_color = Color(0.86, 0.80, 0.72)
	e.ambient_light_energy = 0.85
	e.ssao_radius = 1.0
	e.ssao_intensity = 2.6
	e.adjustment_enabled = true
	e.adjustment_contrast = 1.08
	e.adjustment_saturation = 0.82
	return e


func update(dt: float) -> void:
	var hour := sim.hour()
	var night := sim.is_night()
	var low := smoothstep(16.0, 20.5, hour)
	for i in _panes.size():
		_panes[i].albedo_color = Color(0.02, 0.03, 0.07) if night else Color(0.80, 0.84, 0.84).lerp(Color(1.0, 0.52, 0.22), low)
		_panes[i].emission_enabled = false
		_beams[i].light_color = Color(1.0, 0.92, 0.80).lerp(Color(1.0, 0.48, 0.18), low)
		_beams[i].light_energy = 0.0 if night else lerpf(5.5, 7.5, low)
		_beams[i].visible = not night
	for o in _bulbs:
		o.light_energy = 0.55 + 0.75 * smoothstep(17.0, 20.0, hour)
	_draw_furniture()
	_mattress.visible = not sim.furni.any(func(f: Dictionary) -> bool: return f.k == "bed" and f.on)
	# Con la casa terminada, tus padres vienen de visita.
	if sim.home_left() == 0 and _guests.is_empty():
		for who: Array in [["padre", Vector3(2.4, 0, 1.3)], ["madre", Vector3(3.0, 0, 0.6)]]:
			var p := Person.create(who[0])
			p.position = who[1]
			add_child(p)
			_guests.append(p)
	for i in _guests.size():
		var turn := int(Time.get_ticks_msec() / 4500.0)
		_guests[i].gesture = "talk" if turn % 2 == i else ""
		_guests[i].say.text = ([["Pues oye... está bien esto.", "¿Y esto lo pagas con limonada?"], ["¡Mi niño tiene casa!", "¿Comes bien, cariño?"]][i][turn / 2 % 2]) if turn % 2 == i else ""
		_guests[i].move(_guests[i].position, dt, 0.6)


func _draw_furniture() -> void:
	var seen := {}
	for f: Dictionary in sim.furni:
		if not f.on or f.id == ghost_id:
			continue
		seen[f.id] = true
		var key := "%s %.3f %.3f %.3f %.3f" % [f.k, f.x, f.y, f.z, f.r]
		if not _made.has(f.id) or _made[f.id].key != key:
			_remove(f.id)
			_made[f.id] = {"node": _build(f), "key": key, "light": null}
			var lit := _lamp_of(f.k)
			if lit:
				_made[f.id].node.add_child(lit)
				_made[f.id].light = lit
		if _made[f.id].light:
			_made[f.id].light.visible = f.lit
	for id: int in _made.keys():
		if not seen.has(id):
			_remove(id)


func _remove(id: int) -> void:
	if _made.has(id):
		_made[id].node.queue_free()
		_made.erase(id)


func _build(f: Dictionary) -> Node3D:
	var d: Dictionary = Sim.HOME[f.k]
	var n := Props.make("props/m_" + d.model, self, Vector3(f.x, f.y, f.z), f.r)
	if f.k == "billiard":
		Props.make("props/billar_bolas", n).name = "Bolas"
	if not d.has("flat") and not d.has("wall"):
		Props.wall(n, Vector3(d.size.x, 1.2, d.size.y), Vector3(0, 0.6, 0))
	return n


# Luz propia de algunos muebles.
static func _lamp_of(k: String) -> Light3D:
	var def: Array = {"lamp": [Vector3(0, 1.5, 0), Color(1.0, 0.68, 0.36), 1.7, 4.2], "neon": [Vector3(0, 0, 0.35), Color(1.0, 0.72, 0.15), 1.3, 3.2], "tv": [Vector3(0, 1.0, 0.6), Color(0.45, 0.65, 1.0), 0.9, 3.0],
		"arcade": [Vector3(0, 1.4, 0.6), Color(0.5, 0.7, 1.0), 0.7, 2.2], "fish": [Vector3(0, 1.0, 0.45), Color(0.45, 0.85, 1.0), 0.8, 2.2], "desk": [Vector3(0.38, 1.0, 0.0), Color(1.0, 0.74, 0.42), 0.9, 2.2]}.get(k, [])
	if def.is_empty():
		return null
	var o := OmniLight3D.new()
	o.position = def[0]
	o.light_color = def[1]
	o.light_energy = def[2]
	o.omni_range = def[3]
	return o


## Quita o pone las bolas de adorno mientras se juega.
func pool_balls(id: int, on: bool) -> void:
	if _made.has(id):
		_made[id].node.get_node("Bolas").visible = on


## Mueble en el aire mientras se coloca: verde si cabe, rojo si no.
func show_ghost(f: Dictionary, ok: bool) -> void:
	var d: Dictionary = Sim.HOME[f.k]
	if _ghost_is != f.k:
		hide_ghost()
		_ghost_is = f.k
		_ghost = Props.make("props/m_" + d.model, self)
	_ghost.position = Vector3(f.x, f.y, f.z)
	_ghost.rotation.y = f.r
	_pad.visible = not d.has("wall")
	_pad.material_override = _ok if ok else _bad
	_pad.position = Vector3(f.x, 0.012, f.z)
	_pad.rotation.y = f.r
	_pad.scale = Vector3(d.size.x + 0.08, 1, d.size.y + 0.08)


func hide_ghost() -> void:
	if _ghost:
		_ghost.queue_free()
		_ghost = null
	_ghost_is = ""
	_pad.hide()
