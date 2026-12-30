extends SceneTree
## Juega de verdad con teclado y ratón simulados y guarda capturas.
## xvfb-run godot --path . --fixed-fps 60 --script tests/play.gd -- <carpeta>
var main: Node
var out := ""
var fails := 0

func check(ok: bool, what: String) -> void:
	print("ok    " if ok else "FALLA ", what)
	if not ok: fails += 1

func frames(n: int) -> void:
	for i in n: await process_frame

func key(k: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k; e.keycode = k; e.pressed = down
	Input.parse_input_event(e)

func hold(k: Key, seconds: float) -> void:
	key(k, true)
	await create_timer(seconds).timeout
	key(k, false)
	await frames(3)

func stand_at(pos: Vector3, target: Vector3) -> void:
	main.player.position = pos
	main.player.velocity = Vector3.ZERO
	var to: Vector3 = target - (pos + Vector3(0, 1.62, 0))
	main.player.rotation.y = atan2(-to.x, -to.z)
	main.camera.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	await frames(3)

func shot(n: String) -> void:
	# Solo se dibuja para las capturas: ahorra mucho sin tarjeta gráfica.
	# Necesita --fixed-fps; quitar si el juego usa partículas de GPU.
	RenderingServer.render_loop_enabled = true
	await frames(5)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/" + n + ".png")
	RenderingServer.render_loop_enabled = false

func click(b: Button) -> void:
	var p := b.get_global_rect().get_center() * root.get_final_transform().affine_inverse().inverse()
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT; e.pressed = down
		e.position = p; e.global_position = p
		Input.parse_input_event(e)
		await frames(2)

func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	_run()

func _run() -> void:
	await process_frame
	main = load("res://main.tscn").instantiate()
	main.save_path = "user://prueba.save"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(main.save_path))
	root.add_child(main)
	await frames(10)
	var s: Sim = main.sim
	await shot("1_inicio")
	# El ratón tiene que girar la cámara aunque haya marcadores en pantalla.
	var yaw: float = main.player.rotation.y
	var pitch: float = main.camera.rotation.x
	var mm := InputEventMouseMotion.new()
	mm.position = root.get_visible_rect().size / 2
	mm.global_position = mm.position
	mm.relative = Vector2(120, 60)
	Input.parse_input_event(mm)
	await frames(3)
	check(main.player.rotation.y < yaw - 0.05 and main.camera.rotation.x < pitch - 0.03, "el ratón gira la cámara")
	main.player.rotation.y = 0.0
	main.camera.rotation.x = 0.0
	var z: float = main.player.position.z
	await hold(KEY_W, 0.5)
	check(main.player.position.z < z - 1.0, "W avanza")
	main.player.position = Vector3(3, 0, 4.5); main.player.rotation.y = PI
	await hold(KEY_W, 1.2)
	check(main.player.position.z < 7.0, "el puesto no se atraviesa")
	var p0 := Sim.PLOTS[0]
	await stand_at(p0 + Vector3(0, 0, 2), p0 + Vector3(0, 0.9, 0))
	await hold(KEY_E, 1.5)
	check(s.stats.watered == 1, "regar manteniendo E")
	var p1 := Sim.PLOTS[1]
	await stand_at(p1 + Vector3(0, 0, 2), p1 + Vector3(0, 0.9, 0))
	await hold(KEY_E, 1.0)
	check(s.plots[1].planted, "plantar")
	for i in 400: s.tick(0.1)
	await stand_at(p0 + Vector3(0, 0, 2), p0 + Vector3(0, 0.9, 0))
	await hold(KEY_E, 0.6)
	check(s.lemons >= 1, "recoger")
	s.lemons = 8
	await stand_at(Garden.PRESS + Vector3(0, 0, 1.4), Garden.PRESS + Vector3(0, 1, 0))
	await hold(KEY_E, 3.5)
	check(s.glasses >= 2, "exprimir a mano")
	await shot("2_exprimir")
	s.act("price", 50)
	for i in 600:
		s.tick(0.1)
		if s.queue().size() >= 2: break
	for i in 30: s.tick(0.1)
	await stand_at(Vector3(2.8, 0, 5.4), Sim.STAND + Vector3(0.6, 1.1, 0))
	await shot("3_clientes")
	var m := s.money
	await hold(KEY_E, 0.5)
	check(s.money > m, "servir y cobrar")
	await stand_at(Vector3(1.2, 0, 5.4), Garden.LAPTOP)
	await hold(KEY_E, 0.1)
	check(main.ui.busy(), "abrir portátil")
	s.money = 5000
	await frames(3)
	await shot("4_portatil")
	await click(main.ui._rows["plot"].button)
	check(s.up.plot == 1, "comprar con el ratón")
	await hold(KEY_ESCAPE, 0.05)
	check(not main.ui.busy(), "Esc cierra el portátil")
	await hold(KEY_ESCAPE, 0.05)
	check(main.ui.paused(), "Esc abre pausa")
	var t0 := s.time
	await create_timer(0.3).timeout
	check(s.time == t0, "la pausa para el tiempo")
	await shot("5_pausa")
	await hold(KEY_ESCAPE, 0.05)
	# Partida avanzada
	s.up.merge({"plot": 6, "sign": 2, "juicer": 1, "sprinkler": 1}, true)
	for i in 8:
		s.plots[i].merge({"owned": true, "planted": true, "growth": 1.0, "ripe": 1 + i % 5, "bugs": 0.8 if i == 1 else 0.0}, true)
	s.lemons = 20; s.cups = 50; s.time = 999
	s._next_thief = 0.0
	for i in 50: s.tick(0.1)
	s.thief.pos = Vector3(-4, 0, 1.4)
	await stand_at(Vector3(-0.5, 0, 5.0), Vector3(-3.6, 1, -1.5))
	await shot("6_ladron_bichos")
	await stand_at(s.thief.pos + Vector3(1.5, 0, 1.5), s.thief.pos + Vector3(0, 1.2, 0))
	await hold(KEY_E, 0.3)
	check(s.thief.is_empty() or s.thief.state == "flee", "echar al ladrón")
	s.up.fence = 1
	s.thief = {}
	await stand_at(Vector3(-5, 0, 11), Vector3(1, 1.5, 4))
	await create_timer(1.0).timeout
	await shot("7_avanzada")
	s.up.key = 1
	await stand_at(Garden.HATCH + Vector3(0, 0, 2.4), Garden.HATCH + Vector3(0, 0.3, 0))
	await hold(KEY_E, 2.3)
	check(s.hatch_open, "abrir trampilla")
	await create_timer(2.0).timeout
	await shot("8_trampilla")
	# Guardar, volver a cargar
	main._save()
	var saved := s.to_dict()
	var again: Node = load("res://main.tscn").instantiate()
	again.save_path = main.save_path
	again._load()
	check(again.sim.to_dict() == saved, "guardar y cargar")
	again.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(main.save_path))
	print("FALLOS: ", fails)
	quit(1 if fails else 0)
