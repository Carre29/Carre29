extends Node3D
## Une las piezas: jugador en primera persona, interacción y guardado.

const SAVE_PATH := "user://partida.save"
const TRIAL_PATH := "user://prueba_sotano.save"
const WALK := 4.6
const RUN := 7.0
const REACH := 3.2

# Partida aparte para probar el sótano sin tocar la normal. Sobrevive al recargar la escena.
static var trial := false

var sim := Sim.new()
var save_path := TRIAL_PATH if trial else SAVE_PATH
var cellar_view := CellarView.new()
var seed_pick := "azul"
var inside := false
var _cellar_env := CellarView.environment()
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
var _intro: Intro


func _ready() -> void:
	_keys()
	_load()
	if trial and not sim.started:
		_trial_start()
	garden.sim = sim
	add_child(garden)
	cellar_view.cellar = sim.cellar
	add_child(cellar_view)
	add_child(sounds)
	ui.sim = sim
	ui.trial_mode = trial
	ui.trial.connect(_switch_trial)
	ui.sounds = sounds
	_load_settings()
	add_child(ui)
	ui.settings_changed.connect(_save_settings)
	Scenery.set_quality(get_tree(), ui.high_quality)
	ui.request.connect(func(a: String, arg: Variant) -> void: _act(a, arg))
	ui.closed.connect(_resume)
	ui.new_game.connect(_new_game)
	ui.quit_game.connect(_quit)
	sim.event.connect(_on_event)
	_make_player()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if not sim.started:
		_play_intro()


func _play_intro() -> void:
	ui.hide()
	_intro = Intro.new()
	_intro.finished.connect(func() -> void:
		_intro.queue_free()
		_intro = null
		camera.make_current()
		ui.show()
		_wait_release = true)
	add_child(_intro)


func _keys() -> void:
	var map := {"fwd": [KEY_W, KEY_UP], "back": [KEY_S, KEY_DOWN], "left": [KEY_A, KEY_LEFT],
		"right": [KEY_D, KEY_RIGHT], "use": [KEY_E], "swap": [KEY_Q], "run": [KEY_SHIFT], "menu": [KEY_ESCAPE]}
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
	player.position = Vector3(5.2, 0.02, 9.6)
	player.rotation.y = 0.93
	camera.rotation.x = -0.12
	add_child(player)
	camera.position.y = 1.62
	camera.fov = 72
	camera.near = 0.05
	player.add_child(camera)
	camera.make_current()
	_make_tools()


# Objeto que se ve en la mano mientras se mantiene pulsada la acción.
func _make_tools() -> void:
	for t: String in ["water", "spray", "harvest", "pack"]:
		var n := Node3D.new()
		n.position = Vector3(0.42, -0.34, -0.8)
		n.hide()
		camera.add_child(n)
		_tools[t] = n
	var can: Node3D = _tools.water
	Props.make("props/regadera", can, Vector3(0, -0.12, 0), PI).rotation.x = -0.35
	Garden.drops(can, Vector3(0, 0.02, -0.33), false)
	var sp: Node3D = _tools.spray
	Props.make("props/insecticida", sp, Vector3(0, -0.1, 0), PI)
	Garden.drops(sp, Vector3(0, 0.13, -0.08), false, Color(1, 1, 1, 0.35))
	Props.make("props/limon", _tools.harvest)
	Props.make("props/bolsita", _tools.pack, Vector3.ZERO, 0.4, 1.6)


func _unhandled_input(e: InputEvent) -> void:
	if _intro:
		return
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
	if e is InputEventMouseMotion and not ui.busy() and _intro == null:
		var k := lerpf(0.0006, 0.005, ui.sensitivity)
		player.rotation.y -= e.relative.x * k
		camera.rotation.x = clampf(camera.rotation.x - e.relative.y * k, -1.45, 1.45)


func _travel(down: bool) -> void:
	inside = down
	ui.inside = down
	ui.fade()
	sounds.play("harvest")
	player.velocity = Vector3.ZERO
	player.position = CellarView.AT + CellarView.ENTRY if down else Garden.HATCH + Vector3(-1.9, 0.02, 0.6)
	player.rotation.y = 0.9 if down else 0.6
	camera.rotation.x = -0.1
	camera.environment = _cellar_env if down else null
	for sun: Node3D in get_tree().get_nodes_in_group("sol"):
		sun.visible = not down
	_wait_release = true
	if down and sim.cellar.stats.planted == 0:
		ui.open_note()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _resume() -> void:
	ui.close_all()
	_wait_release = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(dt: float) -> void:
	if not ui.paused():
		sim.tick(dt)
	var dir := Vector3.ZERO
	if not ui.busy() and _intro == null:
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
	if inside:
		cellar_view.update()
	if _intro == null:
		_interact(dt)
	ui.refresh()


# ------------------------------------------------------------- Interacción ---

