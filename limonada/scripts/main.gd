extends Node3D
## Une las piezas: jugador en primera persona, interacción y guardado.

const SAVE_PATH := "user://partida.save"
const TRIAL_PATH := "user://prueba_sotano.save"
const WALK := 4.6
const RUN := 7.4
const JUMP := 4.9
const GRAVITY := 14.0
const REACH := 3.2
# Lo que pone la barra mientras se hace cada cosa.
const WORK := {"plant": "Plantando", "water": "Regando", "spray": "Echando insecticida", "squash": "Quitando bichos", "harvest": "Recogiendo", "drop_lemons": "Dejando limones",
	"serve": "Sirviendo", "take_box": "Cogiendo la caja", "unpack": "Poniendo las cosas", "pot_plant": "Plantando", "pot_water": "Regando", "pot_pick": "Cosechando", "pot_trim": "Podando", "tape": "Cogiendo la cinta", "safe": "Girando la rueda", "pack": "Embolsando",
	"take_bag": "Cogiendo", "chop": "Cortando", "settle": "Colocando", "store_tree": "Recogiendo", "store_drop": "Dejando los limones", "store_tray": "Cogiendo la bandeja", "store_shelf": "Colocando", "store_glass": "Cogiendo", "store_serve": "Sirviendo", "store_bags": "Guardando las bolsas", "store_leaves": "Guardando las hojas", "deliver": "Entregando", "shed": "Abriendo", "hatch": "Abriendo", "rug": "Apartando la alfombra", "party_start": "Enchufando la gramola", "party_take": "Cogiendo", "party_give": "Dándoselo", "herb": "Recogiendo", "special_load": "Preparando la jarra", "special_toggle": "Moviendo la jarra", "fill_box": "Llenando la caja", "store_box": "Guardando", "unstore_box": "Cogiendo la caja", "empty_box": "Vaciando", "down": "Bajando", "up": "Subiendo"}

# Partida aparte para probar el sótano sin tocar la normal. Sobrevive al recargar la escena.
static var trial := false

var sim := Sim.new()
var save_path := TRIAL_PATH if trial else SAVE_PATH
var cellar_view := CellarView.new()
var home_view := HomeView.new()
var pack_game := PackGame.new()
var store_view := StoreView.new()
var pool_game := PoolGame.new()
var _pool_id := -1
var screen := Screen.new()
var _cam_from := Vector3.ZERO  # dónde estabas en los dos últimos pasos de física
var _cam_to := Vector3.ZERO
var _after := Callable()  # pantalla que espera a que cierres la de ahora
var _placing := {}  # mueble que llevas: {id, k, x, y, z, r}
var me := Person.create("jugador")  # tu personaje, para verte por fuera
var outside_view := false
var _far_cam := Camera3D.new()
var _splash_t := 0.0
var ui := GameUI.new()
var garden := Garden.new()
var sounds := Sounds.new()
var hands := Hands.new()
var player := CharacterBody3D.new()
var camera := Camera3D.new()
var pack_pick := ""
var where := ""  # "" en la calle, "cellar" en el sótano, "home" en tu casa
var inside: bool:
	get: return where != ""
var _envs := {"": null, "cellar": CellarView.environment(), "home": HomeView.environment()}
var _job := {}  # acción en marcha: {thing, t, time, anim}
var _released := true  # hay que soltar la tecla antes de repetir
var _press := 0  # pasos hechos al exprimir a mano
var _save_t := 0.0
var _bob := 0.0
var _vy := 0.0
var _kick_hit := false
var _hinted := false
var _wet := false
var _intro: Intro


func _ready() -> void:
	_load()
	if trial and not sim.started:
		_trial_start()
	add_child(sounds)
	add_child(screen)
	ui.screen = screen
	_load_settings()
	garden.sim = sim
	add_child(garden)
	cellar_view.cellar = sim.cellar
	add_child(cellar_view)
	home_view.sim = sim
	add_child(home_view)
	pack_game.sim = sim
	pack_game.sounds = sounds
	pack_game.done.connect(func(plant: String, n: int, clean: bool) -> void: _act("pack_many", [plant, n, clean]))
	pack_game.closed.connect(_leave_table)
	add_child(pack_game)
	pool_game.sounds = sounds
	pool_game.closed.connect(_leave_pool)
	pool_game.finished.connect(func(mode: String, won: bool, shots: int) -> void:
		if won:
			_act("record", ["pool_" + mode, shots if mode == "solo" else 1]))
	add_child(pool_game)
	store_view.sim = sim
	add_child(store_view)
	add_child(me)
	me.hide()
	ui.sim = sim
	ui.trial_mode = trial
	ui.sounds = sounds
	add_child(ui)
	ui.settings_changed.connect(_save_settings)
	screen.apply()
	ui.request.connect(func(a: String, arg: Variant) -> void: _act(a, arg))
	ui.closed.connect(_resume)
	ui.new_game.connect(_new_game)
	ui.quit_game.connect(_quit)
	ui.trial.connect(_switch_trial)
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
		ui.toast("%s%s%s%s: moverte      %s: usar      %s: inventario y objetivo" % [Keys.label("fwd"), Keys.label("left"), Keys.label("back"), Keys.label("right"), Keys.label("use"), Keys.label("bag")], GameUI.PAPER, 9.0)
		_released = false)
	add_child(_intro)


func _make_player() -> void:
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.7
	shape.shape = cap
	shape.position.y = 0.88
	player.add_child(shape)
	player.position = Vector3(5.4, 0.02, 9.3)
	player.rotation.y = 0.93
	player.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	camera.rotation.x = -0.12
	add_child(player)
	camera.position.y = 1.62
	camera.fov = screen.fov
	camera.near = 0.05
	camera.far = 900
	player.add_child(camera)
	if _intro == null:
		camera.make_current()
	camera.add_child(hands)
	_far_cam.fov = 68
	_far_cam.near = 0.05
	_far_cam.far = 900
	player.add_child(_far_cam)


# En _input y no en _unhandled_input: con el ratón capturado, cualquier
# marcador en el centro de la pantalla se quedaría el movimiento.
func _input(e: InputEvent) -> void:
	if ui.rebinding(e):
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseMotion and not ui.busy() and _intro == null:
		var k := lerpf(0.0006, 0.005, ui.sensitivity)
		# screen_relative: el ratón gira igual a cualquier resolución.
		player.rotation.y -= e.screen_relative.x * k
		camera.rotation.x = clampf(camera.rotation.x - e.screen_relative.y * k, -1.45, 1.45)
	elif e.is_action_pressed("bag") and _intro == null and not ui.busy():
		ui.toggle_bag()
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("view") and _intro == null and not ui.busy():
		_set_view(not outside_view)
	elif e.is_action_pressed("book") and _intro == null and sim.hatch_open:
		if ui.book_open():
			_resume()
		elif not ui.busy():
			_open(ui.open_book)
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("phone") and _intro == null and sim.cellar.up.phone > 0:
		if ui.phone_open():
			_resume()
		elif not ui.busy():
			_open(ui.open_phone)
		get_viewport().set_input_as_handled()


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and (e.physical_keycode == KEY_F11 or (e.physical_keycode == KEY_ENTER and e.alt_pressed)):
		screen.toggle("full")
		_save_settings()
		get_viewport().set_input_as_handled()
		return
	if _intro:
		return
	if e.is_action_pressed("menu"):
		if ui.busy():
			_resume()
		else:
			ui.open_pause()
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif not _placing.is_empty() and not ui.busy() and ((e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_R) or (e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN])):
		var back: bool = e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_WHEEL_DOWN
		_placing.r = wrapf(_placing.r + (-1.0 if back else 1.0) * (PI / 4 if e is InputEventKey else PI / 12), -PI, PI)
		sounds.play("soltar", 1.2)
	elif e is InputEventMouseButton and e.pressed and not ui.busy() and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _set_view(on: bool) -> void:
	outside_view = on
	me.visible = on
	hands.visible = not on
	(_far_cam if on else camera).make_current()
	if on:
		me.position = player.position


