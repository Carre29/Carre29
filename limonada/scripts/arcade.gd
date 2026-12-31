class_name Arcade
extends Control
## La máquina recreativa: cuatro juegos sencillos. Pantalla lógica de 640 x 480.

signal record(game: String, score: int)
signal closed

const SCREEN := Vector2(640, 480)
const GAMES := [["maze", "Comelimones", "Cómete los limones y esquiva los bichos. Con insecticida, te los comes tú."],
	["rocks", "Lluvia de pepitas", "Gira, acelera y dispara antes de que te aplasten."],
	["bricks", "Rompecajas", "La barra, la pelota y una pared de cajas."],
	["pong", "Pimpón", "Contra la máquina, a siete puntos."]]
const KEYS := {"maze": "Muévete con WASD o las flechas", "rocks": "A y D giran, W acelera, espacio dispara", "bricks": "A y D mueven la barra, espacio lanza", "pong": "W y S mueven tu pala"}

var sounds: Sounds
var records := {}
var game: Game
var _pick := 0
var _canvas: Control
var _over_t := 0.0
var _t := 0.0
var _sent := false


## Lo que comparten todos los juegos.
class Game extends RefCounted:
	var score := 0
	var over := false
	var lives := 3
	var noise := ""  # sonido que toca este fotograma
	var rng := RandomNumberGenerator.new()

	func tick(_dt: float, _move: Vector2, _fire: bool) -> void:
		pass

	func paint(_c: CanvasItem) -> void:
		pass


class Pong extends Game:
	var me := 240.0
	var bot := 240.0
	var ball := Vector2(320, 240)
	var speed := Vector2.ZERO
	var mine := 0
	var theirs := 0
	var wait := 1.0

	func _init() -> void:
		_serve(1.0)

	func _serve(side: float) -> void:
		ball = Vector2(320, 240)
		speed = Vector2(260 * side, rng.randf_range(-140, 140))
		wait = 0.9

	func tick(dt: float, move: Vector2, _fire: bool) -> void:
		me = clampf(me + move.y * 380 * dt, 45, 435)
		# La máquina sigue la pelota, pero con un tope: los tiros esquinados se le escapan.
		var aim := ball.y if speed.x > 0.0 else 240.0
		bot = clampf(move_toward(bot, aim, (200 + 8 * mine) * dt), 45, 435)
		wait -= dt
		if wait > 0.0:
			return
		ball += speed * dt
		if (ball.y < 10 and speed.y < 0) or (ball.y > 470 and speed.y > 0):
			speed.y *= -1
			noise = "soltar"
		for p: Array in [[34.0, me, -1.0], [606.0, bot, 1.0]]:
			if speed.x * p[2] > 0.0 and absf(ball.x - p[0]) < 12 and absf(ball.y - p[1]) < 46:
				speed.x = -p[2] * minf(780, absf(speed.x) * 1.09)
				speed.y = (ball.y - p[1]) * 8.0
				noise = "recoger"
				if p[2] < 0.0:
					score += 5
		if ball.x < -10 or ball.x > 650:
			if ball.x > 320:
				mine += 1
				score += 50
			else:
				theirs += 1
			noise = "dinero" if ball.x > 320 else "no"
			over = mine >= 7 or theirs >= 7
			_serve(1.0 if ball.x > 320 else -1.0)

	func paint(c: CanvasItem) -> void:
		for i in 16:
			c.draw_rect(Rect2(317, i * 30 + 6, 6, 18), Color(1, 1, 1, 0.25))
		c.draw_string(ThemeDB.fallback_font, Vector2(200, 80), str(mine), HORIZONTAL_ALIGNMENT_CENTER, 80, 60, Color("8fe08a"))
		c.draw_string(ThemeDB.fallback_font, Vector2(360, 80), str(theirs), HORIZONTAL_ALIGNMENT_CENTER, 80, 60, Color("ff9a86"))
		c.draw_rect(Rect2(26, me - 40, 14, 80), Color("8fe08a"))
		c.draw_rect(Rect2(600, bot - 40, 14, 80), Color("ff9a86"))
		c.draw_circle(ball, 9, Color("ffd84a"))


