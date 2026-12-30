class_name HomeView
extends Node3D
## Tu casita por dentro. Como el sótano, está en su propio rincón del mundo.
## Cada cosa comprada aparece en su sitio.

const AT := Vector3(-300, 0, 80)
const ENTRY := Vector3(3.3, 0.02, 1.9)
const EXIT := Vector3(3.3, 1.1, 3.35)
const BED := Vector3(-3.3, 0.5, -2.3)
const CATALOG := Vector3(1.95, 1.35, 3.4)
# clave: [[modelo, posición, giro, tamaño, hueco que ocupa]...]
const ITEMS := {
	"bed": [["cama", Vector3(-3.3, 0, -2.3), 0.0, 1.0, Vector3(1.9, 1, 2.2)]],
	"sofa": [["sofa", Vector3(0.1, 0, 0.55), PI, 1.0, Vector3(2.3, 1, 1.0)], ["mesita", Vector3(0.1, 0, -0.75), 0.0, 0.9, Vector3(1.1, 1, 0.6)]],
	"tv": [["mueble_tv", Vector3(0.1, 0, -3.05), 0.0, 1.0, Vector3(1.7, 1, 0.6)]],
	"rug": [["lampara", Vector3(-1.45, 0, -3.0), 0.0, 1.0, Vector3(0.4, 1, 0.4)]],
	"plants": [["planta", Vector3(1.75, 0, -3.0), 0.0, 1.3, Vector3(0.5, 1, 0.5)], ["planta", Vector3(-4.1, 0, 3.05), 1.0, 1.1, Vector3(0.5, 1, 0.5)]],
	"pictures": [["cuadro1", Vector3(-3.3, 1.75, -3.43), 0.0, 1.1, Vector3.ZERO], ["cuadro2", Vector3(-4.42, 1.75, 1.75), PI / 2, 1.1, Vector3.ZERO]],
	"table": [["mesa_comedor", Vector3(-2.5, 0, 1.75), 0.0, 1.0, Vector3(1.5, 1, 0.9)], ["silla", Vector3(-2.9, 0, 0.95), 0.0, 1.0, Vector3.ZERO], ["silla", Vector3(-2.1, 0, 2.55), PI, 1.0, Vector3.ZERO]],
	"kitchen": [["cocina", Vector3(4.12, 0, -1.55), -PI / 2, 1.0, Vector3(0.75, 2, 3.8)]],
	"books": [["libreria", Vector3(-4.28, 0, 0.0), PI / 2, 1.0, Vector3(0.4, 2, 1.3)]],
	"fish": [["acuario", Vector3(-0.75, 0, 3.2), PI, 1.0, Vector3(1.3, 2, 0.5)]],
	"arcade": [["recreativa", Vector3(0.75, 0, 3.05), PI, 1.0, Vector3(0.8, 2, 0.8)]],
}

var sim: Sim
var _made := {}
var _mattress: Node3D
var _panes: Array[StandardMaterial3D] = []
var _guests: Array[Person] = []