# Cámara detrás del hombro; si hay una pared, se acerca.
func _follow_me(dt: float) -> void:
	me.dress(sim.wear)
	if not outside_view:
		return
	var busy: String = _job.get("anim", "")
	me.gesture = "" if busy == "" else "serve" if busy in ["serve", "press", "cut"] else "pick"
	me.move(player.position, dt, player.rotation.y + PI, "run" if Vector2(player.velocity.x, player.velocity.z).length() > 5.5 else "walk")
	var head := camera.global_position
	var back := camera.global_basis * Vector3(0.45, 0.25, 2.6)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(head, head + back, 0xFFFFFFFF, [player.get_rid()]))
	_far_cam.global_transform = Transform3D(camera.global_basis, hit.position - back.normalized() * 0.2 if not hit.is_empty() else head + back)
	_far_cam.global_position.y = maxf(_far_cam.global_position.y, 0.25)
	_far_cam.environment = camera.environment


func _travel(to: String) -> void:
	var from := where
	where = to
	ui.inside = inside
	ui.fade()
	sounds.play("puerta")
	player.velocity = Vector3.ZERO
	_vy = 0.0
	match to:
		"cellar":
			player.position = CellarView.AT + CellarView.ENTRY
			player.rotation.y = 0.9
		"home":
			player.position = HomeView.AT + HomeView.ENTRY
			player.rotation.y = 0.55
		_:
			player.position = Garden.HATCH + Vector3(-0.2, 0.02, 1.35) if from == "cellar" else Vector3(3.6, 0.02, -2.9)
			player.rotation.y = PI
	camera.rotation.x = -0.1
	camera.environment = _envs[to]
	for sun: Node3D in get_tree().get_nodes_in_group("sol"):
		sun.visible = not inside
	_released = false
	if to == "cellar" and sim.cellar.stats.planted == 0:
		ui.open_note()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _sit_at_table() -> void:
	_set_view(false)
	ui.packing = true
	cellar_view.playing = true
	ui.prompt("")
	hands.hide()
	pack_game.open(camera)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _play_pool(id: int) -> void:
	_pool_id = id
	var f := sim._piece(id)
	_set_view(false)
	ui.packing = true
	ui.prompt("")
	hands.hide()
	home_view.pool_balls(id, false)
	pool_game.open(Transform3D(Basis(Vector3.UP, f.r), HomeView.AT + Vector3(f.x, 0, f.z)), camera)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _leave_pool() -> void:
	pool_game.close()
	home_view.pool_balls(_pool_id, true)
	_leave_table()


func _leave_table() -> void:
	ui.packing = false
	cellar_view.playing = false
	hands.show()
	camera.make_current()
	_resume()


func _resume() -> void:
	if pack_game.active():
		pack_game.close()
		return
	if pool_game.active():
		_leave_pool()
		return
	ui.close_all()
	if _after.is_valid():
		var next := _after
		_after = Callable()
		_open(next)
		return
	garden.talking = false
	_released = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(dt: float) -> void:
	if not ui.paused() and _intro == null:
		sim.tick(dt)
	var dir := Vector3.ZERO
	var free := not ui.busy() and _intro == null
	if free:
		var v := Input.get_vector("left", "right", "fwd", "back")
		dir = player.basis * Vector3(v.x, 0, v.y)
	var ground := 0.02 + (Garden.floor_at(player.position) if where == "" and sim.home.has("pool") else 0.0)
	var on_floor := player.position.y <= ground + 0.001
	var wet := player.position.y < Garden.WATER - 0.25 and where == ""
	if free and on_floor and Input.is_action_just_pressed("jump"):
		_vy = JUMP
	var speed := RUN if Input.is_action_pressed("run") else WALK
	if not sim.hands.box.is_empty():
		speed *= 0.82
	if wet:
		speed = minf(speed * 0.55, 3.0)
	var flat := Vector3(player.velocity.x, 0, player.velocity.z).lerp(dir * speed, minf(1.0, dt * (12.0 if on_floor else 4.0)))
	_vy = _vy - GRAVITY * dt if not on_floor or _vy > 0.0 else 0.0
	if wet:
		_vy = maxf(_vy, -1.6)  # el agua frena la caída
	if wet != _wet:
		_wet = wet
		sounds.play("regar", 0.7 if wet else 1.1)
	# Si alguien te ha movido de golpe, la cámara no se desliza hasta allí.
	_cam_from = _cam_to if player.position.is_equal_approx(_cam_to) else player.position
	player.velocity = flat + Vector3(0, _vy, 0)
	player.move_and_slide()
	ground = 0.02 + (Garden.floor_at(player.position) if where == "" and sim.home.has("pool") else 0.0)
	if player.position.y <= ground:
		player.position.y = ground
		_vy = 0.0
	_cam_to = player.position
	if sim.started and not sim.shed_open and not _hinted and sim.time > 100.0 and player.position.distance_to(Garden.SHED_DOOR) < 9.0 and free:
		_hinted = true
		ui.toast("Del trastero del abuelo sale un zumbido... y una luz morada", Color("e3d0ff"), 6.0)
	_save_t += dt
	if _save_t > 20.0:
		_save()


func _process(dt: float) -> void:
	_smooth_camera(dt)
	garden.press_step = _press if _job.is_empty() or _job.anim != "press" else _press + 1
	garden.update(dt)
	if where == "cellar":
		cellar_view.level = sim.levels.helper
		cellar_view.update(dt)
	elif where == "home":
		home_view.update(dt)
	else:
		store_view.update(dt)
	# Lo que marca el móvil: peligro en el sitio del comprador más cercano.
	ui.signal_level = _phone_signal()
	if _intro == null:
		_interact(dt)
		_kick(dt)
	_follow_me(dt)
	hands.update(dt, _job.get("anim", ""), _job.get("t", 0.0) / _job.get("time", 1.0), sim)
	var truck := 0.0
	if not sim.truck.is_empty() and not inside:
		truck = clampf(1.0 - absf(sim.truck.x - player.position.x) / 45.0, 0.0, 1.0)
	sounds.update(dt, inside or sim.is_night(), 0.0 if ui.paused() else truck)
	ui.refresh(dt)


# ------------------------------------------------------------- Interacción ---

# La física va a 60 pasos por segundo y el monitor puede ir a más: entre paso y paso la cámara
# avanza poco a poco, y así no se ven tirones ni imágenes dobles al andar.
func _smooth_camera(dt: float) -> void:
	var slip := Vector3.ZERO
	if player.position.is_equal_approx(_cam_to) and _cam_from.distance_to(_cam_to) < 1.0:
		slip = _cam_from.lerp(_cam_to, clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)) - _cam_to
	var moved := Vector2(player.velocity.x, player.velocity.z).length()
	if player.position.y <= 0.1 and moved > 0.1:
		_bob += dt * moved * 1.9
	var sway := (sin(_bob) * 0.022 if screen.bob else 0.0) + (0.03 * sin(Time.get_ticks_msec() * 0.0018) if _wet else 0.0)
	camera.position = player.basis.inverse() * slip + Vector3(0, 1.62 + sway, 0)


