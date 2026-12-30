extends Node3D
## Une las piezas: jugador en primera persona, interacción y guardado.

const SAVE_PATH := "user://partida.save"
const WALK := 4.6
const RUN := 7.0
const REACH := 3.2

var sim := Sim.new()
var save_path := SAVE_PATH
var ui := GameUI.new()
var garden := Garden.new()
var sounds := Sounds.new()
var player := CharacterBody3D.new()
var camera := Camera3D.new()
var _tools := {}
var _hold := 0.0
var _hold_key := ""
var _wait_release := false
var _save_t := 0.0
var _bob := 0.0


func _ready() -> void:
	_keys()
	_load()
	garden.sim = sim
	add_child(garden)
	add_child(sounds)
	ui.sim = sim
	ui.sounds = sounds
	add_child(ui)
	ui.request.connect(func(a: String, arg: Variant) -> void: _act(a, arg))
	ui.closed.connect(_resume)
	ui.new_game.connect(_new_game)
	ui.quit_game.connect(_quit)
	sim.event.connect(_on_event)
	_make_player()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _keys() -> void:
	var map := {"fwd": [KEY_W, KEY_UP], "back": [KEY_S, KEY_DOWN], "left": [KEY_A, KEY_LEFT],
		"right": [KEY_D, KEY_RIGHT], "use": [KEY_E], "run": [KEY_SHIFT], "menu": [KEY_ESCAPE]}
	for a: String in map:
		if InputMap.has_action(a):
			continue
		InputMap.add_action(a)
		for k: Key in map[a]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(a, e)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("use", click)


func _make_player() -> void:
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.75
	shape.shape = cap
	shape.position.y = 0.88
	player.add_child(shape)
	player.position = Vector3(1.0, 0.02, 3.4)
	add_child(player)
	camera.position.y = 1.62
	camera.fov = 72
	camera.near = 0.05
	player.add_child(camera)
	camera.make_current()
	_make_tools()


# Objeto que se ve en la mano mientras se mantiene pulsada la acción.
func _make_tools() -> void:
	for t: String in ["water", "spray", "harvest"]:
		var n := Node3D.new()
		n.position = Vector3(0.42, -0.34, -0.8)
		n.hide()
		camera.add_child(n)
		_tools[t] = n
	var can: Node3D = _tools.water
	Shapes.tube(can, 0.13, 0.12, 0.24, Vector3.ZERO, Color("4aa3d8"))
	var spout := Shapes.tube(can, 0.03, 0.02, 0.32, Vector3(0, 0.05, -0.22), Color("4aa3d8"))
	spout.rotation.x = -1.0
	garden._drops(can, Vector3(0, 0.14, -0.36), false)
	var sp: Node3D = _tools.spray
	Shapes.tube(sp, 0.08, 0.08, 0.3, Vector3.ZERO, Color("e8504a"))
	Shapes.tube(sp, 0.04, 0.04, 0.06, Vector3(0, 0.18, 0), Color.WHITE)
	garden._drops(sp, Vector3(0, 0.18, -0.06), false).material_override = Shapes.mat(Color(1, 1, 1, 0.7))
	Shapes.ball(_tools.harvest, 0.1, Vector3.ZERO, Color("ffe135"))


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("menu"):
		if ui.busy():
			_resume()
		else:
			ui.open_pause()
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif e is InputEventMouseButton and e.pressed and not ui.busy() and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# En _input y no en _unhandled_input: con el ratón capturado, cualquier
# marcador en el centro de la pantalla se quedaría el movimiento.
func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and not ui.busy():
		var k := lerpf(0.0006, 0.005, ui.sensitivity)
		player.rotation.y -= e.relative.x * k
		camera.rotation.x = clampf(camera.rotation.x - e.relative.y * k, -1.45, 1.45)


func _resume() -> void:
	ui.close_all()
	_wait_release = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(dt: float) -> void:
	if not ui.paused():
		sim.tick(dt)
	var dir := Vector3.ZERO
	if not ui.busy():
		var v := Input.get_vector("left", "right", "fwd", "back")
		dir = player.basis * Vector3(v.x, 0, v.y)
	var speed := RUN if Input.is_action_pressed("run") else WALK
	player.velocity = player.velocity.lerp(dir * speed, minf(1.0, dt * 12))
	player.velocity.y = 0.0
	player.move_and_slide()
	player.position.y = 0.02
	_bob += dt * player.velocity.length() * 1.9
	camera.position.y = 1.62 + sin(_bob) * 0.025
	_save_t += dt
	if _save_t > 20.0:
		_save()


func _process(dt: float) -> void:
	garden.update(dt)
	_interact(dt)
	ui.refresh()


# ------------------------------------------------------------- Interacción ---