class Bricks extends Game:
	var bar := 320.0
	var ball := Vector2(320, 420)
	var speed := Vector2.ZERO
	var boxes := {}  # Vector2i: golpes que quedan
	var level := 1

	func _init() -> void:
		_fill()

	func _fill() -> void:
		for y in 6:
			for x in 10:
				boxes[Vector2i(x, y)] = 2 if y == 0 or (level > 1 and (x + y) % 4 == 0) else 1

	func tick(dt: float, move: Vector2, fire: bool) -> void:
		bar = clampf(bar + move.x * 520 * dt, 55, 585)
		if speed == Vector2.ZERO:
			ball = Vector2(bar, 428)
			if fire:
				speed = Vector2(rng.randf_range(-120, 120), -1).normalized() * (330 + 30 * level)
				speed = Vector2(rng.randf_range(-0.4, 0.4), -1).normalized() * (330 + 30 * level)
			return
		var steps := 4
		for i in steps:
			_step(dt / steps)

	func _step(dt: float) -> void:
		ball += speed * dt
		if (ball.x < 9 and speed.x < 0) or (ball.x > 631 and speed.x > 0):
			speed.x *= -1
		if ball.y < 9 and speed.y < 0:
			speed.y *= -1
		if speed.y > 0 and absf(ball.y - 440) < 8 and absf(ball.x - bar) < 56:
			speed = Vector2((ball.x - bar) / 52.0, -1).normalized() * minf(640, speed.length() * 1.015)
			noise = "recoger"
		var at := Vector2i(floori(ball.x / 64), floori((ball.y - 50) / 24))
		if boxes.has(at):
			var mid := Vector2(at.x * 64 + 32, at.y * 24 + 62)
			var off := (ball - mid) / Vector2(32, 12)
			if absf(off.x) > absf(off.y):
				speed.x = absf(speed.x) * signf(off.x)
			else:
				speed.y = absf(speed.y) * signf(off.y)
			boxes[at] -= 1
			score += 10
			noise = "soltar"
			if boxes[at] < 1:
				boxes.erase(at)
			if boxes.is_empty():
				level += 1
				score += 100
				noise = "logro"
				speed = Vector2.ZERO
				_fill()
		if ball.y > 490:
			lives -= 1
			noise = "no"
			speed = Vector2.ZERO
			over = lives < 1

	func paint(c: CanvasItem) -> void:
		var tones := [Color("8a5a34"), Color("d85a4a"), Color("e59a3c"), Color("f2d24a"), Color("6fbf62"), Color("5aa7c9")]
		for at: Vector2i in boxes:
			var r := Rect2(at.x * 64 + 3, at.y * 24 + 52, 58, 20)
			c.draw_rect(r, tones[at.y].lightened(0.25) if boxes[at] > 1 else tones[at.y])
			c.draw_rect(Rect2(r.position, Vector2(58, 4)), Color(1, 1, 1, 0.25))
		c.draw_rect(Rect2(bar - 50, 440, 100, 12), Color("f4ead0"))
		c.draw_circle(ball, 8, Color("ffd84a"))