## Todo lo que se puede mirar ahora: {key, pos, action, arg, label, time}.
func _things() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not sim.started:
		out.append({"key": "start", "pos": Sim.STAND + Vector3(0, 0.8, 0), "action": "start", "arg": null, "label": "Empezar tu negocio", "time": 0.3})
		return out
	if inside:
		return _cellar_things() if where == "cellar" else _home_things()
	if not sim.hands.box.is_empty():
		return _box_things()
	for b: Dictionary in sim.boxes:
		var what: Array = b.items.keys().map(func(k: String) -> String: return k if k == Sim.LEMON_BOX else Sim.MOVE[k] if Sim.MOVE.has(k) else Sim._level_name(k, sim.up.get(k, 0)))
		out.append({"key": "box%d" % b.id, "pos": b.pos + Vector3(0, 0.3, 0), "action": "take_box", "arg": b.id, "moving": Sim.MOVE.has(b.items.keys()[0]), "label": "Coger: " + ", ".join(what) + ("      [%s] que lo lleve el camión (%s)" % [Keys.label("alt"), Sim.euros(Sim.MOVERS)] if Sim.MOVE.has(b.items.keys()[0]) else ""), "time": 0.3})
	for i in Sim.PLOTS.size():
		var o := sim.plot_option(i)
		if o.label != "":
			out.append({"key": "plot%d" % i, "pos": Sim.PLOTS[i] + Vector3(0, lerpf(0.3, 1.0, sim.plots[i].growth), 0), "action": o.action, "arg": i, "label": o.label, "time": o.time})
	if not sim.shop.owned or sim.orchard() > 0:
		if sim.hands.lemons > 0:
			out.append({"key": "crate", "pos": Sim.CRATE + Vector3(0, 0.35, 0), "action": "drop_lemons", "arg": null, "label": "Dejar %d limones" % sim.hands.lemons, "time": 0.45})
		else:
			var fill: bool = sim.has_key and sim.lemons >= Sim.BOX_LEMONS
			out.append({"key": "crate", "pos": Sim.CRATE + Vector3(0, 0.35, 0), "action": "fill_box" if fill else "", "arg": null, "label": "De aquí van al almacén de la tienda" if sim.shop.owned else ("Llenar una caja (%d limones)" if fill else "Cajón: %d limones") % sim.lemons, "time": 1.4})
	for i: int in sim.up.flavor if not sim.shop.owned else 0:
		var h: Dictionary = sim.herbs[i]
		out.append({"key": "herb%d" % i, "pos": Sim.HERBS[i] + Vector3(0, 0.45, 0), "action": "herb" if h.growth >= 1.0 else "", "arg": i,
			"label": ("Recoger %s para la limonada" if h.growth >= 1.0 else "Creciendo: %s") % Sim.HERB_NAMES[i] + "      Queda sabor para %d" % h.stock, "time": 0.7})
	if sim.cellar.delivered >= Sim.SPECIAL_AFTER:
		out.append_array(_jar_things())
	if not sim.shop.owned:
		out.append({"key": "shelf", "pos": Sim.SHELF + Vector3(0, 1.0, 0), "action": "", "arg": null, "label": "Vasos: %d" % sim.cups, "time": 0.0})
	if not sim.shop.owned or sim.orchard() > 0:
		out.append({"key": "chest", "pos": Sim.CHEST + Vector3(0, 0.5, 0), "action": "ui_chest", "arg": null, "label": "Abrir el baúl del huerto", "time": 0.0})
	if sim.up.juicer == 0 and not sim.shop.owned:
		var press := {"key": "press", "pos": Garden.PRESS + Vector3(0, 0.25, 0), "action": "press", "arg": null, "label": ["Cortar limones", "Exprimir", "Exprimir otra vez"][_press], "time": 0.42}
		if sim.lemons < Sim.LEMONS_PER_GLASS:
			press.merge({"action": "", "label": "Faltan limones en el cajón"}, true)
		elif sim.cups < 1:
			press.merge({"action": "", "label": "No te quedan vasos"}, true)
		out.append(press)
	out.append_array(_store_things())
	var stand := {"key": "stand", "pos": Sim.STAND + Vector3(0, 0.95, 0.1), "action": "serve", "arg": null, "label": "Servir (%s)" % Sim.euros(sim.queue()[0].price) if not sim.queue().is_empty() else "", "time": 0.5}
	if sim.queue().is_empty():
		stand.merge({"action": "", "label": ""}, true)
	elif sim.glasses < 1:
		stand.merge({"action": "", "label": "No te queda limonada"}, true)
	if stand.label != "":
		out.append(stand)
		# También vale mirar directamente a quien está pidiendo.
		if sim._first_ready():
			var face := stand.duplicate()
			face.merge({"key": "client", "pos": sim.queue()[0].pos + Vector3(0, 1.35, 0)}, true)
			out.append(face)
	if not sim.jobs.is_empty() or sim.stats.served >= Sim.JOB_AFTER:
		var letters := sim.jobs.filter(func(j: Dictionary) -> bool: return not j.accepted).size()
		out.append({"key": "mail", "pos": Garden.MAILBOX + Vector3(0, 1.0, 0), "action": "ui_mail", "arg": null, "label": "Buzón: %s" % ("vacío" if letters == 0 else "1 carta" if letters == 1 else "%d cartas" % letters), "time": 0.0})
	if not sim.shop.owned:
		out.append({"key": "laptop", "pos": Garden.LAPTOP + Vector3(0, 0.15, 0), "action": "ui_net", "arg": null, "label": "Usar el portátil", "time": 0.0})
	elif sim.shop.placed.has("mv_portatil"):
		out.append({"key": "laptop", "pos": Store.AT + StoreView.OFFICE + Vector3(0.1, 1.05, 0), "action": "ui_net", "arg": null, "label": "Usar el portátil", "time": 0.0})
	for k: String in Sim.SHOPS:
		out.append({"key": "shop_" + k, "pos": Sim.shop_point(k, Vector3(0, 1.3, -1.0)), "action": "ui_shop", "arg": k, "label": "Comprar en %s" % Sim.SHOPS[k].name, "time": 0.0})
	if sim.flat and sim.home.has("pool"):
		out.append_array(_party_things())
	if sim.flat:
		out.append({"key": "home", "pos": Garden.PORCH + Vector3(0, 1.0, -0.3), "action": "enter", "arg": null, "label": "Entrar en tu casa", "time": 0.2})
	else:
		out.append({"key": "home", "pos": Garden.PORCH + Vector3(0, 1.0, -0.3), "action": "ui_home", "arg": null, "label": "Entrar en casa" if sim.is_night() else "Llamar a la puerta" if not sim.can_sleep() else "Llamar a la puerta (ya puedes terminar el día)", "time": 0.0})
	out.append_array(_shed_things())
	if sim.shed_open:
		out.append({"key": "store", "pos": Garden.STORE_AT, "action": "unstore_box" if sim.store > 0 else "", "arg": null, "label": "Coger una caja de limones (hay %d)" % sim.store if sim.store > 0 else "Aquí caben %d cajas de limones" % Sim.STORE_MAX, "time": 0.6})
		if not sim.rug_moved:
			out.append({"key": "rug", "pos": Garden.HATCH + Vector3(0, 0.1, 0), "action": "rug", "arg": null, "label": "Aquí debajo hay algo que zumba. Apartar la alfombra", "time": 0.9})
		elif not sim.hatch_open:
			out.append({"key": "hatch", "pos": Garden.HATCH + Vector3(0, 0.2, 0), "action": "hatch", "arg": null, "label": "Abrir la trampilla", "time": 0.8})
		else:
			out.append({"key": "down", "pos": Garden.HATCH + Vector3(0, 0.2, 0), "action": "down", "arg": null, "label": "Bajar al sótano", "time": 0.2})
	if sim.hatch_open:
		for i in Garden.TAPES.size():
			if not sim.cellar.tapes.has(i) and (i != 1 or sim.shed_open):
				out.append(_tape_thing(i, Garden.TAPES[i]))
	var r := sim.rival
	if r.on and sim.party == null:
		if not r.attack.is_empty():
			out.append({"key": "attack", "pos": Cellar.PLACES[r.attack.place].pos + Vector3(0, 1.3, 0), "action": "duel_start", "arg": "defensa", "label": "Defender %s: duelo de limonada" % Rival.ZONES[r.attack.place], "time": 0.3})
		if r.truce == 0 and not sim.is_night():
			var last := r.final_ready()
			out.append({"key": "rival", "pos": Garden.RIVAL + Vector3(0, 1.2, -0.45), "action": "" if r.challenged() else "duel_start", "arg": "final" if last else "reto",
				"label": "«Mañana más, si te atreves»" if r.challenged() else "Duelo final contra %s" % r.boss().name if last else "Retar a %s por %s" % [r.boss().name, Rival.ZONES[r.hold.find(r.hold.min())]], "time": 0.3})
	for o in sim.cellar.orders:
		if o.accepted and not o.has("runner"):
			var have: int = sim.hands.bags.get(o.plant, 0)
			var ready: bool = have >= o.qty
			var text := "Entregar (%s)" % Sim.euros(sim.cellar.pay_for(o))
			if not ready:
				text = "Quiere %d × %s. Llevas %d" % [o.qty, Cellar.PLANTS[o.plant].name, have]
			elif sim.cellar.cop_near(o.pos):
				text = "Policía cerca: espera, o perderás las bolsas"
			if o.pos != Cellar.PLACES[o.place].pos:
				ready = false
				text = "Está llegando"
			out.append({"key": "buyer%d" % o.id, "pos": o.pos + Vector3(0, 1.3, 0), "action": "deliver" if ready else "", "arg": o.id, "label": text, "time": 0.5})
	return out