## Todo lo que se puede mirar ahora: {key, pos, action, arg, label, time}.
func _things() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not sim.started:
		out.append({"key": "start", "pos": Sim.STAND + Vector3(0, 0.8, 0), "action": "start", "arg": null, "label": "Empezar tu negocio", "time": 0.6})
		return out
	if inside:
		return _cellar_things()
	for i in Sim.PLOTS.size():
		var o := sim.plot_option(i)
		if o.label == "":
			continue
		out.append({"key": "plot%d" % i, "pos": Sim.PLOTS[i] + Vector3(0, lerpf(0.3, 1.0, sim.plots[i].growth), 0), "action": o.action, "arg": i, "label": o.label, "time": o.time})
	var press := {"key": "press", "pos": Garden.PRESS + Vector3(0, 0.25, 0), "action": "press", "arg": null, "label": "Exprimir 2 limones", "time": 1.6}
	if sim.juicer_running():
		press.merge({"action": "", "label": "La exprimidora trabaja sola"}, true)
	elif sim.lemons < Sim.LEMONS_PER_GLASS:
		press.merge({"action": "", "label": "Te faltan limones (2 por vaso)"}, true)
	elif sim.cups < 1:
		press.merge({"action": "", "label": "No te quedan vasos (portátil)"}, true)
	out.append(press)
	var stand := {"key": "stand", "pos": Sim.STAND + Vector3(0, 0.95, 0.1), "action": "serve", "arg": null, "label": "Servir (%s)" % Sim.euros(sim.price), "time": 0.35}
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
	else:
		out.append({"key": "down", "pos": Garden.HATCH + Vector3(0, 0.2, 0), "action": "down", "arg": null, "label": "Bajar al sótano", "time": 0.4})
	for o in sim.cellar.orders:
		if o.accepted:
			var ready: bool = sim.cellar.bags.get(o.plant, 0) >= o.qty
			var text := "Entregar %d × %s (%s)" % [o.qty, Cellar.PLANTS[o.plant].name, Sim.euros(o.pay)]
			if not ready:
				text = "Quiere %d × %s: no llevas suficientes" % [o.qty, Cellar.PLANTS[o.plant].name]
			elif sim.cellar.cop_near(o.pos):
				text += " ¡POLICÍA CERCA!"
			out.append({"key": "buyer%d" % o.id, "pos": o.pos + Vector3(0, 1.3, 0), "action": "deliver" if ready else "", "arg": o.id, "label": text, "time": 0.7})
	if sim.shoo_possible():
		out.append({"key": "thief", "pos": sim.thief.pos + Vector3(0, 1.2, 0), "action": "shoo", "arg": null, "label": "¡Echar al ladrón!", "time": 0.15})
	return out