## Todo lo que se puede mirar ahora: {key, pos, action, arg, label, time}.
func _things() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in Sim.PLOTS.size():
		var o := sim.plot_option(i)
		out.append({"key": "plot%d" % i, "pos": Sim.PLOTS[i] + Vector3(0, 0.9, 0), "action": o.action, "arg": i, "label": o.label, "time": o.time})
	var press := {"key": "press", "pos": Garden.PRESS + Vector3(0, 1, 0), "action": "press", "arg": null, "label": "Exprimir 2 limones", "time": 1.6}
	if sim.juicer_running():
		press.merge({"action": "", "label": "La exprimidora trabaja sola"}, true)
	elif sim.lemons < Sim.LEMONS_PER_GLASS:
		press.merge({"action": "", "label": "Te faltan limones (2 por vaso)"}, true)
	elif sim.cups < 1:
		press.merge({"action": "", "label": "No te quedan vasos (portátil)"}, true)
	out.append(press)
	var stand := {"key": "stand", "pos": Sim.STAND + Vector3(0.6, 1.1, 0), "action": "serve", "arg": null, "label": "Servir (%s)" % Sim.euros(sim.price), "time": 0.35}
	if sim.queue().is_empty():
		stand.merge({"action": "", "label": "Puesto: esperando clientes"}, true)
	elif sim.glasses < 1:
		stand.merge({"action": "", "label": "No te queda limonada: exprime más"}, true)
	out.append(stand)
	out.append({"key": "laptop", "pos": Garden.LAPTOP + Vector3(0, 0.15, 0), "action": "laptop", "arg": null, "label": "Abrir la tienda", "time": 0.0})
	if not sim.hatch_open:
		var locked: bool = sim.up.key == 0
		out.append({"key": "hatch", "pos": Garden.HATCH + Vector3(0, 0.3, 0), "action": "" if locked else "hatch", "arg": null,
			"label": "Una trampilla cerrada con llave. Se oye un zumbido..." if locked else "Abrir la trampilla", "time": 2.0})
	if sim.shoo_possible():
		out.append({"key": "thief", "pos": sim.thief.pos + Vector3(0, 1.2, 0), "action": "shoo", "arg": null, "label": "¡Echar al ladrón!", "time": 0.15})
	return out


func looked_at() -> Dictionary:
	var best := {}
	var best_score := 0.86
	var eye := camera.global_position
	var fwd := -camera.global_basis.z
	for t in _things():
		var to: Vector3 = t.pos - eye
		var flat := Vector2(to.x, to.z).length()
		if flat > REACH:
			continue
		var score := fwd.dot(to.normalized())
		if t.key == "thief":
			score += 0.05
		if score > best_score:
			best_score = score
			best = t
	return best


func _interact(dt: float) -> void:
	for t: Node3D in _tools.values():
		t.hide()
	if ui.busy():
		_hold = 0.0
		return
	var down := Input.is_action_pressed("use")
	if not down:
		_wait_release = false
	var t := looked_at()
	if t.is_empty():
		ui.prompt("")
		_hold = 0.0
		return
	if t.action == "":
		ui.prompt(t.label)
		_hold = 0.0
		return
	var key: String = t.key + t.action
	if key != _hold_key or not down or _wait_release:
		_hold = 0.0
		_hold_key = key
	if down and not _wait_release:
		_hold += dt
		if _tools.has(t.action):
			var n: Node3D = _tools[t.action]
			n.show()
			for c in n.get_children():
				if c is CPUParticles3D:
					c.emitting = true
		if _hold >= t.time:
			_hold = 0.0
			if t.action == "laptop":
				ui.open_laptop()
				ui.prompt("")
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				return
			_act(t.action, t.arg)
	ui.prompt("[E] " + t.label, _hold / t.time if t.time > 0.0 else 0.0)


## En multijugador, un amigo enviaría esta acción al anfitrión en vez de
## aplicarla en su ordenador.
func _act(action: String, arg: Variant) -> void:
	var problem := sim.act(action, arg)
	if problem != "":
		ui.toast(problem, Color("ffd0c4"))
		sounds.play("error")


func _on_event(kind: String, data: Dictionary) -> void:
	sounds.play(kind)
	match kind:
		"served": ui.toast("+ %s" % Sim.euros(data.amount), Color("cdf2b8"))
		"sold":
			ui.toast("+ %s por limones sueltos" % Sim.euros(data.amount), Color("cdf2b8"))
			sounds.play("served")
		"lost": ui.toast("Un cliente se ha cansado de esperar", Color("ffd0c4"))
		"bugs": ui.toast("¡Hay bichos en un limonero!", Color("ecd2ff"))
		"thief": ui.toast("¡Ladrón en el huerto! Corre a echarlo", Color("ffb8a8"))
		"stolen": ui.toast("¡Te ha robado %d limones! Persíguelo" % data.n, Color("ffb8a8"))
		"shooed": ui.toast("Ladrón fuera." + (" Recuperas %d limones" % data.n if data.n > 0 else ""), Color("cdf2b8"))
		"bought":
			ui.toast("Comprado: %s" % Sim.SHOP[data.item].name)
			_save()
		"hatch":
			ui.toast("Una luz morada, olor a planta rara... Continuará.", Color("ecd2ff"))
			_save()


# --------------------------------------------------------------- Guardado ---

# Escribe en un archivo aparte y luego lo cambia: si se va la luz a mitad,
# la partida anterior sigue intacta.
func _save() -> void:
	_save_t = 0.0
	var tmp := save_path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		ui.toast("No se ha podido guardar la partida", Color("ffb8a8"))
		return
	f.store_var(sim.to_dict())
	f.close()
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(save_path)) != OK:
		ui.toast("No se ha podido guardar la partida", Color("ffb8a8"))


func _load() -> void:
	if not FileAccess.file_exists(save_path):
		return
	var f := FileAccess.open(save_path, FileAccess.READ)
	var d: Variant = f.get_var() if f and f.get_length() > 4 else null
	if f:
		f.close()
	if not (d is Dictionary and sim.from_dict(d)):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(save_path), ProjectSettings.globalize_path(save_path + ".rota"))


func _new_game() -> void:
	sim = Sim.new()
	_save()
	get_tree().reload_current_scene()


func _quit() -> void:
	_save()
	get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_quit()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and not ui.busy():
		ui.open_pause()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