# El local de enfrente: cartel de venta, o tienda, obrador y campo.
func _store_things() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var s := sim.shop
	var at := Store.AT
	if not s.owned:
		var why := "Primero necesitas tu casa" if not sim.flat else "Te faltan %s" % Sim.euros(Store.COST - sim.money) if sim.money < Store.COST else ""
		out.append({"key": "sale", "pos": at + Vector3(-2.6, 1.7, -1.0), "action": "ui_contract" if why == "" else "", "arg": null, "label": "Leer el contrato de compra (%s)" % Sim.euros(Store.COST) if why == "" else "Local en venta: %s. %s" % [Sim.euros(Store.COST), why], "time": 0.0})
		return out
	if player.position.distance_to(at + Vector3(0, 0, 13)) > 20.0:
		return out
	var h: Dictionary = s.hold
	out.append({"key": "till", "pos": at + Store.REGISTER + Vector3(0, 1.2, 0), "action": "ui_till", "arg": -1, "label": "Caja: carta, precios, mejoras y equipo", "time": 0.0})
	var c := s.first()
	if not c.is_empty():
		var ready: bool = h.get("k", "") == c.want
		out.append({"key": "client", "pos": c.pos + Vector3(0, 1.35, 0), "action": "store_serve" if ready else "", "arg": null, "label": "Dárselo (%s)" % Sim.euros(c.pay) if ready else "Quiere %s: cógelo de la nevera" % Store.PRODUCTS[c.want].short if s.have(c.want, sim) > 0 else "Quiere %s y no queda" % Store.PRODUCTS[c.want].short, "time": 0.3})
	for k: String in s.known:
		var n := s.have(k, sim)
		var it := {"key": "slot_" + k, "pos": at + Store.slot(k) + Vector3(0, 1.2, -0.2), "action": "store_glass" if n > 0 else "", "arg": k, "label": "Coger %s (hay %d)" % [Store.PRODUCTS[k].short, n] if n > 0 else "%s: no queda" % Store.PRODUCTS[k].name, "time": 0.2}
		if not h.is_empty():
			it.merge({"action": "store_shelf", "arg": null, "label": "Meter %d × %s en la nevera" % [h.n, Store.PRODUCTS[h.k].short]}, true)
		out.append(it)
	for i in s.machine_count():
		var mc: Dictionary = s.machines[i]
		var it := {"key": "machine%d" % i, "machine": i, "pos": at + Store.machine_at(i) + Vector3(0, 1.1, -0.2), "action": "ui_till", "arg": i, "label": "Elegir qué hace", "time": 0.0}
		if mc.tray > 0 and h.is_empty():
			it.merge({"action": "store_tray", "label": "Coger la bandeja: %d × %s      [%s] cambiar" % [mc.tray, Store.PRODUCTS[mc.was].short, Keys.label("alt")], "time": 0.4}, true)
		elif mc.product != "":
			it.label = "%s%s" % [Store.PRODUCTS[mc.product].name, ". Faltan limones" if s.lemons < Store.PRODUCTS[mc.product].lemons and mc.t <= 0.0 else ". Cambiar"]
		out.append(it)
	out.append({"key": "stock", "pos": at + Vector3(-5.0, 0.8, 9.2), "action": "", "arg": null, "label": "Almacén: %d de %d limones" % [s.lemons, s.storage()], "time": 0.0})
	out.append({"key": "field_crate", "pos": at + Store.CRATE + Vector3(0, 0.4, 0), "action": "store_drop" if sim.hands.lemons > 0 else "", "arg": null, "label": "Dejar %d limones" % sim.hands.lemons if sim.hands.lemons > 0 else "Almacén: %d de %d limones" % [s.lemons, s.storage()], "time": 0.45})
	for i in s.tree_count():
		if s.trees[i].ripe > 0:
			out.append({"key": "tree%d" % i, "pos": at + Store.tree_at(i) + Vector3(0, 1.1, 0), "action": "store_tree", "arg": i, "label": "Coger %d limones" % s.trees[i].ripe, "time": 0.7})
	return out


# Fiesta: gramola, barra, flores, barbacoa e invitados.
func _party_things() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var p := sim.party
	var music := Garden.MUSIC + Vector3(0, 1.0, 0)
	if p == null:
		var ready: bool = sim.hour() >= Party.FROM_HOUR and sim.party_day != sim.day
		out.append({"key": "party", "pos": music, "action": "party_start" if ready else "", "arg": null, "label": "Montar una fiesta (%s)" % Sim.euros(Party.COST) if ready else "Gramola. Por hoy ya basta de fiesta" if sim.party_day == sim.day else "Gramola. Las fiestas empiezan a las 17:00", "time": 0.8})
		return out
	out.append({"key": "party", "pos": music, "action": "party_music", "arg": null, "label": "Bajar la música" if p.loud else "Subir la música", "time": 0.2})
	for s: Array in [["limonada", Garden.BAR, "Coger limonada (quedan %d)" % sim.glasses], ["flor", Garden.FLOWERS, "Coger una flor del sótano"], ["hamburguesa", Garden.GRILL, "Coger una hamburguesa"]]:
		if s[0] != "hamburguesa" or sim.home.has("bbq"):
			out.append({"key": "take_" + s[0], "pos": s[1] + Vector3(0, 1.0, 0), "action": "party_take", "arg": s[0], "label": s[2], "time": 0.25})
	for g in p.guests:
		if g.want == "" or g.want == "musica":
			continue
		var right: bool = Cellar.PLANTS.has(p.hold) if g.want == "flor" else p.hold == g.want
		out.append({"key": "guest%d" % g.id, "pos": g.pos + Vector3(0, 1.3 + Garden.floor_at(g.pos), 0), "action": "party_give" if right else "", "arg": g.id, "label": "Dársela" if right else {"limonada": "Quiere limonada: está en la barra", "flor": "Quiere una flor: están en la mesa morada", "hamburguesa": "Quiere una hamburguesa: en la barbacoa"}[g.want], "time": 0.3})
	return out


func _tape_thing(i: int, at: Vector3) -> Dictionary:
	return {"key": "tape%d" % i, "pos": at + Vector3(0, 0.12, 0), "action": "tape", "arg": i, "label": "Coger una cinta vieja", "time": 0.4}


func _shed_things() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not sim.shed_open:
		var text := "Abrir el trastero" if sim.has_key else "Trastero del abuelo. Está cerrado... ¿Qué es ese zumbido?"
		out.append({"key": "shed", "pos": Garden.SHED_DOOR + Vector3(0, 1.1, 0), "action": "shed" if sim.has_key else "", "arg": null, "label": text, "time": 0.5})
	return out


# Con una caja en las manos solo se puede colocar o soltar.
func _box_things() -> Array[Dictionary]:
	var out := _shed_things()
	if sim.shop.owned:
		var mine: bool = sim.hands.box.has(Sim.LEMON_BOX) or Sim.MOVE.has(sim.hands.box.keys()[0])
		if mine:
			var lemon: bool = sim.hands.box.has(Sim.LEMON_BOX)
			for at: Vector3 in [Vector3(-5.4, 1.0, 9.75), Vector3(-5.4, 1.0, 11.75)] if lemon else [StoreView.OFFICE + Vector3(0, 1.0, 0)]:
				out.append({"key": "settle%.0f" % at.z, "pos": Store.AT + at, "action": "settle", "arg": null, "label": "Poner la caja en la estantería" if lemon else "Colocar aquí %s" % Sim.MOVE[sim.hands.box.keys()[0]], "time": 1.0})
	if sim.hands.box.has(Sim.LEMON_BOX) and not sim.shop.owned:
		out.append({"key": "to_crate", "pos": Sim.CRATE + Vector3(0, 0.35, 0), "action": "empty_box", "arg": null, "label": "Vaciar la caja en el cajón", "time": 1.2})
		if sim.shed_open:
			out.append({"key": "to_store", "pos": Garden.STORE_AT, "action": "store_box", "arg": null, "label": "Dejar la caja en la estantería (%d de %d)" % [sim.store, Sim.STORE_MAX], "time": 0.9})
	if not sim.box_for("shelf").is_empty():
		out.append({"key": "to_shelf", "pos": Sim.SHELF + Vector3(0, 1.0, 0), "action": "unpack", "arg": "shelf", "label": "Colocar en la estantería", "time": 1.4})
	if not sim.box_for("table").is_empty():
		var swap: bool = sim.box_for("table").has("juicer")
		out.append({"key": "to_table", "pos": Sim.STAND + Vector3(0, 0.9, 0), "action": "unpack", "arg": "table", "label": "Cambiar la exprimidora" if swap else "Montar en el puesto", "time": 1.6})
	if not sim.box_for("garden").is_empty():
		out.append({"key": "to_chest", "pos": Sim.CHEST + Vector3(0, 0.5, 0), "action": "unpack", "arg": "garden", "label": "Guardarlo en el baúl del huerto", "time": 1.2})
	return out


