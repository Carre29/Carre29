class_name CellarView
extends Node3D
## Dibuja el sótano. Está lejos del jardín, en su propio rincón del mundo.

const AT := Vector3(-300, 0, 0)
const POTS: Array[Vector3] = [Vector3(-1.9, 0, -2.3), Vector3(-0.6, 0, -2.3), Vector3(-3.2, 0, -2.3), Vector3(0.7, 0, -2.3),
	Vector3(-1.9, 0, -0.3), Vector3(-0.6, 0, -0.3), Vector3(-3.2, 0, -0.3), Vector3(0.7, 0, -0.3),
	# Primera ampliación
	Vector3(-3.2, 0, -5.0), Vector3(-1.9, 0, -5.0), Vector3(-0.6, 0, -5.0), Vector3(0.7, 0, -5.0),
	Vector3(-3.2, 0, -7.0), Vector3(-1.9, 0, -7.0), Vector3(-0.6, 0, -7.0), Vector3(0.7, 0, -7.0),
	# Segunda
	Vector3(-3.2, 0, -9.7), Vector3(-1.9, 0, -9.7), Vector3(-0.6, 0, -9.7), Vector3(0.7, 0, -9.7),
	Vector3(-3.2, 0, -11.7), Vector3(-1.9, 0, -11.7), Vector3(-0.6, 0, -11.7), Vector3(0.7, 0, -11.7)]
const ROOM := 4.7  # largo de cada ampliación
const PACKER := Vector3(-0.45, 0, 3.12)
const DOCK := Vector3(3.3, 0.98, 3.05)  # el dron duerme encima del bidón
const WASHERS: Array[Vector3] = [Vector3(6.2, 0, 0.62), Vector3(7.05, 0, 0.62), Vector3(7.9, 0, 0.62)]
const BANK := Vector3(5.35, 0, 2.85)
const TAPE := Vector3(4.2, 0.02, -3.32)
const SAFE := Vector3(-0.4, 1.8, 3.46)
const BOOK := Vector3(2.55, 0, 0.55)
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
var _back: Node3D  # pared del fondo y salas nuevas
var _rooms := -1
var _crew: Array[Person] = []
var _grandpa: Person
var _packer: Node3D
var _packed: Node3D  # bolsa que sale por la cinta
var _drone: Node3D
var _clutter: Node3D  # báscula y caja de la mesa de embolsar
var _laundry: Node3D  # sala de blanqueo; no existe hasta que se compra
var _plug: Node3D  # ladrillos que tapan su puerta
var _washers: Array[Node3D] = []
var _bills: Array[Node3D] = []
var _screen: Label3D
var _tape: Node3D
var _picture: Node3D
var level := 1  # nivel de los ayudantes
var playing := false  # el minijuego usa la mesa: se quita lo de adorno
var _extra_lights: Array[Node3D] = []


func _ready() -> void:
	position = AT
	_room()
	for i in POTS.size():
		_make_pot(i)