func _ready() -> void:
	position = AT
	var wall := Props.mat("wallroom")
	var trim := Props.color(Color(0.92, 0.90, 0.85))
	Props.box(self, Vector3(9.2, 0.2, 7.2), Vector3(0, -0.1, 0), Props.mat("parquet"))
	Props.box(self, Vector3(9.2, 0.2, 7.2), Vector3(0, 2.85, 0), trim)
	Props.wall(self, Vector3(12, 1, 10), Vector3(0, -0.5, 0))
	for s in [-1, 1]:
		Props.box(self, Vector3(9.2, 2.8, 0.1), Vector3(0, 1.38, 3.5 * s), wall)
		Props.box(self, Vector3(9.2, 0.12, 0.03), Vector3(0, 0.06, 3.435 * s), trim)
		Props.wall(self, Vector3(9.4, 3, 0.4), Vector3(0, 1.5, 3.65 * s))
		Props.box(self, Vector3(0.1, 2.8, 7.2), Vector3(4.5 * s, 1.38, 0), wall)
		Props.box(self, Vector3(0.03, 0.12, 7.0), Vector3(4.435 * s, 0.06, 0), trim)
		Props.wall(self, Vector3(0.4, 3, 7.4), Vector3(4.65 * s, 1.5, 0))
	# Ventanas: de día entra claridad y de noche se ven oscuras.
	for at: Array in [[Vector3(0.1, 1.75, -3.44), 0.0], [Vector3(-2.4, 1.75, 3.44), PI], [Vector3(4.44, 1.75, 1.75), -PI / 2]]:
		var w := Node3D.new()
		w.position = at[0]
		w.rotation.y = at[1]
		add_child(w)
		var m := StandardMaterial3D.new()
		m.emission_enabled = true
		_panes.append(m)
		Props.box(w, Vector3(1.6, 1.05, 0.02), Vector3.ZERO, m)
		for s in [-1, 1]:
			Props.box(w, Vector3(1.76, 0.09, 0.08), Vector3(0, 0.55 * s, 0.02), trim)
			Props.box(w, Vector3(0.09, 1.15, 0.08), Vector3(0.83 * s, 0, 0.02), trim)
		Props.box(w, Vector3(0.05, 1.05, 0.05), Vector3(0, 0, 0.02), trim)
	# Puerta de la calle y revista de muebles
	Props.box(self, Vector3(1.2, 2.25, 0.06), Vector3(EXIT.x, 1.12, 3.43), trim)
	Props.box(self, Vector3(1.0, 2.1, 0.08), Vector3(EXIT.x, 1.05, 3.41), Props.mat("T_dark"))
	Props.box(self, Vector3(0.06, 0.06, 0.08), Vector3(EXIT.x - 0.38, 1.05, 3.35), Props.color(Color(0.85, 0.65, 0.25), 0.3))
	Props.box(self, Vector3(1.0, 0.02, 0.6), Vector3(EXIT.x, 0.01, 2.95), Props.color(Color(0.30, 0.26, 0.24)))
	var paper := Props.box(self, Vector3(0.44, 0.60, 0.02), CATALOG + Vector3(0, 0, 0.03), Props.color(Color(0.95, 0.80, 0.25)))
	Props.label(paper, "MUEBLES\nY MÁS", Vector3(0, 0.02, -0.013), 26, Color(0.25, 0.18, 0.1), false).rotation.y = PI
	for x in [-2.2, 2.2]:
		Props.make("props/lampara_techo", self, Vector3(x, 2.72, -0.2))
		var o := OmniLight3D.new()
		o.position = Vector3(x, 1.95, -0.2)
		o.light_color = Color(1.0, 0.86, 0.66)
		o.light_energy = 1.25
		o.omni_range = 7.0
		o.shadow_enabled = x < 0
		add_child(o)
	_mattress = Props.make("props/colchon", self, Vector3(-3.3, 0, -2.3))


static func environment() -> Environment:
	var e := CellarView.environment()
	e.ambient_light_color = Color(0.95, 0.88, 0.80)
	e.ambient_light_energy = 0.75
	return e


func update(dt: float) -> void:
	var day := 0.0 if sim.is_night() else 1.0 - 0.6 * smoothstep(17.0, 21.0, sim.hour())
	for m in _panes:
		m.albedo_color = Color(0.03, 0.04, 0.10).lerp(Color(0.62, 0.80, 0.95), day)
		m.emission = m.albedo_color
		m.emission_energy_multiplier = 0.3 + 0.7 * day
	_mattress.visible = not sim.home.has("bed")
	for k: String in ITEMS:
		if sim.home.has(k) and not _made.has(k):
			_made[k] = true
			for d: Array in ITEMS[k]:
				Props.make("props/" + d[0], self, d[1], d[2], d[3])
				if d[4] != Vector3.ZERO:
					Props.wall(self, d[4], d[1] + Vector3(0, d[4].y / 2, 0))
			if k == "rug":
				Props.box(self, Vector3(3.3, 0.02, 2.5), Vector3(0.1, 0.01, -0.75), Props.mat("carpet"))
				var o := OmniLight3D.new()
				o.position = Vector3(-1.45, 1.6, -2.7)
				o.light_color = Color(1.0, 0.75, 0.45)
				o.light_energy = 0.8
				o.omni_range = 3.0
				add_child(o)
	# Con la casa terminada, tus padres vienen de visita.
	if sim.home_left() == 0 and _guests.is_empty():
		for who: Array in [["padre", Vector3(1.75, 0, 0.2)], ["madre", Vector3(2.35, 0, -0.5)]]:
			var p := Person.create(who[0])
			p.position = who[1]
			add_child(p)
			_guests.append(p)
	for i in _guests.size():
		var turn := int(Time.get_ticks_msec() / 4500.0)
		_guests[i].gesture = "talk" if turn % 2 == i else ""
		_guests[i].say.text = ([["Pues oye... está bien esto.", "¿Y esto lo pagas con limonada?"], ["¡Mi niño tiene casa!", "¿Comes bien, cariño?"]][i][turn / 2 % 2]) if turn % 2 == i else ""
		_guests[i].move(_guests[i].position, dt, 0.6)