class Rocks extends Game:
	var pos := Vector2(320, 240)
	var vel := Vector2.ZERO
	var turn := -PI / 2
	var shots: Array[Dictionary] = []
	var rocks: Array[Dictionary] = []
	var level := 0
	var safe := 2.0
	var _gap := 0.0
	var _push := false

	func _init() -> void:
		_wave()

	func _wave() -> void:
		level += 1
		for i in 3 + level:
			var a := rng.randf() * TAU
			_rock(Vector2(320, 240) + Vector2.from_angle(a) * 260, 3)

	func _rock(at: Vector2, size: int) -> void:
		rocks.append({"pos": at, "vel": Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(40, 70 + 12 * level) * (4.6 - size) / 2.0, "size": size, "spin": rng.randf_range(-1.5, 1.5), "a": rng.randf() * TAU})

	static func wrap_(p: Vector2) -> Vector2:
		return Vector2(fposmod(p.x + 20, 680) - 20, fposmod(p.y + 20, 520) - 20)

	func tick(dt: float, move: Vector2, fire: bool) -> void:
		safe -= dt
		_gap -= dt
		turn += move.x * 4.2 * dt
		_push = move.y < -0.3
		if _push:
			vel = (vel + Vector2.from_angle(turn) * 290 * dt).limit_length(330)
		vel *= pow(0.75, dt)
		pos = wrap_(pos + vel * dt)
		if fire and _gap <= 0.0 and shots.size() < 6:
			_gap = 0.16
			shots.append({"pos": pos + Vector2.from_angle(turn) * 16, "vel": Vector2.from_angle(turn) * 460 + vel * 0.4, "t": 1.0})
			noise = "soltar"
		for s in shots:
			s.t -= dt
			s.pos = wrap_(s.pos + s.vel * dt)
		for r: Dictionary in rocks.duplicate():
			r.pos = wrap_(r.pos + r.vel * dt)
			r.a += r.spin * dt
			var wide: float = r.size * 13.0
			for s in shots:
				if s.t > 0.0 and s.pos.distance_to(r.pos) < wide + 3:
					s.t = 0.0
					rocks.erase(r)
					score += [0, 100, 50, 20][r.size]
					noise = "patada"
					if r.size > 1:
						for i in 2:
							_rock(r.pos, r.size - 1)
					break
			if safe <= 0.0 and rocks.has(r) and r.pos.distance_to(pos) < wide + 8:
				lives -= 1
				noise = "no"
				over = lives < 1
				pos = Vector2(320, 240)
				vel = Vector2.ZERO
				safe = 2.2
		shots = shots.filter(func(s: Dictionary) -> bool: return s.t > 0.0)
		if rocks.is_empty():
			_wave()
			noise = "logro"
			safe = maxf(safe, 1.2)

	func paint(c: CanvasItem) -> void:
		for r in rocks:
			var pts := PackedVector2Array()
			for i in 10:
				pts.append(r.pos + Vector2.from_angle(r.a + TAU * i / 10.0) * r.size * 13.0 * (0.82 + 0.18 * sin(i * 2.7 + r.spin * 9.0)))
			c.draw_colored_polygon(pts, Color("5a4a2c"))
			pts.append(pts[0])
			c.draw_polyline(pts, Color("f2d24a"), 2.5)
		for s in shots:
			c.draw_circle(s.pos, 3, Color("8fe08a"))
		if safe <= 0.0 or fmod(safe, 0.24) < 0.14:
			var f := Vector2.from_angle(turn)
			var n := f.orthogonal()
			c.draw_colored_polygon(PackedVector2Array([pos + f * 16, pos - f * 11 + n * 10, pos - f * 5, pos - f * 11 - n * 10]), Color("f4ead0"))
			if _push:
				c.draw_colored_polygon(PackedVector2Array([pos - f * 7 + n * 5, pos - f * rng.randf_range(16, 26), pos - f * 7 - n * 5]), Color("ff8a3c"))