func _room() -> void:
	var brick := Props.mat("cellarwall")
	Props.box(self, Vector3(9.4, 0.2, 7.4), Vector3(0, -0.1, 0), Props.mat("cellarfloor"))
	Props.box(self, Vector3(9.4, 0.2, 7.4), Vector3(0, 2.8, 0), Props.mat("T_dark"))
	Props.box(self, Vector3(9.4, 2.9, 0.2), Vector3(0, 1.4, 3.6), brick)
	Props.wall(self, Vector3(9.4, 3, 0.4), Vector3(0, 1.5, 3.6))
	# Detrás de la escalera siempre hay pared; el resto se abre al ampliar.
	Props.box(self, Vector3(1.9, 2.9, 0.2), Vector3(3.65, 1.4, -3.6), brick)
	Props.wall(self, Vector3(1.9, 3, 0.4), Vector3(3.65, 1.5, -3.6))
	Props.box(self, Vector3(0.2, 2.9, 7.4), Vector3(-4.6, 1.4, 0), brick)
	Props.wall(self, Vector3(0.4, 3, 7.4), Vector3(-4.6, 1.5, 0))
	# La pared derecha tiene un hueco para la sala de blanqueo.
	for z: Array in [[-3.7, 0.95], [2.15, 3.7]]:
		Props.box(self, Vector3(0.2, 2.9, z[1] - z[0]), Vector3(4.6, 1.4, (z[0] + z[1]) / 2), brick)
		Props.wall(self, Vector3(0.4, 3, z[1] - z[0]), Vector3(4.6, 1.5, (z[0] + z[1]) / 2))
	Props.box(self, Vector3(0.2, 0.7, 1.2), Vector3(4.6, 2.5, 1.55), brick)
	_plug = Node3D.new()
	add_child(_plug)
	Props.box(_plug, Vector3(0.2, 2.2, 1.2), Vector3(4.6, 1.05, 1.55), brick)
	Props.wall(_plug, Vector3(0.4, 3, 1.2), Vector3(4.6, 1.5, 1.55))
	Props.wall(self, Vector3(12, 1, 10), Vector3(0, -0.5, 0))
	for x in [-3.0, 0.0, 3.0]:
		Props.box(self, Vector3(0.16, 0.2, 7.2), Vector3(x, 2.62, 0), Props.mat("T_dark"))
	for solid: Array in [["mesa_bolsas", PACK, PI, Vector3(1.75, 2, 0.8)], ["mesa_cruces", CROSS, PI, Vector3(1.75, 2, 0.8)], ["mesa_ordenador", DESK, -PI / 2, Vector3(0.8, 2, 1.4)],
			["estante", BAG_RACK, PI / 2, Vector3(0.6, 2, 1.7)], ["estante", LEAF_RACK, PI / 2, Vector3(0.6, 2, 1.7)], ["bidon", Vector3(4.0, 0, 2.9), 0.0, Vector3(0.6, 2, 0.6)], ["bidon", Vector3(3.3, 0, 3.05), 1.0, Vector3(0.6, 2, 0.6)]]:
		Props.make("props/" + solid[0], self, solid[1], solid[2])
		Props.wall(self, solid[3], solid[1] + Vector3(0, 1, 0))
	Props.make("props/escalera", self, LADDER + Vector3(0, 0, -0.55)).rotation.x = -0.12
	Props.make("props/caja", self, Vector3(2.35, 0, 3.05), 0.4)
	# Atril con el libro del abuelo
	Props.box(self, Vector3(0.09, 0.95, 0.09), BOOK + Vector3(0, 0.47, 0), Props.mat("T_dark"))
	Props.box(self, Vector3(0.42, 0.04, 0.42), BOOK + Vector3(0, 0.02, 0), Props.mat("T_dark"))
	var desk := Props.box(self, Vector3(0.42, 0.03, 0.52), BOOK + Vector3(0, 1.0, 0), Props.mat("T_oak"))
	desk.rotation = Vector3(0.35, 0.3, 0)
	Props.make("props/libro", desk, Vector3(0, 0.02, 0))
	Props.wall(self, Vector3(0.4, 2, 0.4), BOOK + Vector3(0, 1, 0))
	_packer = Node3D.new()
	_packer.position = PACKER
	_packer.rotation.y = PI
	add_child(_packer)
	Props.make("props/embolsadora", _packer)
	_packed = Props.make("props/bolsita", _packer, Vector3(0, 0.22, 0.3))
	_drone = Props.make("props/dron", self, DOCK)
	_clutter = Props.make("props/mesa_bolsas_cosas", self, PACK, PI)
	_make_racks()
	Props.make("props/silla", self, Vector3(3.1, 0, -0.55), PI / 2 + 0.3)
	# La caja fuerte del abuelo, detrás de un cuadro que se abre como una puerta.
	Props.make("props/caja_fuerte", self, SAFE + Vector3(0, 0, 0.02), PI, 0.85)
	_picture = Node3D.new()
	_picture.position = SAFE + Vector3(0.32, 0, -0.10)
	add_child(_picture)
	Props.make("props/cuadro2", _picture, Vector3(-0.32, 0, 0), PI, 1.1)
	_tape = Garden.make_tape(self, TAPE)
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
	return rack + Vector3(0.02, 1.22 if i < 5 else 0.70, 0.62 - (i % 5) * 0.31) if i < 10 else rack + Vector3(0.02, 0.18, 0.62)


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


