class_name Hands
extends Node3D
## Lo que se ve en primera persona: brazo, herramienta, caja, limones y patada.
## Cada acción tiene su propio movimiento.

const REST := Vector3(0.34, -0.62, -0.30)

var _arm: Node3D
var _grip: Node3D  # muñeca: gira la herramienta sin mover el brazo
var _tools := {}
var _drops := {}
var _box: Node3D
var _load: Node3D
var _basket: Node3D
var _bag: Node3D
var _lemons: Array[Node3D] = []
var _leg: Node3D
var _kick_t := 9.0


func _ready() -> void:
	_arm = Node3D.new()
	add_child(_arm)
	Props.make("props/brazo", _arm)
	_grip = Node3D.new()
	_arm.add_child(_grip)
	# herramienta: [modelo, posición en la mano, giro, tamaño]
	var defs := {"water": ["regadera", Vector3(0, -0.20, -0.05), PI, 0.9], "spray": ["insecticida", Vector3(0, -0.10, -0.04), PI, 1.0], "harvest": ["limon", Vector3(0, 0, -0.09), 0.0, 1.0],
		"plant": ["plantel", Vector3(0, -0.05, -0.06), 0.0, 0.8], "cut": ["cuchillo", Vector3(0, 0.0, -0.05), PI / 2, 1.0], "serve": ["vaso", Vector3(0, -0.05, -0.05), 0.0, 1.0],
		"pack": ["bolsita", Vector3(0, -0.10, -0.06), 0.4, 1.4], "seed": ["p_brote", Vector3(0, -0.02, -0.06), 0.0, 0.9]}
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
	_load = Node3D.new()
	_load.position = Vector3(-0.36, -0.42, -0.66)
	add_child(_load)
	_basket = Props.make("props/cesta", _load, Vector3(0, -0.10, 0), 0.4)
	_bag = Props.make("props/mochila", _load, Vector3(0, -0.24, 0), 0.6, 0.8)
	for i in 5:
		_lemons.append(Props.make("props/limon", _load, [Vector3(-0.06, 0, 0), Vector3(0.05, 0.0, 0.02), Vector3(0.0, 0.0, -0.09), Vector3(-0.01, 0.075, -0.02), Vector3(0.09, 0.05, -0.07)][i], i * 1.3, 0.8))
		_lemons[i].rotation = Vector3(1.4, i * 1.7, 0.3)
	_leg = Props.make("props/pierna", self, Vector3(0.12, -1.2, -0.2))
	_leg.hide()
	_arm.hide()


func kick() -> void:
	_kick_t = 0.0


func kicking() -> bool:
	return _kick_t < 0.55


## action y t (0 a 1): qué se está haciendo y cuánto lleva.
func update(dt: float, action: String, t: float, sim: Sim) -> void:
	_kick_t += dt
	_leg.visible = kicking()
	if kicking():
		var k := _kick_t / 0.55
		var out := sin(minf(1.0, k * 1.6) * PI * 0.5) if k < 0.62 else cos((k - 0.62) / 0.38 * PI * 0.5)
		_leg.position = Vector3(0.10, -1.15, -0.05).lerp(Vector3(0.03, -0.42, -1.05), out)
		_leg.rotation.x = lerpf(-0.7, 0.35, out)
	_box.visible = not sim.hands.box.is_empty()
	_load.visible = sim.hands.lemons > 0 and not _box.visible
	_basket.visible = sim.up.basket == 1
	_bag.visible = sim.up.basket == 2
	for i in _lemons.size():
		_lemons[i].visible = i < ceili(5.0 * sim.hands.lemons / sim.carry_max())
	for d: CPUParticles3D in _drops.values():
		d.emitting = false
	_arm.visible = action != ""
	if action == "":
		return
	var tool: String = {"pot_water": "water", "pot_pick": "harvest", "pot_plant": "seed", "deliver": "pack", "drop_lemons": "harvest"}.get(action, action)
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
		"serve":
			pos += Vector3(-0.18 * s, 0.10 * s, -0.42 * smoothstep(0.0, 0.7, t))
		"pack":
			if action == "deliver":
				pos += Vector3(-0.16 * s, 0.10 * s, -0.36 * smoothstep(0.0, 0.7, t))
			else:
				pos += Vector3(-0.10, 0.05 * absf(sin(t * 14.0)), -0.12)
				rot.z = 0.25 * sin(t * 20.0)
		"squash", "shake":
			pos += Vector3(0.22 * sin(t * 16.0), 0.12 + 0.05 * sin(t * 23.0), -0.20)
			rot.y = 0.6 * sin(t * 16.0)
		_:
			pos += Vector3(-0.10 * s, 0.05 * s, -0.22 * s)
	var in_ := smoothstep(0.0, 0.15, t) * smoothstep(1.0, 0.9, t)
	_arm.position = REST.lerp(pos, in_)
	_arm.rotation = rot * in_ * 0.2
	_grip.rotation = rot * in_ * 0.8