class Maze extends Game:
	const MAP := ["###################", "#........#........#", "#o##.###.#.###.##o#", "#.................#", "#.##.#.#####.#.##.#", "#....#...#...#....#", "####.###.#.###.####", "...................",
		"####.#.#####.#.####", "#........#........#", "#.##.###.#.###.##.#", "#o.#...........#.o#", "##.#.#.#####.#.#.##", "#....#...#...#....#", "###################"]
	const W := 19
	const H := 15
	const CELL := 32.0
	const OFF := Vector2(16, 0)
	const TONES := [Color("e2574c"), Color("b06ad8"), Color("4fb0c6"), Color("7fbf4d")]
	var food := {}  # Vector2i: true si es insecticida
	var me := {"at": Vector2i(9, 11), "dir": Vector2i.ZERO, "p": 0.0}
	var bugs: Array[Dictionary] = []
	var want := Vector2i.ZERO
	var power := 0.0
	var level := 1
	var ready := 1.5
	var _t := 0.0
	var _combo := 0

	func _init() -> void:
		_fill()
		_reset()

	static func open(at: Vector2i) -> bool:
		return MAP[at.y][posmod(at.x, W)] != "#"

	func _fill() -> void:
		for y in H:
			for x in W:
				if MAP[y][x] != "#" and Vector2i(x, y) != Vector2i(9, 11):
					food[Vector2i(x, y)] = MAP[y][x] == "o"

	func _reset() -> void:
		me = {"at": Vector2i(9, 11), "dir": Vector2i.ZERO, "p": 0.0}
		want = Vector2i.ZERO
		bugs.clear()
		for i in 4:
			bugs.append({"at": Vector2i(6 + i * 2, 7), "dir": Vector2i(-1 if i < 2 else 1, 0), "p": 0.0, "out": i * 2.0, "id": i})
		ready = 1.5
		power = 0.0

	static func where(a: Dictionary) -> Vector2:
		return (Vector2(a.at) + Vector2(a.dir) * a.p + Vector2(0.5, 0.5)) * CELL + OFF

	static func _go(a: Dictionary) -> void:
		a.at += a.dir
		a.at.x = posmod(a.at.x, W)
		a.p -= 1.0

	func tick(dt: float, move: Vector2, _fire: bool) -> void:
		_t += dt
		if absf(move.x) > 0.3 or absf(move.y) > 0.3:
			want = Vector2i(signi(roundi(move.x * 2)), 0) if absf(move.x) > absf(move.y) else Vector2i(0, signi(roundi(move.y * 2)))
		ready -= dt
		if ready > 0.0:
			return
		power = maxf(0.0, power - dt)
		# Media vuelta al momento; las esquinas, al llegar a la casilla.
		if want == -me.dir and me.dir != Vector2i.ZERO and me.p > 0.0:
			me.at += me.dir
			me.at.x = posmod(me.at.x, W)
			me.dir = want
			me.p = 1.0 - me.p
		if me.dir == Vector2i.ZERO:
			if want != Vector2i.ZERO and open(me.at + want):
				me.dir = want
		else:
			me.p += 6.2 * dt
			if me.p >= 1.0:
				_go(me)
				_eat()
				if want != Vector2i.ZERO and open(me.at + want):
					me.dir = want
				if not open(me.at + me.dir):
					me.dir = Vector2i.ZERO
					me.p = 0.0
		for b in bugs:
			b.out -= dt
			if b.out > 0.0:
				continue
			b.p += (3.2 if power > 0.0 else minf(6.0, 4.5 + 0.35 * level)) * dt
			if b.p >= 1.0:
				_go(b)
				_turn(b)
			if where(b).distance_to(where(me)) < 20:
				if power > 0.0:
					_combo += 1
					score += 100 * _combo
					noise = "patada"
					b.merge({"at": Vector2i(9, 7), "dir": Vector2i(1, 0), "p": 0.0, "out": 3.0}, true)
				else:
					lives -= 1
					noise = "no"
					over = lives < 1
					_reset()
					return

	func _eat() -> void:
		if not food.has(me.at):
			return
		if food[me.at]:
			power = maxf(3.0, 7.0 - 0.6 * level)
			_combo = 0
			score += 50
			noise = "spray"
		else:
			score += 10
			if food.size() % 2:
				noise = "recoger"
		food.erase(me.at)
		if food.is_empty():
			level += 1
			score += 500
			noise = "logro"
			_fill()
			_reset()

	# En cada cruce elige: casi siempre hacia ti, cada bicho a su manera. Nunca da media vuelta.
	func _turn(b: Dictionary) -> void:
		var ways: Array[Vector2i] = []
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if d != -b.dir and open(b.at + d):
				ways.append(d)
		if ways.is_empty():
			b.dir = -b.dir
			return
		var goal: Vector2 = Vector2(me.at) + Vector2(me.dir) * [0, 4, 2, -3][b.id]
		if fmod(_t, 22.0) < 5.0:  # de vez en cuando se dispersan
			goal = [Vector2(1, 1), Vector2(17, 1), Vector2(1, 13), Vector2(17, 13)][b.id]
		if power > 0.0 or rng.randf() < 0.14:
			b.dir = ways[rng.randi() % ways.size()]
			return
		ways.sort_custom(func(x: Vector2i, y: Vector2i) -> bool: return Vector2(b.at + x).distance_to(goal) < Vector2(b.at + y).distance_to(goal))
		b.dir = ways[0]

	func paint(c: CanvasItem) -> void:
		for y in H:
			for x in W:
				if MAP[y][x] == "#":
					c.draw_rect(Rect2(Vector2(x, y) * CELL + OFF + Vector2(3, 3), Vector2(26, 26)), Color("2f6b3c"))
					for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
						if x + d.x < W and y + d.y < H and MAP[y + d.y][x + d.x] == "#":
							c.draw_rect(Rect2(Vector2(x, y) * CELL + OFF + Vector2(3, 3) + Vector2(d) * 20, Vector2(26, 26)), Color("2f6b3c"))
		for at: Vector2i in food:
			var p := (Vector2(at) + Vector2(0.5, 0.5)) * CELL + OFF
			if food[at]:
				c.draw_circle(p, 8 + 1.5 * sin(_t * 6), Color("6fd0e8"))
			else:
				c.draw_circle(p, 3.5, Color("ffe07a"))
		var bite := 0.12 + 0.55 * absf(sin(_t * 11)) if me.dir != Vector2i.ZERO else 0.3
		var a := Vector2(me.dir if me.dir != Vector2i.ZERO else Vector2i.RIGHT).angle()
		var pts := PackedVector2Array([where(me)])
		for i in 21:
			pts.append(where(me) + Vector2.from_angle(a + bite + (TAU - 2 * bite) * i / 20.0) * 14)
		c.draw_colored_polygon(pts, Color("ffd84a"))
		for b in bugs:
			var p := where(b)
			var tone: Color = TONES[b.id] if power <= 0.0 else Color("5a7fd0") if power > 2.0 or fmod(power, 0.4) < 0.2 else Color.WHITE
			for s in [-1, 1]:
				for k in 3:
					c.draw_line(p + Vector2(0, -6 + k * 6), p + Vector2(15 * s, -10 + k * 9 + 2 * sin(_t * 18 + k)), tone.darkened(0.3), 2.5)
			c.draw_circle(p, 11, tone)
			c.draw_line(p + Vector2(0, -11), p + Vector2(0, 11), tone.darkened(0.35), 2)
			for s in [-1, 1]:
				c.draw_circle(p + Vector2(4.5 * s, -4), 3.2, Color.WHITE)
				c.draw_circle(p + Vector2(4.5 * s, -4) + Vector2(b.dir) * 1.2, 1.6, Color.BLACK)