# Pared del fondo según lo ampliado: cada sala añade ocho macetas.
func _build_rooms(n: int) -> void:
	_rooms = n
	if _back:
		_back.free()
	_back = Node3D.new()
	add_child(_back)
	var brick := Props.mat("cellarwall")
	var end := -3.6 - n * ROOM
	Props.box(_back, Vector3(7.3, 2.9, 0.2), Vector3(-0.95, 1.4, end), brick)
	Props.wall(_back, Vector3(7.3, 3, 0.4), Vector3(-0.95, 1.5, end))
	if n == 0:
		return
	var long := n * ROOM
	var mid := -3.6 - long / 2
	Props.box(_back, Vector3(7.3, 0.2, long), Vector3(-0.95, -0.1, mid - 0.1), Props.mat("cellarfloor"))
	Props.box(_back, Vector3(7.3, 0.2, long), Vector3(-0.95, 2.8, mid - 0.1), Props.mat("T_dark"))
	Props.wall(_back, Vector3(12, 1, long + 2), Vector3(0, -0.5, mid))
	for x in [-4.6, 2.7]:
		Props.box(_back, Vector3(0.2, 2.9, long), Vector3(x, 1.4, mid), brick)
		Props.wall(_back, Vector3(0.4, 3, long), Vector3(x, 1.5, mid))
	for i in n:
		var z := -6.0 - i * ROOM
		Props.box(_back, Vector3(5.3, 0.012, 3.1), Vector3(-1.25, 0.008, z), Props.color(Color(0.13, 0.11, 0.17)))
		for s in [-1, 1]:
			Props.box(_back, Vector3(5.3, 0.014, 0.05), Vector3(-1.25, 0.009, z + 1.55 * s), Props.color(Color(0.95, 0.75, 0.15)))
		# Un marco de vigas en cada paso, y luz para toda la sala.
		Props.box(_back, Vector3(7.2, 0.26, 0.26), Vector3(-0.95, 2.6, -3.6 - i * ROOM), Props.mat("T_dark"))
		for x in [-4.4, 2.5]:
			Props.box(_back, Vector3(0.24, 2.6, 0.26), Vector3(x, 1.3, -3.6 - i * ROOM), Props.mat("T_dark"))
		var text := Props.label(_back, "SALA %d" % (i + 2), Vector3(1.95, 0.012, z), 70, Color(0.98, 0.78, 0.18), false)
		text.rotation = Vector3(-PI / 2, 0, 0)
		text.shaded = false
		for o: Array in [[Vector3(-1.25, 2.0, z), Color(0.72, 0.36, 1.0), 2.6, 5.0], [Vector3(1.8, 2.2, z), Color(1.0, 0.82, 0.58), 1.0, 4.5]]:
			var l := OmniLight3D.new()
			l.position = o[0]
			l.light_color = o[1]
			l.light_energy = o[2]
			l.omni_range = o[3]
			_back.add_child(l)


static func _level_text(n: int) -> String:
	return "Nivel %d" % n if n > 1 else ""


# Los ayudantes van de maceta en maceta. El abuelo, cuando vuelve, se queda mirando.
func _draw_crew(dt: float) -> void:
	while _crew.size() < cellar.up.helper:
		var p := Person.create(["ana", "omar", "marta"][_crew.size()])
		p.position = Vector3(1.6, 0, 1.4)
		add_child(p)
		_crew.append(p)
	while _crew.size() > cellar.up.helper:
		_crew.pop_back().queue_free()
	for i in _crew.size():
		var h: Dictionary = cellar.helpers[i]
		var to := Vector3(1.75, 0, 1.2 - i * 0.7)
		if h.kind == "pack":
			to = PACK + Vector3(-0.3 + i * 0.5, 0, -0.85)
		elif h.kind != "":
			to = POTS[h.pot] + Vector3(0.1, 0, 0.75)
		var who := _crew[i]
		var step := who.position.move_toward(to, 3.4 * cellar.helper_speed * dt)
		who.say.text = _level_text(level)
		var there := who.position.distance_to(to) < 0.25
		who.gesture = "pick" if there and h.kind in ["pick", "plant", "water"] else "serve" if there and h.kind == "pack" else ""
		# Se mueve por su cuenta: aquí el dibujo manda y las reglas solo dicen adónde.
		who.move(to if there else who.position + (step - who.position) * 3.0, dt, PI if h.kind != "pack" else 0.0)
	if cellar.friend("abuelo") and _grandpa == null:
		_grandpa = Person.create("abuelo")
		_grandpa.position = Vector3(2.0, 0, 2.2)
		add_child(_grandpa)
	if _grandpa:
		var turn := int(Time.get_ticks_msec() / 6000.0)
		_grandpa.gesture = "talk" if turn % 2 == 0 else ""
		_grandpa.say.text = ["Riega más. Siempre riega más.", "En mis tiempos había dos macetas.", "Tu padre no sabe nada, ¿verdad?", "Qué bien huele esto."][turn / 2 % 4] if turn % 2 == 0 else ""
		_grandpa.move(_grandpa.position, dt, 2.6)


