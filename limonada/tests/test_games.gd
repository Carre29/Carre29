extends SceneTree
## Recreativa y billar, sin pantalla.

var fails := 0

func check(ok: bool, what: String) -> void:
	if not ok: fails += 1
	print(("ok    " if ok else "FALLA: ") + what)

func _initialize() -> void:
	var quiet := Sounds.new(); quiet.volume = 0.0
	# Laberinto: se llega a todas partes
	var m := Arcade.Maze.new(); m.rng.seed = 4
	var seen := {Vector2i(9, 11): true}; var todo := [Vector2i(9, 11)]
	while not todo.is_empty():
		var at: Vector2i = todo.pop_back()
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var to := Vector2i(posmod(at.x + d.x, 19), at.y + d.y)
			if Arcade.Maze.open(at + d) and not seen.has(to): seen[to] = true; todo.append(to)
	check(m.food.keys().all(func(k: Vector2i) -> bool: return seen.has(k)) and Arcade.Maze.MAP.all(func(r: String) -> bool: return r.length() == 19), "se llega a todos los limones (%d)" % m.food.size())
	# Un jugador torpe acaba muriendo y suma algo
	var way := Vector2.RIGHT; var n := 0
	while not m.over and n < 60000:
		n += 1
		if n % 14 == 0: way = [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT][m.rng.randi() % 4]
		m.tick(1.0 / 60, way, false)
		if not m.bugs.all(func(b: Dictionary) -> bool: return Arcade.Maze.open(b.at)) or not Arcade.Maze.open(m.me.at): check(false, "alguien atraviesa una pared"); break
	check(m.over and m.score > 200, "comelimones: %d puntos en %d s" % [m.score, n / 60])
	var r := Arcade.Rocks.new(); r.rng.seed = 2; n = 0
	while not r.over and n < 60000: n += 1; r.tick(1.0 / 60, Vector2(1, -1 if n % 90 < 10 else 0), n % 14 == 0)
	check(r.over and r.score > 100, "pepitas: %d puntos en %d s" % [r.score, n / 60])
	var b := Arcade.Bricks.new(); b.rng.seed = 3; n = 0
	while b.level < 2 and not b.over and n < 60000: n += 1; b.tick(1.0 / 60, Vector2(clampf((b.ball.x - b.bar + 25 * sin(n * 0.05)) / 12, -1, 1), 0), true)
	check(b.level == 2, "rompecajas: nivel en %d s" % (n / 60))
	var tally := []
	for skill in [0.25, 1.0]:
		var p := Arcade.Pong.new(); p.rng.seed = 5; n = 0
		while not p.over and n < 60000: n += 1; p.tick(1.0 / 60, Vector2(0, clampf((p.ball.y - p.me + 34 * sin(n * 0.013)) / 20, -1, 1) * skill), false)
		tally.append([p.mine, p.theirs])
	print("pimpón: torpe %s, bueno %s" % tally); check(tally[0][1] == 7 and tally[1][0] == 7, "pimpón: se gana y se pierde")
	# Billar
	var g := PoolGame.new(); g.sounds = quiet; root.add_child(g); g.rng.seed = 7
	g._rack(); check(g.balls.size() == 16 and range(16).all(func(i: int) -> bool: return g.balls[i].n == i), "quince bolas y la blanca")
	g.start("solo"); g.balls[3].p = Vector2(0.9, -0.4)
	for k in g.balls: if k.n not in [0, 3]: k["in"] = true
	g.balls[0].p = Vector2(0.6, -0.16); g.balls[3].p = Vector2(0.95, -0.44)
	g.shoot(Vector2(0.95, -0.44) - g.balls[0].p, 0.3)
	n = 0
	while g.phase == "roll" and n < 20000: n += 1; g.step(PoolGame.STEP); if not g.moving(): g.settle()
	check(g.phase == "end" and g.potted.has(3), "meter una bola fácil limpia la mesa")
	# Rulo contra sí mismo: siempre hay final y nada se sale
	var lens := []; var out := false; var pots := 0; var tries := 0
	for game in 10:
		g.start("rulo"); n = 0
		while g.phase != "end" and g.shots < 200:
			var who := g.turn
			if who == 0: g.mine = 3 - g.mine if g.mine else 0
			var s := g.think()
			if who == 0: g.mine = 3 - g.mine if g.mine else 0
			g.shoot(s[0], s[1]); var k := 0
			while g.phase == "roll" and k < 20000:
				k += 1; g.step(PoolGame.STEP)
				if not g.moving(): g.settle()
			tries += 1; pots += 1 if g.potted.any(func(x: int) -> bool: return x != 0) else 0
			out = out or k >= 20000 or g.balls.any(func(x: Dictionary) -> bool: return not x.in and (absf(x.p.x) > 1.12 or absf(x.p.y) > 0.6))
		lens.append(g.shots)
	print("billar: tiros por partida ", lens, ", mete en %d %% de los tiros" % (100 * pots / tries))
	check(not out and lens.all(func(x: int) -> bool: return x < 200), "todas las partidas acaban y ninguna bola se escapa")
	check(pots * 100 / tries > 20 and pots * 100 / tries < 75, "Rulo juega bien, pero falla")
	var sim := Sim.new(1); sim.act("start")
	check(sim.act("record", ["maze", 500]) == "" and sim.act("record", ["maze", 300]) == "" and sim.stats.r_maze == 500 and sim.act("record", ["pool_solo", 40]) == "" and sim.act("record", ["pool_solo", 30]) == "" and sim.stats.r_pool_solo == 30 and sim.act("record", ["x", 1]) != "" and sim.act("record", null) != "", "récords")
	print("FALLOS: %d" % fails); quit()