# Jarra especial: con bolsas encima se rellena; si no, se esconde o se saca.
func _jar_things() -> Array[Dictionary]:
	var j := sim.special
	var item := {"key": "jar", "pos": Garden.jar_at(sim) + Vector3(0, 1.0, 0), "action": "", "arg": null, "label": "Limonada especial: trae aquí una bolsa del sótano", "time": 0.6}
	var fits: Array = sim.hands.bags.keys().filter(func(k: String) -> bool: return j.left == 0 or j.plant == k)
	if j.left > 0:
		item.merge({"action": "special_toggle", "label": "%s la jarra de %s (quedan %d)" % ["Esconder" if j.on else "Sacar", Cellar.PLANTS[j.plant].name, j.left]}, true)
		if not fits.is_empty():
			item.label += "      [%s] echar otra bolsa" % Keys.label("alt")
	elif fits.size() == 1:
		item.merge({"action": "special_load", "arg": fits[0], "label": "Hacer limonada de %s (+%s por vaso)" % [Cellar.PLANTS[fits[0]].name, Sim.euros(sim.special_extra(fits[0]))]}, true)
	elif fits.size() > 1:
		item.merge({"action": "ui_jar", "label": "Hacer limonada especial", "time": 0.0}, true)
	return [item] as Array[Dictionary]


func _home_things() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var bed := false
	for f: Dictionary in sim.furni:
		if not f.on:
			continue
		var d: Dictionary = Sim.HOME[f.k]
		var tall: float = {"rug": 0.05, "coffee": 0.35, "bed": 0.5, "lamp": 1.2, "books": 1.2, "fridge": 1.1, "arcade": 1.2}.get(f.k, 0.7)
		var it := {"key": "f%d" % f.id, "furni": f.id, "pos": HomeView.AT + Vector3(f.x, f.y + (0.0 if d.has("wall") else tall), f.z), "action": "", "arg": null, "label": d.name, "time": 0.0}
		match f.k:
			"bed":
				bed = true
				it.merge(_bed_offer(), true)
			"arcade": it.merge({"action": "ui_arcade", "label": "Jugar a la recreativa"}, true)
			"billiard": it.merge({"action": "ui_pool", "arg": f.id, "label": "Jugar al billar"}, true)
			"desk": it.merge({"action": "ui_net", "label": "Usar el portátil"}, true)
			"lamp", "tv", "neon", "fish": it.merge({"action": "light", "arg": f.id, "label": ("Apagar: " if f.lit else "Encender: ") + d.name}, true)
		it.label += "      [%s] mover" % Keys.label("alt")
		out.append(it)
	if not bed:
		var it := {"key": "bed", "pos": HomeView.AT + HomeView.MATTRESS + Vector3(0, 0.2, 0), "arg": null, "time": 0.5}
		it.merge(_bed_offer())
		out.append(it)
	out.append({"key": "leave", "pos": HomeView.AT + HomeView.EXIT, "action": "leave", "arg": null, "label": "Salir", "time": 0.2})
	return out


func _bed_offer() -> Dictionary:
	return {"action": "ui_bed" if sim.can_sleep() else "", "label": "Dormir y terminar el día" if sim.can_sleep() else "Puedes acostarte a partir de las 18:00", "time": 0.5}


# ------------------------------------------------------- Colocar muebles ---

func _start_placing(id: int) -> void:
	var f := sim._piece(id)
	if f.is_empty():
		return
	_placing = f.duplicate()
	home_view.ghost_id = id
	_job = {}
	_released = false


func _stop_placing() -> void:
	_placing = {}
	home_view.ghost_id = -1
	home_view.hide_ghost()
	_released = false
	ui.prompt("")


# El mueble va donde miras. Los de pared se pegan a la pared que tienes delante.
func _place_furniture() -> void:
	var d: Dictionary = Sim.HOME[_placing.k]
	var eye := camera.global_position - HomeView.AT
	var look := -camera.global_basis.z
	if d.has("wall"):
		var best := INF
		for w: Array in [[Vector3(0, 0, -Sim.ROOM.y / 2), 0.0], [Vector3(0, 0, Sim.ROOM.y / 2), PI], [Vector3(-Sim.ROOM.x / 2, 0, 0), PI / 2], [Vector3(Sim.ROOM.x / 2, 0, 0), -PI / 2]]:
			var n := Vector3(0, 0, 1).rotated(Vector3.UP, w[1])
			var into := look.dot(n)
			if into < -0.001:
				var far: float = (w[0] - eye).dot(n) / into
				if far < best:
					best = far
					var p: Vector3 = eye + look * far + n * 0.05
					_placing.merge({"x": p.x, "y": clampf(p.y, 0.5, 2.35), "z": p.z, "r": w[1]}, true)
	else:
		# Hasta cuatro metros: si miras alto, se queda a esa distancia.
		var far := minf(4.0, eye.y / maxf(0.05, -look.y)) if look.y < 0.0 else 4.0
		var p := eye + look * far
		var flat := Vector2(look.x, look.z).normalized() * clampf(Vector2(p.x - eye.x, p.z - eye.z).length(), 0.9, 4.0)
		var lim := Sim.ROOM / 2
		_placing.x = snappedf(clampf(eye.x + flat.x, -lim.x, lim.x), 0.05)
		_placing.z = snappedf(clampf(eye.z + flat.y, -lim.y, lim.y), 0.05)
		_placing.y = 0.0
		_hug_walls(d)
	var ok := sim.fits(_placing.k, Vector2(_placing.x, _placing.z), _placing.r, _placing.id)
	home_view.show_ghost(_placing, ok)
	ui.prompt("%s      [R] girar      [%s] guardar" % ["Colocar: " + d.name if ok else "Aquí no cabe", Keys.label("alt")], "use" if ok else "")
	if not Input.is_action_pressed("use"):
		_released = true
	if Input.is_action_just_pressed("alt"):
		sim.act("store", _placing.id)
		ui.toast("Guardado: %s. Lo tienes en el portátil, en Mi casa" % d.name)
		_stop_placing()
	elif ok and _released and Input.is_action_just_pressed("use"):
		_act("place", [_placing.id, float(_placing.x), float(_placing.y), float(_placing.z), float(_placing.r)])
		sounds.play("caja")
		_stop_placing()


# Si sobresale un poco por la pared, se arrima él solo.
func _hug_walls(d: Dictionary) -> void:
	var push := Vector2.ZERO
	for c in Sim._corners(Vector2(_placing.x, _placing.z), d.size, _placing.r):
		var lim := Sim.ROOM / 2 - Vector2(0.03, 0.03)
		for a in 2:
			if c[a] > lim[a]: push[a] = minf(push[a], lim[a] - c[a])
			elif c[a] < -lim[a]: push[a] = maxf(push[a], -lim[a] - c[a])
	_placing.x += push.x
	_placing.z += push.y