# Máquinas a un lado, cinta de billetes al otro y, al final, el banco.
func _build_laundry() -> void:
	_plug.free()
	_laundry = Node3D.new()
	add_child(_laundry)
	var tile := Props.color(Color(0.62, 0.74, 0.78))
	var pale := Props.color(Color(0.84, 0.88, 0.88))
	Props.box(_laundry, Vector3(4.0, 0.2, 3.3), Vector3(6.6, -0.1, 1.7), tile)
	Props.box(_laundry, Vector3(4.0, 0.2, 3.3), Vector3(6.6, 2.8, 1.7), Props.mat("T_dark"))
	Props.wall(_laundry, Vector3(5.0, 1, 4), Vector3(6.6, -0.5, 1.7))
	for z in [0.1, 3.3]:
		Props.box(_laundry, Vector3(4.0, 2.9, 0.1), Vector3(6.6, 1.4, z), pale)
		Props.box(_laundry, Vector3(4.0, 0.12, 0.12), Vector3(6.6, 1.35, z), tile)
		Props.wall(_laundry, Vector3(4.0, 3, 0.3), Vector3(6.6, 1.5, z))
	Props.box(_laundry, Vector3(0.1, 2.9, 3.3), Vector3(8.55, 1.4, 1.7), pale)
	Props.wall(_laundry, Vector3(0.3, 3, 3.3), Vector3(8.55, 1.5, 1.7))
	Props.wall(_laundry, Vector3(2.6, 2, 0.8), Vector3(7.05, 1, 0.55))
	Props.wall(_laundry, Vector3(3.3, 2, 0.7), Vector3(6.6, 1, 2.95))
	for at in WASHERS:
		_washers.append(Props.make("props/lavadora", _laundry, at))
	# Cinta transportadora
	Props.box(_laundry, Vector3(2.5, 0.06, 0.34), Vector3(6.95, 0.86, 2.88), Props.color(Color(0.10, 0.10, 0.12)))
	for x in [5.9, 6.95, 8.0]:
		Props.box(_laundry, Vector3(0.07, 0.84, 0.30), Vector3(x, 0.42, 2.88), Props.color(Color(0.45, 0.48, 0.52), 0.4))
	for i in 7:
		_bills.append(Props.make("props/billete" + ["10", "20", "50"][i % 3], _laundry, Vector3(8.0 - i * 0.35, 0.895, 2.88), 0.25 * sin(i * 2.1), 1.3))
	# Ventanilla del banco: el dinero entra por la ranura
	Props.box(_laundry, Vector3(0.75, 1.9, 0.6), BANK + Vector3(0, 0.95, 0.08), Props.color(Color(0.12, 0.24, 0.42)))
	Props.box(_laundry, Vector3(0.03, 0.12, 0.42), BANK + Vector3(0.375, 0.92, 0.03), Props.color(Color(0.02, 0.02, 0.03)))
	Props.box(_laundry, Vector3(0.62, 0.38, 0.03), BANK + Vector3(0, 1.42, -0.22), Props.color(Color(0.03, 0.10, 0.06)))
	_screen = Props.label(_laundry, "", BANK + Vector3(0, 1.42, -0.245), 30, Color(0.55, 1.0, 0.68), false)
	_screen.rotation.y = PI
	_screen.shaded = false
	_screen.pixel_size = 0.0032
	var bank := Props.label(_laundry, "BANCO", BANK + Vector3(0, 1.74, -0.225), 44, Color(1.0, 0.86, 0.35), false)
	bank.rotation.y = PI
	bank.shaded = false
	_sign("BLANQUEO", Vector3(4.47, 2.32, 1.55), -PI / 2, Color(0.12, 0.45, 0.50))
	Props.make("props/lampara_techo", _laundry, Vector3(6.7, 2.7, 1.7))
	var o := OmniLight3D.new()
	o.position = Vector3(6.7, 2.0, 1.7)
	o.light_color = Color(0.90, 0.97, 1.0)
	o.light_energy = 1.5
	o.omni_range = 5.0
	_laundry.add_child(o)


func _draw_laundry(now: float, dt: float) -> void:
	if cellar.up.washer < 1:
		return
	if _laundry == null:
		_build_laundry()
	var on: bool = cellar.wash.amount > 0
	for i in _washers.size():
		_washers[i].visible = i < cellar.up.washer
		_washers[i].position = WASHERS[i] + (Vector3(sin(now * 47.0 + i), 0, cos(now * 39.0 + i)) * 0.006 if on else Vector3.ZERO)
	for b in _bills:
		b.visible = on
		b.position.x -= dt * 0.35 * (0.6 + 0.4 * cellar.up.washer)
		if b.position.x < 5.75:
			b.position.x += 2.45
	_screen.text = "Quedan\n%s" % Sim.euros(cellar.wash.amount) if on else "Todo limpio"