# ---------------------------------------------------------------- Mueble ---

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	_canvas = Control.new()
	_canvas.set_anchors_preset(PRESET_FULL_RECT)
	_canvas.mouse_filter = MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_paint)
	add_child(_canvas)
	hide()


func open() -> void:
	game = null
	show()
	sounds.play("caja")


func start(id: String) -> void:
	game = {"pong": Pong, "bricks": Bricks, "rocks": Rocks, "maze": Maze}[id].new()
	game.rng.randomize()
	_pick = GAMES.find(GAMES.filter(func(g: Array) -> bool: return g[0] == id)[0])
	_over_t = 0.0
	_sent = false
	sounds.play("logro")


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var at := _to_screen(e.position)
		if game == null:
			for i in GAMES.size():
				if _row(i).has_point(at):
					start(GAMES[i][0])
		if _exit().has_point(at):
			_back()
	elif e is InputEventMouseMotion and game == null:
		for i in GAMES.size():
			if _row(i).has_point(_to_screen(e.position)):
				_pick = i
	accept_event()


func _unhandled_input(e: InputEvent) -> void:
	if not visible or not (e is InputEventKey) or not e.pressed or e.echo or game != null:
		return
	match e.physical_keycode:
		KEY_W, KEY_UP: _pick = posmod(_pick - 1, GAMES.size())
		KEY_S, KEY_DOWN: _pick = posmod(_pick + 1, GAMES.size())
		KEY_SPACE, KEY_ENTER, KEY_E: start(GAMES[_pick][0])
		_: return
	sounds.play("recoger")
	get_viewport().set_input_as_handled()


# Del juego se vuelve a la lista; de la lista, a casa.
func _back() -> void:
	if game:
		_send()
		game = null
	else:
		closed.emit()


func _send() -> void:
	if game and not _sent:
		_sent = true
		record.emit(GAMES[_pick][0], game.score)


static func _held(a: Key, b: Key) -> float:
	return 1.0 if Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b) else 0.0


func _process(dt: float) -> void:
	if not visible:
		return
	_t += dt
	_canvas.queue_redraw()
	if game == null:
		return
	if game.over:
		_send()
		_over_t += dt
		if _over_t > 0.8 and Input.is_physical_key_pressed(KEY_SPACE):
			start(GAMES[_pick][0])
		return
	game.noise = ""
	game.tick(minf(dt, 0.05), Vector2(_held(KEY_D, KEY_RIGHT) - _held(KEY_A, KEY_LEFT), _held(KEY_S, KEY_DOWN) - _held(KEY_W, KEY_UP)), Input.is_physical_key_pressed(KEY_SPACE))
	if game.noise != "":
		sounds.play(game.noise, 1.35)