func _cellar_things() -> Array[Dictionary]:
	var c := sim.cellar
	var out: Array[Dictionary] = []
	for i in c.pot_count():
		var o := c.pot_option(i, c.pots[i].want)
		var arg: Variant = [i, c.pots[i].want] if o.action == "pot_plant" else i
		var text: String = o.label
		if c.pots[i].plant == "" and c.pots[i].want == "":
			o = {"action": "ui_pot", "label": "", "time": 0.0}
			text = "Elegir qué plantar"
		elif c.pots[i].plant == "" or c.up.helper > 0:
			text += "      [%s] elegir planta" % Keys.label("alt")
		out.append({"key": "pot%d" % i, "pot": i, "pos": CellarView.AT + CellarView.POTS[i] + Vector3(0, 0.6, 0), "action": o.action, "arg": arg, "label": text, "time": o.time})
	if c.leaf_total(pack_pick, sim) < 1:
		pack_pick = c.pack_choice(sim.hands.leaves)
	cellar_view.packing = pack_pick
	var leaves := 0
	for k: String in _packable():
		leaves += c.leaf_total(k, sim)
	var pack := {"key": "pack", "pos": CellarView.AT + CellarView.PACK + Vector3(0, 0.95, 0), "action": "ui_pack", "arg": null, "label": "Embolsar      Flores: %d   Bolsitas: %d" % [leaves, c.bags_empty], "time": 0.0}
	if leaves < 1:
		pack.merge({"action": "", "label": "Necesitas hojas para embolsar"}, true)
	elif c.bags_empty < 1:
		pack.merge({"action": "", "label": "No te quedan bolsitas vacías"}, true)
	out.append(pack)
	if not c.tapes.has(4):
		out.append(_tape_thing(4, CellarView.AT + CellarView.TAPE))
	if not c.safe_open and not c.tapes.is_empty():
		var all: bool = c.tapes.size() == Cellar.TAPES.size()
		out.append({"key": "safe", "pos": CellarView.AT + CellarView.SAFE, "action": "safe" if all else "", "arg": null, "label": "Abrir la caja fuerte" if all else "Una caja fuerte. Tienes %d de 5 números" % c.tapes.size(), "time": 1.5})
	if c.up.washer > 0:
		var on: bool = c.wash.amount > 0
		out.append({"key": "washer", "pos": CellarView.AT + CellarView.WASHERS[c.up.washer / 2] + Vector3(0, 0.8, 0), "action": "ui_wash", "arg": null, "label": "Meter dinero sucio" + ("      Dentro: %s" % Sim.euros(c.wash.amount) if on else ""), "time": 0.0})
	for m: Array in [["packer", CellarView.PACKER + Vector3(0, 0.7, 0), "la embolsadora"]]:
		if c.up[m[0]] > 0:
			out.append({"key": m[0], "pos": CellarView.AT + m[1], "action": "machine", "arg": m[0], "label": ("Apagar " if c.machines[m[0]] else "Encender ") + m[2], "time": 0.2})
	if c.has_arm():
		out.append({"key": "arm", "pos": CellarView.AT + CellarView.ARM_HOME + Vector3(0, -0.45, 0), "action": "machine", "arg": "arm", "label": ("Parar" if c.machines.arm else "Poner en marcha") + " el brazo del techo", "time": 0.2})
	# Estantería de bolsas: coges solo lo que pide cada pedido.
	for k: String in Cellar.PLANTS:
		if c.bags.get(k, 0) > 0:
			# Si hay un pedido, coges de una vez las que faltan.
			var need := c.bags_needed(k, sim)
			var text := "Coger %s (hay %d)" % [Cellar.PLANTS[k].name, c.bags[k]]
			if need > 0:
				text = "Coger %d × %s para el pedido (hay %d)" % [mini(need, c.bags[k]), Cellar.PLANTS[k].name, c.bags[k]]
			out.append({"key": "bag_" + k, "pos": CellarView.AT + CellarView.slot(CellarView.BAG_RACK, k) + Vector3(0, 0.06, 0), "action": "take_bag", "arg": [k, maxi(1, need)], "label": text, "time": 0.25})
	if not sim.hands.bags.is_empty():
		out.append({"key": "store", "pos": CellarView.AT + CellarView.BAG_RACK + Vector3(0, 0.40, 0), "action": "store_bags", "arg": null, "label": "Guardar las bolsas que llevas", "time": 0.4})
	if not sim.hands.leaves.is_empty():
		out.append({"key": "store_leaves", "pos": CellarView.AT + CellarView.LEAF_RACK + Vector3(0, 0.95, 0), "action": "store_leaves", "arg": null, "label": "Guardar las hojas que llevas", "time": 0.5})
	for k: String in Cellar.PLANTS:
		if c.leaves.get(k, 0) > 0 and sim.hands.leaves.is_empty():
			out.append({"key": "leaf_" + k, "pos": CellarView.AT + CellarView.slot(CellarView.LEAF_RACK, k) + Vector3(0, 0.06, 0), "action": "", "arg": null, "label": "Hojas de %s: %d" % [Cellar.PLANTS[k].name, c.leaves[k]], "time": 0.0})
	out.append({"key": "book", "pos": CellarView.AT + CellarView.BOOK + Vector3(0, 1.05, 0), "action": "ui_book", "arg": null, "label": "Leer el libro del abuelo", "time": 0.0})
	out.append({"key": "cross", "pos": CellarView.AT + CellarView.CROSS + Vector3(0, 1.05, 0), "action": "ui_terminal", "arg": TerminalUI.CROSS, "label": "Cruzar plantas", "time": 0.0})
	out.append({"key": "desk", "pos": CellarView.AT + CellarView.DESK + Vector3(0, 1.15, 0), "action": "ui_terminal", "arg": "Pedidos", "label": "Usar el ordenador viejo", "time": 0.0})
	out.append({"key": "up", "pos": CellarView.AT + CellarView.LADDER + Vector3(0, 1.4, -0.4), "action": "up", "arg": null, "label": "Subir", "time": 0.2})
	return out


func looked_at() -> Dictionary:
	var best := {}
	var best_score := 0.86
	var eye := camera.global_position
	var fwd := -camera.global_basis.z
	for t in _things():
		var to: Vector3 = t.pos - eye
		if Vector2(to.x, to.z).length() > REACH:
			continue
		var score := fwd.dot(to.normalized())
		if score > best_score:
			best_score = score
			best = t
	return best


# Una pulsación, una acción: hay que soltar la tecla para repetir.
func _interact(dt: float) -> void:
	if not _placing.is_empty():
		if where != "home":
			_stop_placing()
		elif not ui.busy():
			_place_furniture()
			return
		else:
			home_view.hide_ghost()
	if ui.busy():
		_job = {}
		ui.prompt("")
		return
	var down := Input.is_action_pressed("use")
	if not down:
		_released = true
	if not _job.is_empty():
		_work(dt)
		if _job.is_empty():
			ui.prompt("")
		else:
			ui.work(WORK.get(_job.thing.action, _job.thing.label), _job.t / _job.time)
		return
	var t := looked_at()
	if t.get("key", "") != "press":
		_press = 0
	if Input.is_action_just_pressed("alt"):
		_alt(t)
	if t.is_empty():
		ui.prompt("Soltar la caja" if not sim.hands.box.is_empty() else "", "alt")
		return
	ui.prompt(t.label, "use" if t.action != "" else "")
	if t.action == "" or not down or not _released:
		return
	_released = false
	if t.time <= 0.0:
		_finish(t)
		return
	var anim: String = t.action
	if anim == "press":
		anim = "cut" if _press == 0 else "press"
	_job = {"thing": t, "t": 0.0, "time": t.time, "anim": anim}
	var noise: String = {"cut": "cortar", "press": "exprimir", "water": "regar", "pot_water": "regar", "spray": "spray", "unpack": "abrir_caja", "settle": "abrir_caja", "chop": "cortar"}.get(anim, "")
	if noise != "":
		sounds.play(noise)


func _work(dt: float) -> void:
	_job.t += dt
	var t: Dictionary = _job.thing
	var away := Vector2(t.pos.x - player.position.x, t.pos.z - player.position.z).length()
	if away > REACH + 1.2:
		_job = {}
	elif _job.t >= _job.time:
		_job = {}
		_finish(t)