func _draw_machines(dt: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	_draw_laundry(now, dt)
	_tape.visible = not cellar.tapes.has(4)
	_picture.rotation.y = lerp_angle(_picture.rotation.y, -2.2 if cellar.safe_open else -0.10 if not cellar.tapes.is_empty() else 0.0, minf(1.0, dt * 3))
	_packer.visible = cellar.up.packer > 0
	var on := cellar.packer_t > 0.0
	_packer.position.x = PACKER.x + (sin(now * 55.0) * 0.003 if on else 0.0)
	_packed.visible = on
	_packed.position.z = lerpf(0.28, 0.56, cellar.packer_t / Cellar.PACKER_TIME)
	_drone.visible = cellar.up.cutter > 0
	if not _drone.visible:
		return
	var to := DOCK
	if cellar.cutter.pot >= 0:
		# Vuela alto entre macetas y baja a cortar.
		var pot := POTS[cellar.cutter.pot]
		var near := Vector2(_drone.position.x - pot.x, _drone.position.z - pot.z).length() < 0.35
		to = pot + Vector3(0, 1.45 + 0.05 * sin(now * 6.0) if near else 1.86, 0.1)
	elif _drone.position.distance_to(DOCK) > 0.5:
		to = DOCK + Vector3(0, 0.8 if Vector2(_drone.position.x - DOCK.x, _drone.position.z - DOCK.z).length() > 0.3 else 0.0, 0)
	_drone.position = _drone.position.move_toward(to, 5.0 * dt)
	_drone.rotation = Vector3(sin(now * 9.0) * 0.06, _drone.rotation.y + dt * 0.6, cos(now * 8.0) * 0.06) if to != DOCK else Vector3.ZERO


func _sign(text: String, pos: Vector3, turn: float, back: Color) -> void:
	var b := Props.box(self, Vector3(0.22 + text.length() * 0.112, 0.27, 0.03), pos, Props.color(back))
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
		_empty[i].visible = i < ceili(cellar.bags_empty / 9.0) and not playing
	for k: String in _loose:
		_loose[k].visible = k == packing and not playing


func _make_pot(i: int) -> void:
	var root := Node3D.new()
	root.position = POTS[i]
	add_child(root)
	Props.make("props/maceta", root)
	Props.make("props/foco", root, Vector3(0, 2.05, 0))
	var tag := Props.label(root, "", Vector3(0, 0.17, 0.235), 26, Color(0.98, 0.95, 0.88), false)
	tag.shaded = false
	tag.outline_size = 8
	tag.outline_modulate = Color(0.05, 0.05, 0.08)
	var light := SpotLight3D.new()
	light.position = Vector3(0, 1.98, 0)
	light.rotation.x = -PI / 2
	light.light_color = Color(0.68, 0.28, 1.0)
	light.light_energy = 5.0
	light.spot_range = 2.8
	light.spot_angle = 48
	light.visible = i < 8  # en las salas nuevas alumbra una luz común
	root.add_child(light)
	var holder := Node3D.new()
	holder.position.y = 0.34
	root.add_child(holder)
	_pots.append({"root": root, "holder": holder, "light": light, "tag": tag, "shown": "", "status": Garden.icon(root, Vector3(0, 1.62, 0), 0.26)})


func update(dt := 0.0) -> void:
	if _rooms != cellar.up.room:
		_build_rooms(cellar.up.room)
	_draw_crew(dt)
	_clutter.visible = not playing
	_draw_machines(dt)
	_draw_racks()
	for i in _pots.size():
		var v := _pots[i]
		v.root.visible = i < cellar.pot_count()
		var p: Dictionary = cellar.pots[i]
		v.tag.text = "%s\n%d %%" % [Cellar.PLANTS[p.plant].name, int(p.growth * 100)] if p.plant != "" else "Toca:\n%s" % Cellar.PLANTS[p.want].name if p.want != "" else ""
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
		Garden.show_icon(v.status, "" if p.plant == "" else "listo" if p.growth >= 1.0 else "agua" if p.water <= 0.0 else "podar" if not p.trim and p.growth > Cellar.TRIM_FROM and p.growth < Cellar.TRIM_TO else "", Time.get_ticks_msec() / 1000.0 + i)