func _fit() -> Array:
	var k := minf((size.x - 180) / SCREEN.x, (size.y - 150) / SCREEN.y)
	return [k, (size - SCREEN * k) / 2 + Vector2(0, 14)]


func _to_screen(p: Vector2) -> Vector2:
	var f := _fit()
	return (p - f[1]) / f[0]


static func _row(i: int) -> Rect2:
	return Rect2(60, 128 + i * 76, 520, 66)


static func _exit() -> Rect2:
	return Rect2(556, -44, 84, 32)


func _say(text: String, y: float, font: int, tone: Color, x := 0.0, w := 640.0, how := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	_canvas.draw_string(get_theme_default_font(), Vector2(x, y), text, how, w, font, tone)


func _paint() -> void:
	var f := _fit()
	_canvas.draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.02, 0.03, 0.96))
	_canvas.draw_set_transform(f[1], 0.0, Vector2.ONE * f[0])
	_canvas.draw_rect(Rect2(-34, -58, 708, 566), Color("16233a"))
	_canvas.draw_rect(Rect2(-34, -58, 708, 566), Color("f2c230"), false, 4)
	_canvas.draw_rect(Rect2(-6, -6, 652, 492), Color.BLACK)
	_say(GAMES[_pick][1].to_upper() if game else "RECREATIVOS EL LIMÓN", -20, 26, Color("f2c230"), 0, 540, HORIZONTAL_ALIGNMENT_LEFT)
	_canvas.draw_rect(_exit(), Color("b8453b"))
	_say("Lista" if game else "Salir", -21, 19, Color.WHITE, 556, 84)
	if game == null:
		_say("ELIGE JUEGO", 84, 40, Color("8fe08a"))
		for i in GAMES.size():
			var r := _row(i)
			_canvas.draw_rect(r, Color("20406b") if i == _pick else Color("101a2c"))
			if i == _pick:
				_canvas.draw_rect(r, Color("ffd84a"), false, 3)
			_say(GAMES[i][1], r.position.y + 28, 24, Color("ffd84a") if i == _pick else Color.WHITE, r.position.x + 16, 330, HORIZONTAL_ALIGNMENT_LEFT)
			_say(GAMES[i][2], r.position.y + 53, 13, Color("aebbd0"), r.position.x + 16, 500, HORIZONTAL_ALIGNMENT_LEFT)
			_say("Récord %d" % records.get(GAMES[i][0], 0), r.position.y + 28, 17, Color("8fe08a"), r.position.x + 350, 154, HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		game.paint(_canvas)
		# Tapa lo que se sale por los bordes
		for side: Rect2 in [Rect2(-32, -4, 32, 510), Rect2(640, -4, 32, 510), Rect2(-32, 480, 704, 26)]:
			_canvas.draw_rect(side, Color("16233a"))
		_say("Puntos %d     Récord %d%s" % [game.score, maxi(game.score, records.get(GAMES[_pick][0], 0)), "" if game is Pong else "     Vidas %d" % game.lives], 500, 17, Color.WHITE, 0, 350, HORIZONTAL_ALIGNMENT_LEFT)
		_say(KEYS[GAMES[_pick][0]], 500, 13, Color("aebbd0"), 340, 300, HORIZONTAL_ALIGNMENT_RIGHT)
		if game.over:
			_canvas.draw_rect(Rect2(120, 170, 400, 140), Color(0, 0, 0, 0.85))
			_canvas.draw_rect(Rect2(120, 170, 400, 140), Color("ffd84a"), false, 3)
			var win: bool = game is Pong and game.mine > game.theirs
			_say("¡HAS GANADO!" if win else "FIN DE LA PARTIDA", 218, 32, Color("ffd84a"))
			_say("%d puntos%s" % [game.score, "   ¡Récord!" if game.score >= records.get(GAMES[_pick][0], 0) and game.score > 0 else ""], 252, 22, Color.WHITE)
			_say("Espacio para otra partida", 288, 18, Color("aebbd0"))
	for i in 120:
		_canvas.draw_rect(Rect2(0, i * 4, 640, 1), Color(0, 0, 0, 0.16))
	_canvas.draw_set_transform(Vector2.ZERO)