func _finish(t: Dictionary) -> void:
	match t.action:
		"press":
			_press += 1
			if _press >= 3:
				_press = 0
				_act("press", null)
		"ui_net", "ui_shop":
			_open(func() -> void: ui.open_shop("net" if t.action == "ui_net" else t.arg))
		"ui_terminal":
			_open(func() -> void: ui.open_terminal(t.arg))
		"ui_home":
			garden.talking = not sim.is_night()
			sounds.play("puerta")
			_open(ui.open_dad)
		"ui_mail":
			_open(func() -> void:
				ui.open_shop("net")
				ui.show_tab(GameUI.MAIL_TAB))
		"ui_book": _open(ui.open_book)
		"ui_arcade": _open(func() -> void:
			ui.arcade.records = {"maze": sim.stats.get("r_maze", 0), "rocks": sim.stats.get("r_rocks", 0), "bricks": sim.stats.get("r_bricks", 0), "pong": sim.stats.get("r_pong", 0)}
			ui.arcade.open())
		"ui_pool": _play_pool(t.arg)
		"ui_contract": _open(ui.open_contract)
		"ui_chest": _open(ui.chest.open)
		"ui_till": _open(func() -> void: ui.till.open(t.arg))
		"ui_pack": _sit_at_table()
		"ui_wash": _open(ui.open_wash)
		"ui_pot": _pick_pot(t.pot)
		"ui_jar":
			_open(func() -> void: ui.open_pick("¿De qué hacemos la jarra?", sim.hands.bags.keys().map(func(k: String) -> Array: return [k, "+%s por vaso" % Sim.euros(sim.special_extra(k)), true]), func(k: String) -> void: _act("special_load", k)))
		"ui_bed": _act("sleep", "home")
		"down": _travel("cellar")
		"enter": _travel("home")
		"up", "leave": _travel("")
		_:
			_act(t.action, t.arg)


func _open(screen: Callable) -> void:
	screen.call()
	ui.prompt("")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# Plantas con hojas para embolsar, en la estantería o encima.
func _packable() -> Array:
	return Cellar.PLANTS.keys().filter(func(k: String) -> bool: return sim.cellar.leaf_total(k, sim) > 0)


## Peligro (0 a 1) en el sitio del comprador más cercano, o -1 si no hay nada que vigilar.
func _phone_signal() -> float:
	var c := sim.cellar
	if c.up.phone == 0 or not sim.hatch_open:
		return -1.0
	if sim.special.on:
		return c.danger(sim.stall())
	var best := -1.0
	var near := INF
	for o in c.orders:
		if o.has("runner"):
			continue
		var spot: Vector3 = Cellar.PLACES[o.place].pos
		if o.accepted and spot.distance_to(player.position) < near:
			near = spot.distance_to(player.position)
			best = c.danger(spot)
	return best


func _alt(t: Dictionary) -> void:
	if not sim.hands.box.is_empty() and inside:
		ui.toast("Suelta la caja fuera")
	elif not sim.hands.box.is_empty():
		var at := player.position - player.basis.z * 0.9
		_act("drop_box", Vector3(at.x, 0, at.z))
	elif t.get("moving", false):
		_act("movers", null)
	elif t.has("furni"):
		_start_placing(t.furni)
	elif t.has("machine"):
		_open(func() -> void: ui.till.open(t.machine))
	elif t.has("pot"):
		_pick_pot(t.pot)
	elif t.get("key", "") == "jar" and sim.special.left > 0 and sim.hands.bags.has(sim.special.plant):
		_act("special_load", sim.special.plant)


# Menú para decidir qué va en cada maceta. Si está vacía y hay semilla, se planta ya.
func _pick_pot(i: int) -> void:
	var c := sim.cellar
	var list := []
	for k: String in Cellar.PLANTS:
		var n: int = c.seeds.get(k, 0)
		if n > 0 or c.known.has(k) or c.seed_for_sale(k):
			list.append([k, "%d semillas" % n if n != 1 else "1 semilla", true])
	_open(func() -> void: ui.open_pick("¿Qué va en esta maceta?", list, func(k: String) -> void:
		if c.pots[i].plant == "" and c.seeds.get(k, 0) > 0:
			_act("pot_plant", [i, k])
		else:
			_act("pot_want", [i, k])
			ui.toast("Aquí irá: %s" % Cellar.PLANTS[k].name + ("" if c.up.helper > 0 or c.pots[i].plant != "" else ". Te falta la semilla"))))


# La patada se puede dar siempre y en cualquier sitio. Si hay alguien delante, cae.
func _kick(dt: float) -> void:
	hands.squirting = false
	if ui.busy():
		return
	if sim.wear.hand == "pistola_agua" and sim.hands.box.is_empty():
		_squirt(dt)
		return
	if inside:
		return
	var warned := sim.thief_caught_red_handed() and _in_front(sim.thief.pos, 4.5)
	# Con el ladrón delante también vale la tecla de usar.
	var pressed := Input.is_action_just_pressed("kick") or (warned and Input.is_action_just_pressed("use"))
	if pressed and not hands.kicking() and sim.hands.box.is_empty():
		hands.kick()
		_kick_hit = false
		_job = {}
		_released = false
	if hands.kicking() and not _kick_hit:
		if sim.shoo_possible() and _in_front(sim.thief.pos, 2.9):
			_kick_hit = true
			_act("shoo", null)
		else:
			for c in sim.customers:
				if c.state not in ["down", "take"] and _in_front(c.pos, 2.1):
					_kick_hit = true
					_act("kick", c.id)
					break
	if warned:
		ui.prompt("¡Dale una patada!", "kick")


# Pistola de agua: mientras aprietas, moja lo que tengas delante.
func _squirt(dt: float) -> void:
	if not Input.is_action_pressed("kick"):
		return
	hands.squirting = true
	_splash_t -= dt
	if _splash_t > 0.0:
		return
	_splash_t = 0.25
	sounds.play("spray", 0.8)
	if where == "cellar":
		for i in sim.cellar.pot_count():
			if sim.cellar.pots[i].plant != "" and _in_front(CellarView.AT + CellarView.POTS[i], 4.5):
				sim.act("splash", ["pot", i])
	elif where == "":
		if sim.shoo_possible() and _in_front(sim.thief.pos, 5.0):
			_act("shoo", null)
			return
		for i in Sim.PLOTS.size():
			if sim.plots[i].planted and _in_front(Sim.PLOTS[i], 5.0):
				sim.act("splash", ["plot", i])
		for c in sim.customers:
			if _in_front(c.pos, 5.0):
				sim.act("splash", ["client", c.id])


func _in_front(pos: Vector3, reach: float) -> bool:
	var to := pos - player.position
	to.y = 0.0
	return to.length() < reach and (to.length() < 0.9 or (-player.basis.z).dot(to.normalized()) > 0.5)


## En multijugador, un amigo enviaría esta acción al anfitrión en vez de
## aplicarla en su ordenador.
func _act(action: String, arg: Variant) -> void:
	if action == "ui_contract":
		_open(ui.open_contract)
		return
	if action == "ui_place":  # desde el portátil: sacar un mueble guardado
		var waiting := sim.stored(arg)
		if where != "home":
			ui.toast("Entra en tu casa para colocarlo")
		elif not waiting.is_empty():
			_resume()
			_start_placing(waiting[0].id)
		return
	var problem := sim.act(action, arg)
	if problem != "":
		ui.toast(problem, Color("ffd0c4"))
		sounds.play("no")


