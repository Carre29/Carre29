class_name Hands
extends Node3D
## Lo que se ve en primera persona: brazo, herramienta, caja y patada.
## Cada acción tiene su propio movimiento.

const REST := Vector3(0.34, -0.62, -0.30)

var _arm: Node3D
var _grip: Node3D  # muñeca: gira la herramienta sin mover el brazo
var _tools := {}
var _drops := {}
var _box: Node3D
var _lemon_box: Node3D
var _leg: Node3D
var _held: Array[Node3D] = []  # hojas o bolsas que llevas
var _held_what := ""
var _kick_t := 9.0
var _toys := {}
var squirting := false


func _ready() -> void:
	_arm = Node3D.new()
	add_child(_arm)
	Props.make("props/brazo", _arm)
	_grip = Node3D.new()
	_arm.add_child(_grip)
	# herramienta: [modelo, posición en la mano, giro, tamaño]
	var defs := {"water": ["regadera", Vector3(0, -0.20, -0.05), PI, 0.9], "spray": ["insecticida", Vector3(0, -0.10, -0.04), PI, 1.0], "harvest": ["limon", Vector3(0, 0, -0.09), 0.0, 1.0],
		"plant": ["plantel", Vector3(0, -0.05, -0.06), 0.0, 0.8], "cut": ["cuchillo", Vector3(0, 0.0, -0.05), PI / 2, 1.0],
		"pack": ["bolsita", Vector3(0, -0.10, -0.06), 0.4, 1.4], "seed": ["p_brote", Vector3(0, -0.02, -0.06), 0.0, 0.9], "chop": ["hacha", Vector3(0, 0.05, -0.02), -PI / 2, 0.75]}
	for k: String in defs:
		var d: Array = defs[k]
		_tools[k] = Props.make("props/" + d[0], _grip, d[1], d[2], d[3])
		_tools[k].hide()
	_drops.water = Garden.drops(_grip, Vector3(0, 0.03, -0.32), false)
	_drops.spray = Garden.drops(_grip, Vector3(0, 0.13, -0.12), false, Color(1, 1, 1, 0.35))
	for d: CPUParticles3D in _drops.values():
		d.amount = 90
		d.local_coords = false
	_box = Props.make("props/caja_envio", self, Vector3(0, -0.72, -0.72), 0.0, 0.85)
	_lemon_box = Props.make("props/caja_limones", self, Vector3(0, -0.60, -0.70), 0.0, 1.1)
	_leg = Props.make("props/pierna", self, Vector3(0.12, -1.2, -0.2))
	_leg.hide()
	_arm.hide()
	for k: String in ["bate", "pistola_agua"]:
		_toys[k] = Props.make("props/" + k, self, Vector3(0.30, -0.30, -0.55), 0.0, 1.0)
		_toys[k].hide()
	_toys.hacha = Props.make("props/hacha", self, Vector3(0.34, -0.36, -0.58), -PI / 2, 0.72)
	_toys.hacha.rotation = Vector3(0.15, -PI / 2, -0.35)
	_toys.hacha.hide()
	_drops.squirt = Garden.drops(self, Vector3(0.24, -0.20, -0.85), false, Color(0.55, 0.85, 1.0, 0.9))
	_drops.squirt.local_coords = false
	_drops.squirt.amount = 160
	_drops.squirt.direction = Vector3(0, 0.12, -1)
	_drops.squirt.spread = 4
	_drops.squirt.initial_velocity_min = 8.0
	_drops.squirt.initial_velocity_max = 9.5


func kick() -> void:
	_kick_t = 0.0


func kicking() -> bool:
	return _kick_t < 0.55