func _cellar_things() -> Array[Dictionary]:
	var c := sim.cellar
	if c.seeds.get(seed_pick, 0) < 1 and not c.seeds.is_empty():
		seed_pick = c.seeds.keys()[0]
	var out: Array[Dictionary] = []
	for i in c.pot_count():
		var o := c.pot_option(i, seed_pick)
		var arg: Variant = [i, seed_pick] if o.action == "pot_plant" else i
		var text: String = o.label
		if o.action == "pot_plant" and c.seeds.size() > 1:
			text += "   [Q] otra semilla"
		out.append({"key": "pot%d" % i, "pos": CellarView.AT + CellarView.POTS[i] + Vector3(0, 0.6, 0), "action": o.action, "arg": arg, "label": text, "time": o.time})
	var pick := c.pack_choice()
	var pack := {"key": "pack", "pos": CellarView.AT + CellarView.PACK + Vector3(0, 0.95, 0), "action": "pack", "arg": pick, "label": "", "time": 0.7}
	if pick == "":
		pack.merge({"action": "", "label": "Mesa de bolsitas: necesitas hojas"}, true)
	elif c.bags_empty < 1:
		pack.merge({"action": "", "label": "No te quedan bolsitas (ordenador viejo)"}, true)
	else:
		pack.label = "Embolsar %s (%d)" % [Cellar.PLANTS[pick].name, c.leaves[pick]]
	out.append(pack)
	out.append({"key": "cross", "pos": CellarView.AT + CellarView.CROSS + Vector3(0, 1.05, 0), "action": "terminal", "arg": "Cruces", "label": "Cruzar plantas", "time": 0.0})
	out.append({"key": "desk", "pos": CellarView.AT + CellarView.DESK + Vector3(0, 1.15, 0), "action": "terminal", "arg": "Pedidos", "label": "Usar el ordenador viejo", "time": 0.0})
	out.append({"key": "up", "pos": CellarView.AT + CellarView.LADDER + Vector3(0, 1.4, -0.4), "action": "up", "arg": null, "label": "Subir al jardín", "time": 0.4})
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
	if Input.is_action_just_pressed("swap") and t.action == "pot_plant":
		var all: Array = sim.cellar.seeds.keys()
		seed_pick = all[(all.find(seed_pick) + 1) % all.size()]
	var key: String = t.key + t.action
	if key != _hold_key or not down or _wait_release:
		_hold = 0.0
		_hold_key = key
	if down and not _wait_release:
		_hold += dt
		var tool: String = {"pot_water": "water", "deliver": "pack"}.get(t.action, t.action)
		if _tools.has(tool):
			var n: Node3D = _tools[tool]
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
			if t.action == "terminal":
				ui.open_terminal(t.arg)
				ui.prompt("")
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				return
			if t.action in ["down", "up"]:
				_travel(t.action == "down")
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
		"start":
			ui.toast("Tus padres te han dejado %s" % Sim.euros(sim.money), Color("cdf2b8"))
			sounds.play("served")
			_save()
		"served":
			ui.toast("+ %s" % Sim.euros(data.amount) + (" y blanqueas %s" % Sim.euros(data.clean) if data.clean > 0 else ""), Color("cdf2b8"))
		"order": ui.toast("Mensaje nuevo: quieren %s" % data.text, Color("e3d0ff"))
		"accepted": ui.toast("Te esperan: %s" % data.name, Color("e3d0ff"))
		"delivered":
			ui.toast("+ %s en dinero sucio" % Sim.euros(data.amount), Color("e3d0ff"))
			_save()
		"order_failed": ui.toast("Se han cansado de esperar: %s" % data.name, Color("ffd0c4"))
		"cop": ui.toast("Pasa un policía por la calle", Color("bcd6ff"))
		"caught": ui.toast("¡Te han pillado! Multa de %s y pierdes las bolsas" % Sim.euros(data.fine), Color("ffb8a8"))
		"crossed": ui.toast("Cruce hecho: 2 de %s" % data.name, Color("e3d0ff"))
		"discovered":
			ui.toast("¡Planta nueva! %s: %s" % [data.name, data.fx], Color("fff0a8"))
			_save()
		"market": _save()
		"sold":
			ui.toast("+ %s por limones sueltos" % Sim.euros(data.amount), Color("cdf2b8"))
			sounds.play("served")
		"lost": ui.toast("Un cliente se ha cansado de esperar", Color("ffd0c4"))
		"bugs": ui.toast("¡Hay bichos en un limonero!", Color("ecd2ff"))
		"thief": ui.toast("¡Ladrón en el huerto! Corre a echarlo", Color("ffb8a8"))
		"stolen": ui.toast("¡Te ha robado %d limones! Persíguelo" % data.n, Color("ffb8a8"))
		"shooed": ui.toast("Ladrón fuera." + (" Recuperas %d limones" % data.n if data.n > 0 else ""), Color("cdf2b8"))
		"rescue": ui.toast("Mamá te ha comprado un limonero. «No se lo digas a tu padre»", Color("cdf2b8"))
		"family":
			ui.toast(data.line, Color("cdf2b8"))
			sounds.play("bought")
			_save()
		"bought":
			ui.toast("Comprado: %s" % Sim.SHOP[data.item].name)
			_save()
		"hatch":
			ui.toast("Una luz morada, olor a planta rara... Baja a ver", Color("ecd2ff"))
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


func _load_settings() -> void:
	var c := ConfigFile.new()
	if c.load("user://ajustes.cfg") == OK:
		ui.sensitivity = clampf(float(c.get_value("juego", "raton", 0.5)), 0.0, 1.0)
		sounds.volume = clampf(float(c.get_value("juego", "volumen", 0.7)), 0.0, 1.0)
		ui.high_quality = bool(c.get_value("juego", "calidad", true))


func _save_settings() -> void:
	var c := ConfigFile.new()
	c.set_value("juego", "raton", ui.sensitivity)
	c.set_value("juego", "volumen", sounds.volume)
	c.set_value("juego", "calidad", ui.high_quality)
	c.save("user://ajustes.cfg")
	ui.show_quality()
	Scenery.set_quality(get_tree(), ui.high_quality)


func _trial_start() -> void:
	sim.act("start", null)
	sim.hatch_open = true
	sim.up.key = 1
	sim.money = 6000
	sim.family = 2
	sim.cups = 20
	sim.lemons = 14
	sim.glasses = 4
	sim.stats.merge({"planted": 2, "watered": 2, "harvested": 20, "squeezed": 40, "served": 40}, true)
	sim.up.merge({"plot": 1, "juicer": 1, "fence": 1}, true)
	for i in 3:
		sim.plots[i].merge({"owned": true, "planted": i < 2, "growth": 1.0 if i < 2 else 0.0, "ripe": 3 if i < 2 else 0, "water": 1.0}, true)


func _switch_trial() -> void:
	_save()
	trial = not trial
	get_tree().reload_current_scene()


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
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and _intro == null and not ui.busy():
		ui.open_pause()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