func _on_event(kind: String, data: Dictionary) -> void:
	if kind not in ["water", "spray"]:  # ya sonaron al empezar la acción
		sounds.play_event(kind)
	var good := Color("cdf2b8")
	var bad := Color("ffb8a8")
	var secret := Color("e3d0ff")
	match kind:
		"start":
			ui.toast("Tus padres te han dejado %s" % Sim.euros(sim.money), good)
			_save()
		"rescue": ui.toast("Mamá te ha comprado un limonero. «No se lo digas a tu padre»", good)
		"family":
			garden.talking = true
			ui.refresh_dad()
			ui.toast("Tienes la llave del trastero" if data.step == 1 else "Tu fama sube un punto", good)
			_save()
		"door": ui.toast("Aquí caben muchas cajas de limones... ¿De dónde sale esa luz morada?", secret, 6.0)
		"rug": ui.toast("¡Una trampilla!", secret)
		"happening":
			sounds.play("mensaje")
			ui.toast({"calor": "¡Ola de calor! Viene mucha más gente", "turistas": "¡Un autobús de turistas! Se acercan 6 clientes y pagan lo que sea", "vip": "Viene alguien muerto de sed: paga cuatro veces más", "lluvia": "Empieza a llover: menos clientes, pero el huerto se riega solo"}[data.kind], Color("ffe9a8"), 6.0)
		"furnish":
			ui.toast("Comprado: %s. Pulsa Colocar para ponerlo donde quieras" % data.name if Sim.HOME[data.item].place == "in" else "Ya lo tienes: %s" % data.name, good, 5.0)
			if data.all:
				ui.open_finished()
			_save()
		"flat":
			ui.open_flat(data.day)
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			_save()
		"served":
			ui.money_pop(data.amount + data.clean)
		"sold": ui.money_pop(data.amount)
		"lost": sounds.play("enfado_" + Person.voice(Person.of(data.look)))
		"thief": ui.toast("Alguien está cogiendo limones del huerto...", bad)
		"stolen": ui.toast("¡Te han robado %d limones!" % data.n, bad)
		"kicked":
			sounds.play("ay_" + Person.voice(Person.of(data.look)))
			sounds.play("caer", 1.1)
			if data.n > 0:
				ui.toast("Recuperas %d limones" % data.n, good)
			elif data.has("innocent"):
				ui.toast("¡Ese no había hecho nada! Pierdes fama", bad)
		"bought":
			ui.toast("El camión está de camino" if data.where == "net" else "Llévate la caja a casa", good)
			_save()
		"unpacked":
			ui.toast("Colocado: %s" % data.text, good)
			_save()
		"hired": ui.toast("%s empieza a trabajar" % data.name, good)
		"night": ui.toast("Se hace de noche: ya no vendrán clientes. Entra en casa para terminar el día", Color("c9d6ff"), 6.0)
		"day_end":
			ui.open_report(data)
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			_save()
		"hatch":
			ui.toast("Una escalera que baja a oscuras...", secret)
			_save()
		"order": ui.toast("%s quiere %s" % [data.who, data.text] if data.get("who", "") != "" else "Mensaje nuevo: quieren %s" % data.text, secret)
		"story":
			ui.open_story(data)
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			_save()
		"harvest":
			if data.get("grade", -1) == 2:
				ui.toast("¡Planta perfecta!", Color("fff0a8"), 2.0)
		"packet":
			ui.open_packet(data.cards)
			_save()
		"washed":
			ui.toast("Blanqueo terminado: %s en tu cuenta" % Sim.euros(data.amount), good, 5.0)
			_save()
		"trained":
			ui.toast("%s: ahora nivel %d" % [data.who, data.level], good)
			_save()
		"party": ui.toast("¡Empieza la fiesta! Mira qué pide cada uno y llévaselo", good, 7.0)
		"rival": _after = func() -> void: ui.open_rival(data)  # cuando cierres el resumen del día
		"settled":
			if data.left > 0:
				ui.toast("Colocado: %s. Quedan %d cajas" % [data.name, data.left], good)
			sounds.play("caja")
		"move_done":
			ui.open_moved()
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			_save()
		"chop":
			garden.fell(data.plot)
			sounds.play("patada", 0.7)
		"dig": ui.toast("Parcela montada", good)
		"orchard_gone": ui.toast("Ya no queda huerto en casa. Tus jardineros se van al campo de la tienda", good, 7.0)
		"store_open":
			ui.open_store()
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			_save()
		"store_recipe": ui.toast("Receta nueva: %s" % data.name, good, 5.0)
		"store_up": ui.toast("Comprado: %s" % data.name, good)
		"record": ui.toast("¡Récord nuevo en la recreativa! %d puntos" % data.score if data.game != "pool_solo" else "Tu mejor partida de billar: %d tiros" % data.score, good, 5.0)
		"surplus": ui.toast("No caben más limones: tus jardineros venden las cajas que sobran", good, 7.0)
		"rival_plan": ui.toast("Los Agrios irán hoy a por %s" % data.name, bad, 8.0)
		"rival_attack": ui.toast("¡Los Agrios están en %s! %s" % [data.name, data.place], bad, 10.0)
		"rival_took": ui.toast("Nadie ha defendido %s: -18 %%" % data.name, bad, 7.0)
		"zone_lost": ui.toast("En %s ya no te compra nadie. Recupérala" % data.name, bad, 8.0)
		"zone_gift": ui.toast("Limonada gratis en %s: +12 %%" % data.name, good)
		"duel":
			_open(func() -> void: ui.duel.start())
		"duel_add", "duel_mine", "duel_spill", "duel_theirs": ui.duel.note(kind, data)
		"duel_end":
			sounds.play("logro" if data.win else "no")
			ui.open_duel(data)
			_save()
		"party_noise": ui.toast("¡Los vecinos han llamado a la policía! Baja la música", bad, 7.0)
		"party_safe": ui.toast("Ha pasado de largo. Ya puedes subirla otra vez", good, 5.0)
		"party_fined": ui.toast("Multa por ruido: %s" % Sim.euros(data.fine), bad, 6.0)
		"party_end":
			ui.open_party(data)
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			_save()
		"ran": ui.toast("Tu repartidor trae %s" % Sim.euros(data.amount), secret, 2.5)
		"letter": ui.toast("Tienes carta de %s" % data.who, good, 5.0)
		"job_done":
			ui.toast("%s ha venido a recoger su encargo: + %s" % [data.who, Sim.euros(data.amount)], good, 6.0)
			_save()
		"job_late": ui.toast("No has llegado a tiempo con el encargo de %s. Pierdes fama" % data.who, bad, 6.0)
		"tape":
			ui.open_tape(data.i, data.found)
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			_save()
		"safe":
			ui.open_safe()
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			_save()
		"packed_many": ui.toast("%d × %s. %s%s" % [data.n, data.name, "Las llevas encima" if data.held else "A la estantería", ". ¡Sin fallos! Te ahorras %d bolsitas" % data.saved if data.saved > 1 else ". ¡Sin fallos! Te ahorras una bolsita" if data.saved == 1 else ""], good, 4.0)
		"no_bags": ui.toast("Se han acabado las bolsitas vacías: no se puede embolsar más", bad, 6.0)
		"special_out": ui.toast("Se ha acabado la limonada especial", secret)
		"busted": ui.toast("¡La policía ha visto la jarra especial! Multa de %s" % Sim.euros(data.fine), bad, 7.0)
		"accepted": ui.toast("Va a venir a buscarlo. Sitio: %s" % data.name, secret, 5.0)
		"arrived": ui.toast("Ya te esperan. Sitio: %s" % data.name, Color("d9b8ff"), 9.0)
		"delivered":
			ui.toast("+ %s en dinero sucio" % Sim.euros(data.amount), secret)
			_save()
		"order_failed": ui.toast("Se han cansado de esperar: %s" % data.name, bad)
		"cop": ui.toast("¡Viene la policía! Esconde la jarra especial" if sim.special.on else "Pasa un policía por la calle", bad if sim.special.on else Color("bcd6ff"), 6.0 if sim.special.on else 3.0)
		"caught": ui.toast("¡Te han pillado! Multa de %s y pierdes las bolsas" % Sim.euros(data.fine), bad)
		"crossed": ui.toast("Cruce hecho: 2 de %s" % data.name, secret)
		"discovered":
			ui.toast("¡Planta nueva! %s: %s" % [data.name, data.fx], Color("fff0a8"))
			_save()
		"market":
			if data.get("phone", false):
				ui.toast("Ya tienes móvil. Ábrelo con la tecla %s" % Keys.label("phone"), good, 8.0)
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
	var keys := {}
	if c.load("user://ajustes.cfg") == OK:
		ui.sensitivity = clampf(float(c.get_value("juego", "raton", 0.5)), 0.0, 1.0)
		sounds.volume = clampf(float(c.get_value("juego", "volumen", 0.7)), 0.0, 1.0)
		sounds.music = clampf(float(c.get_value("juego", "musica", 0.5)), 0.0, 1.0)
		screen.read(c)
		for a: String in Keys.DEFAULTS:
			var k: Variant = c.get_value("teclas", a, Keys.DEFAULTS[a])
			if k is int and k > 0:
				keys[a] = k
	Keys.setup(keys)


func _save_settings() -> void:
	var c := ConfigFile.new()
	c.set_value("juego", "raton", ui.sensitivity)
	c.set_value("juego", "volumen", sounds.volume)
	c.set_value("juego", "musica", sounds.music)
	screen.write(c)
	for a: String in Keys.bound:
		c.set_value("teclas", a, Keys.bound[a])
	c.save("user://ajustes.cfg")
	screen.apply()
	camera.fov = screen.fov


func _trial_start() -> void:
	sim.act("start", null)
	sim.merge_trial()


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