## action y t (0 a 1): qué se está haciendo y cuánto lleva.
func update(dt: float, action: String, t: float, sim: Sim) -> void:
	_kick_t += dt
	var toy: String = sim.wear.hand
	_leg.visible = kicking() and toy != "bate"
	_toys.pistola_agua.visible = toy == "pistola_agua" and (squirting or action == "")  and sim.hands.box.is_empty()
	_toys.hacha.visible = sim.hands.get("tool", "") == "hacha" and action != "chop" and sim.hands.box.is_empty()
	_toys.bate.visible = toy == "bate" and (kicking() or action == "") and sim.hands.box.is_empty()
	_toys.pistola_agua.position = Vector3(0.24, -0.26 + (0.006 * sin(_kick_t * 60.0) if squirting else 0.0), -0.52)
	# El bate se lleva apoyado y cruza la pantalla al golpear.
	var swing := smoothstep(0.0, 0.35, _kick_t / 0.55) - smoothstep(0.55, 1.0, _kick_t / 0.55) if kicking() else 0.0
	_toys.bate.position = Vector3(0.40, -0.46, -0.55).lerp(Vector3(-0.10, -0.22, -0.75), swing)
	_toys.bate.rotation = Vector3(-0.5, 0, -0.35).lerp(Vector3(-1.25, 0.4, 1.35), swing)
	if kicking():
		var k := _kick_t / 0.55
		var out := sin(minf(1.0, k * 1.6) * PI * 0.5) if k < 0.62 else cos((k - 0.62) / 0.38 * PI * 0.5)
		_leg.position = Vector3(0.10, -1.15, -0.05).lerp(Vector3(0.03, -0.42, -1.05), out)
		_leg.rotation.x = lerpf(-0.7, 0.35, out)
	_lemon_box.visible = sim.hands.box.has(Sim.LEMON_BOX)
	_carry(sim)
	_box.visible = not sim.hands.box.is_empty() and not _lemon_box.visible
	for d: CPUParticles3D in _drops.values():
		d.emitting = false
	_drops.squirt.emitting = squirting
	# Al servir o entregar es la otra persona quien coge las cosas.
	_arm.visible = action not in ["", "serve", "deliver", "store_buy", "store_tray", "store_shelf", "store_glass", "store_serve"]
	if not _arm.visible:
		return
	var tool: String = {"pot_water": "water", "pot_pick": "harvest", "pot_plant": "seed", "pot_trim": "cut", "drop_lemons": "harvest", "store_tree": "harvest", "store_drop": "harvest"}.get(action, action)
	for k: String in _tools:
		_tools[k].visible = k == tool
	var pos := Vector3(0.24, -0.27, -0.55)
	var rot := Vector3.ZERO
	var s := sin(t * PI)
	match tool:
		"water":
			rot = Vector3(-0.75 * smoothstep(0.0, 0.25, t) * smoothstep(1.0, 0.85, t), 0.15, 0.0)
			pos += Vector3(0.04 * sin(t * 9.0), 0.10 * s, -0.10)
			_drops.water.emitting = t > 0.2 and t < 0.85
		"spray":
			pos += Vector3(0.06 * sin(t * 12.0), 0.05 * s, -0.10 + 0.02 * sin(t * 40.0))
			_drops.spray.emitting = fmod(t * 3.0, 1.0) < 0.6
		"harvest":
			if action == "drop_lemons":
				pos += Vector3(-0.05, -0.16 * s, -0.22 * s)
				rot.x = -0.8 * s
			else:
				pos += Vector3(-0.12 * s, 0.24 * s, -0.36 * s)
			_tools.harvest.visible = t > 0.45 or action == "drop_lemons"
		"plant", "seed":
			pos += Vector3(-0.10 * s, -0.20 * smoothstep(0.1, 0.7, t), -0.20 * s)
			rot.x = -0.5 * s
			_tools[tool].visible = t < 0.8
		"cut":
			pos += Vector3(-0.20, 0.12 * absf(cos(t * TAU)) - 0.05, -0.30)
			rot = Vector3(0.35 * absf(cos(t * TAU)), 0.35, 0.9)
		"press":
			pos += Vector3(-0.27, 0.26 - 0.24 * smoothstep(0.0, 0.7, t), -0.36)
			rot.x = 0.4 - 0.7 * smoothstep(0.0, 0.7, t)
		"pack":
			pos += Vector3(-0.10, 0.05 * absf(sin(t * 14.0)), -0.12)
			rot.z = 0.25 * sin(t * 20.0)
		"chop":  # tres hachazos
			var blow := fmod(t * 3.0, 1.0)
			var hit := smoothstep(0.0, 0.45, blow) - smoothstep(0.45, 0.62, blow)
			pos += Vector3(-0.05 + 0.26 * hit, 0.20 + 0.16 * hit, -0.18)
			rot = Vector3(0.2, -0.9 * hit + 0.5, -0.9 * hit - 0.5)
		"squash", "shake":
			pos += Vector3(0.22 * sin(t * 16.0), 0.12 + 0.05 * sin(t * 23.0), -0.20)
			rot.y = 0.6 * sin(t * 16.0)
		_:
			pos += Vector3(-0.10 * s, 0.05 * s, -0.22 * s)
	var in_ := smoothstep(0.0, 0.15, t) * smoothstep(1.0, 0.9, t)
	_arm.position = REST.lerp(pos, in_)
	_arm.rotation = rot * in_ * 0.2
	_grip.rotation = rot * in_ * 0.8


# Las hojas y las bolsas que llevas se ven abajo a la izquierda.
func _carry(sim: Sim) -> void:
	var treat: String = sim.party.hold if sim.party else ""
	var what := str(sim.hands.leaves, sim.hands.bags, treat, sim.shop.hold)
	if what == _held_what:
		return
	_held_what = what
	for n in _held:
		n.queue_free()
	_held.clear()
	for part: Array in [["h_", sim.hands.leaves, 0.7], ["b_", sim.hands.bags, 1.0]]:
		for k: String in part[1]:
			for i in mini(part[1][k], 5):
				var n := _held.size()
				if n < 8:
					_held.append(Props.make("props/" + part[0] + k, self, Vector3(-0.42 + (n % 4) * 0.075, -0.40 + (n / 4) * 0.05, -0.62 + (n % 2) * 0.05), n * 0.7, part[2]))
	if not sim.shop.hold.is_empty():
		var n: int = sim.shop.hold.n
		if n > 1:
			_held.append(Props.make("props/bandeja", self, Vector3(0.0, -0.47, -0.66), 0.0, 1.0))
		for i in mini(n, 12):
			_held.append(Props.make("props/z_" + sim.shop.hold.k, self, Vector3(-0.165 + (i % 4) * 0.11, -0.455, -0.76 + (i / 4) * 0.11) if n > 1 else Vector3(0.24, -0.36, -0.52), i * 1.1, 1.0 if n > 1 else 1.2))
	if treat != "":
		var model: String = {"limonada": "vaso", "hamburguesa": "hamburguesa"}.get(treat, "b_" + treat)
		_held.append(Props.make("props/" + model, self, Vector3(0.24, -0.34, -0.52), 0.4, 1.25))
