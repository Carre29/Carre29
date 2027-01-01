class_name Scenery
## Lo que no cambia durante la partida: casas, calle, césped, luz.

const CELL := 2.1

static var _sky: ShaderMaterial
static var _hills: Array = []
static var _last_step := -1.0


static func build(root: Node3D) -> void:
	_hills.clear()
	_last_step = -1.0
	_light(root)
	_ground(root, Rect2(-65, -39, 130, 46), 0.0)
	Props.box(root, Vector3(260, 0.2, 3.3), Vector3(0, -0.09, 8.65), Props.mat("paving"))
	Props.box(root, Vector3(260, 0.24, 0.16), Vector3(0, -0.1, 10.38), Props.mat("T_concrete"))
	Props.box(root, Vector3(260, 0.2, 8.0), Vector3(0, -0.22, 14.4), Props.mat("asphalt"))
	Props.box(root, Vector3(260, 0.24, 0.16), Vector3(0, -0.1, 18.42), Props.mat("T_concrete"))
	Props.box(root, Vector3(260, 0.2, 2.6), Vector3(0, -0.09, 19.8), Props.mat("paving"))
	Props.box(root, Vector3(130, 0.2, 40), Vector3(0, -0.1, 41), Props.mat("grass"))
	for i in range(-25, 26):
		Props.box(root, Vector3(2.2, 0.01, 0.13), Vector3(i * 5.0, -0.117, 14.4), Props.color(Color(0.92, 0.88, 0.78)))

	for moved in [false, true]:
		Props.make("props/" + ("casa5" if moved else "casa"), root, Vector3(0, 0, -9)).add_to_group("mudado" if moved else "sin_mudar")
		# Te mudas a la casa de al lado: tus padres pasan a ser los vecinos.
		Props.make("props/" + ("casa" if moved else "casa4"), root, Vector3(-21, 0, -10)).add_to_group("mudado" if moved else "sin_mudar")
	Props.wall(root, Vector3(12.4, 6, 7), Vector3(0, 3, -9))
	Props.wall(root, Vector3(2.4, 2, 2.2), Vector3(3.6, 1, -4.7))
	var across := ["casa2", "casa3", "casa4", "casa3", "casa2"]
	for i in [0, 1, 4]:  # enfrente de casa están La Regadera y el local en venta
		Props.make("props/" + across[i], root, Vector3(-36 + i * 18, 0, 28), PI)

	for x in [-39, 39]:
		Props.make("props/casa3", root, Vector3(x, 0, -10))
	Props.make("props/casa2", root, Vector3(18.5, 0, -10))
	Props.wall(root, Vector3(13.4, 6, 7.4), Vector3(18.5, 3, -10))
	for k: String in Sim.SHOPS:
		_shop(root, k)
	_town(root)
	for at: Vector3 in [Vector3(-13.6, 0, -2), Vector3(13.8, 0, -4), Vector3(12.6, 0, -21), Vector3(-27, 0, 22.6), Vector3(9, 0, 22.6), Vector3(30.8, 0, -5), Vector3(-31, 0, -2)]:
		Props.solid(Props.make("props/arbol", root, at, at.x, 1.05), Vector3(0.75, 3, 0.75))
	for at: Vector3 in [Vector3(-12.6, 0, -20.5), Vector3(-5.0, 0, -32.5), Vector3(4.0, 0, -33), Vector3(-12.4, 0, -27), Vector3(-9, 0, 23), Vector3(27, 0, 23), Vector3(-16, 0, -14), Vector3(28.5, 0, -14), Vector3(-45, 0, 23), Vector3(45, 0, 23), Vector3(14.5, 0, -27), Vector3(-29.5, 0, -14), Vector3(27.6, 0, -9), Vector3(20, 0, -17)]:
		Props.solid(Props.make("props/pino", root, at, at.x, 1.15), Vector3(0.7, 3, 0.7))
	_horizon(root)
	for at: Vector3 in [Vector3(-7.2, 0, 7.35), Vector3(16, 0, 19.3)]:
		Props.solid(Props.make("props/hidrante", root, at), Vector3(0.42, 1, 0.42))
	for it: Array in [["papelera", Vector3(-5.2, 0, 7.45), 0.0, 1.0, 0.5], ["papelera", Vector3(-4.4, 0, -13.0), 0.0, 1.0, 0.5], ["bidon", Vector3(-3.6, 0, -13.05), 0.4, 1.0, 0.6], ["caja", Vector3(3.0, 0, -13.1), 0.3, 1.3, 0.6]]:
		Props.solid(Props.make("props/" + it[0], root, it[1], it[2], it[3]), Vector3(it[4], 1, it[4]))
	_wires(root)
	for side in [-1, 1]:
		for i in 5:
			Props.make("props/seto", root, Vector3(11.0 * side, 0, -11.5 + i * 1.95), PI / 2, 1.05)
		for x in [-5.0, -1.1]:
			if side > 0:
				Props.solid(Props.make("props/seto", root, Vector3(x, 0, -5.0), 0.0, 0.62), Vector3(1.25, 1, 0.6))
	for x in [-14.0, 8.0, 31.6, 49.0]:
		Props.solid(Props.make("props/farola", root, Vector3(x, 0, 10.05), PI), Vector3(0.3, 4, 0.3))
		var o := OmniLight3D.new()
		o.position = Vector3(x, 4.6, 11.2)
		o.light_color = Color(1.0, 0.78, 0.48)
		o.omni_range = 13.0
		o.light_energy = 0.0
		o.visible = false
		o.add_to_group("farolas")
		root.add_child(o)
	Props.solid(Props.make("props/buzon", root, Garden.MAILBOX), Vector3(0.4, 1.3, 0.4))
	Props.make("props/coche1", root, Vector3(-9.5, -0.12, 11.9), PI / 2)
	Props.make("props/coche2", root, Vector3(13.5, -0.12, 17.1), -PI / 2)
	Props.solid(Props.make("props/banco", root, Vector3(-3.6, 0, 7.45), 0.0), Vector3(1.5, 0.9, 0.55))

	# Camino de losas de la puerta a la acera
	for i in 8:
		var s := Props.box(root, Vector3(0.95, 0.06, 0.62), Vector3(3.6 + smoothstep(0, 7, i) * 0.7, 0.0, -3.0 + i * 1.32), Props.mat("T_concrete"))
		s.rotation.y = sin(i * 2.3) * 0.12
	_lawn(root)
	_backyard(root)
	for gx in 2:
		for gz in 2:
			grass_patch(root, Vector3(36.2 + gx * 7.0, 0, -2.6 + gz * 6.4), Vector2(6.6, 4.4 if gz == 0 else 5.0), 420, func(p: Vector3) -> bool: return absf(p.x - 42.5) > 0.7 and p.z < 6.6)
	for i in 9:
		Props.box(root, Vector3(0.95, 0.06, 0.62), Vector3(42.3 + 0.12 * sin(i * 2.0), 0.0, -4.0 + i * 1.32), Props.mat("T_concrete")).rotation.y = sin(i * 2.3) * 0.12

	_bounds(root)


# Césped con huecos donde están la escalera del sótano y la piscina.
static func _ground(root: Node3D, area: Rect2, top: float) -> void:
	var parts: Array[Rect2] = [area]
	for hole: Rect2 in [Rect2(Garden.HATCH.x - 0.74, Garden.HATCH.z - 0.74, 1.48, 1.48), Garden.POOL]:
		var next: Array[Rect2] = []
		for a in parts:
			if not a.intersects(hole):
				next.append(a)
				continue
			var h := a.intersection(hole)
			for r: Rect2 in [Rect2(a.position, Vector2(h.position.x - a.position.x, a.size.y)), Rect2(h.end.x, a.position.y, a.end.x - h.end.x, a.size.y),
					Rect2(h.position.x, a.position.y, h.size.x, h.position.y - a.position.y), Rect2(h.position.x, h.end.y, h.size.x, a.end.y - h.end.y)]:
				if r.size.x > 0.001 and r.size.y > 0.001:
					next.append(r)
		parts = next
	for part in parts:
		Props.box(root, Vector3(part.size.x, 0.2, part.size.y), Vector3(part.get_center().x, top - 0.1, part.get_center().y), Props.mat("grass"))


# Jardín de atrás: verja con dos entradas y setos al fondo.
static func _backyard(root: Node3D) -> void:
	for i in 10:
		Props.make("props/valla", root, Vector3(-9.0 + i * 2, 0, -29.6), PI)
	for s in [-1, 1]:
		for i in 7:
			Props.make("props/valla", root, Vector3(10.0 * s, 0, -16.6 - i * 2), PI / 2 * s)
		Props.wall(root, Vector3(0.3, 4, 14.4), Vector3(10.1 * s, 2, -22.6))
		for i in 6:
			Props.make("props/seto", root, Vector3(9.2 * s, 0, -18.2 - i * 1.95), PI / 2, 0.9)
		Props.wall(root, Vector3(0.9, 3, 11.6), Vector3(9.2 * s, 1.5, -23.1))
	for i in 9:
		Props.make("props/seto", root, Vector3(-7.8 + i * 1.95, 0, -28.8), 0.0, 0.9)
	Props.wall(root, Vector3(21, 3, 0.9), Vector3(0, 1.5, -28.8))
	for gx in 3:
		for gz in 3:
			grass_patch(root, Vector3(-6.5 + gx * 6.5, 0, -15.6 - gz * 4.6), Vector2(6.5, 4.6), 330, func(p: Vector3) -> bool: return not Garden.POOL.grow(1.45).has_point(Vector2(p.x, p.z)) and absf(p.x) < 8.7)


# Por dónde se puede andar: el jardín, la acera y la calle hasta las tiendas.
static func _bounds(root: Node3D) -> void:
	Props.wall(root, Vector3(1, 6, 60), Vector3(-24.5, 3, 0))
	Props.wall(root, Vector3(1, 6, 60), Vector3(52.5, 3, 0))
	# Hueco para entrar en la tienda de enfrente
	var gap: float = Sim.SHOPS.jardin.pos.x
	Props.wall(root, Vector3(gap - 4.0 + 31.0, 6, 1), Vector3((gap - 4.0 - 31.0) / 2, 3, 21.4))
	var shop := Store.AT.x
	Props.wall(root, Vector3(shop - 6.0 - gap - 4.0, 6, 1), Vector3((shop - 6.0 + gap + 4.0) / 2, 3, 21.4))
	Props.wall(root, Vector3(59.0 - shop - 6.0, 6, 1), Vector3((59.0 + shop + 6.0) / 2, 3, 21.4))
	# Por detrás solo se pasa al jardín de casa.
	Props.wall(root, Vector3(21.0, 6, 1), Vector3(-20.6, 3, -16.6))
	Props.wall(root, Vector3(49.0, 6, 1), Vector3(34.6, 3, -16.6))
	Props.wall(root, Vector3(21, 6, 1), Vector3(0, 3, -29.9))
	Props.wall(root, Vector3(13.4, 6, 7.4), Vector3(-21, 3, -10))
	Props.wall(root, Vector3(2.4, 2, 1.9), Vector3(42.3, 1, -5.75))
	Props.wall(root, Vector3(11.4, 6, 7.4), Vector3(39, 3, -10))
	for side in [-1, 1]:
		Props.wall(root, Vector3(0.7, 3, 10), Vector3(11.0 * side, 1.5, -7.6))
	Props.wall(root, Vector3(4.4, 3, 1.9), Vector3(-9.5, 1.5, 11.9))
	Props.wall(root, Vector3(4.4, 3, 1.9), Vector3(13.5, 1.5, 17.1))


static func _shop(street: Node3D, k: String) -> void:
	# Todo se coloca respecto a la tienda, mire hacia donde mire.
	var root := Node3D.new()
	root.position = Sim.SHOPS[k].pos
	root.rotation.y = Sim.SHOPS[k].turn
	street.add_child(root)
	var at := Vector3.ZERO
	Props.make("props/tienda_" + k, root, at)
	Props.wall(root, Vector3(8, 4, 0.3), at + Vector3(0, 2, -3))
	Props.wall(root, Vector3(3.6, 3, 0.9), at + Vector3(0, 1.5, -0.9))
	for s in [-1, 1]:
		Props.wall(root, Vector3(0.3, 4, 6), at + Vector3(4 * s, 2, 0))
		Props.wall(root, Vector3(1.3, 4, 0.3), at + Vector3(3.35 * s, 2, 3))
		Props.wall(root, Vector3(0.6, 3, 4), at + Vector3(3.65 * s, 1.5, -0.4))
		var o := OmniLight3D.new()
		o.position = at + Vector3(1.6 * s, 2.45, 0.4)
		o.light_color = Color(1.0, 0.85, 0.65)
		o.light_energy = 1.3
		o.omni_range = 4.5
		root.add_child(o)
	Props.label(root, Sim.SHOPS[k].name.to_upper(), at + Vector3(0, 3.2, 3.25), 150, Color(0.98, 0.96, 0.9), false).shaded = false
	# Género a la vista en las estanterías
	var garden := k == "jardin"
	var goods: Array = [["plantel", 1.1], ["insecticida", 1.2], ["regadera", 0.8], ["cesta", 0.9], ["aspersor", 1.1], ["maceta", 0.7]] if garden else [["pila_vasos", 1.2], ["jarra", 1.0], ["exprimidor", 0.75], ["exprimidora", 0.6], ["camara", 0.9]]
	for i in 30:
		var side := -1.0 if i % 2 else 1.0
		var g: Array = goods[(i * 5 + i / 6) % goods.size()]
		var y: float = [0.53, 1.18, 1.83][i / 2 % 3]
		Props.make("props/" + g[0], root, at + Vector3(3.62 * side, y + (0.32 if g[0] == "camara" else 0.0), -1.75 + (i / 6) * 0.72), -PI / 2 * side, g[1] * 0.85)
	for i in 14:
		var g: Array = goods[(i * 3) % goods.size()]
		Props.make("props/" + g[0], root, at + Vector3(-2.1 + (i % 7) * 0.7, [1.23, 1.93][i / 7] + (0.32 if g[0] == "camara" else 0.0), -2.72), 0.0, g[1] * 0.75)
	var tint := Color(0.16, 0.42, 0.26) if garden else Color(0.68, 0.20, 0.15)
	var cream := Color(0.97, 0.94, 0.84)
	# Dentro: alfombra, mesa de novedades, ofertas y mostrador con cosas
	Props.box(root, Vector3(2.4, 0.015, 2.6), at + Vector3(0, 0.04, 1.3), Props.color(tint))
	Props.box(root, Vector3(2.1, 0.017, 2.3), at + Vector3(0, 0.041, 1.3), Props.color(cream * 0.9))
	for s in [-1, 1]:
		var stand := Props.make("props/expositor", root, at + Vector3(2.35 * s, 0.03, 1.45), -PI / 2 * s, 0.75)
		Props.wall(root, Vector3(0.9, 2, 1.4), at + Vector3(2.35 * s, 1, 1.45))
		for i in 9:
			var g: Array = ([["plantel", 0.6], ["maceta", 0.55], ["regadera", 0.75]] if garden else [["pila_vasos", 1.2], ["jarra", 0.9], ["exprimidor", 0.7]])[(i / 3 + (1 if s > 0 else 0)) % 3]
			Props.make("props/" + g[0], stand, Vector3(-0.55 + (i % 3) * 0.55, [0.31, 0.59, 0.87][i / 3], [-0.27, 0.0, 0.18][i / 3] * -1.0), i * 0.8, g[1])
		_poster(root, at + Vector3(2.3 * s, 2.62, -2.86), 0.0, ["TODO CRECE", "NOVEDADES", "RIEGA MÁS", "RECIÉN LLEGADO"][(0 if s < 0 else 2) if garden else (1 if s < 0 else 3)], tint, cream, 34)
	Props.make("props/cesta" if garden else "props/jarra", root, at + Vector3(-1.1, 1.06, -0.85), 0.4, 0.8)
	Props.make("props/maceta" if garden else "props/pila_vasos", root, at + Vector3(-0.55, 1.06, -0.95), 0.0, 0.5 if garden else 1.2)
	# Fachada: cartel colgante, género en la acera, pizarra y bombillas
	var sign := _poster(root, at + Vector3(-3.55, 2.55, 3.75), PI / 2, "ABIERTO", tint, cream, 30)
	_poster(sign, Vector3(0, 0, -0.022), PI, "ABIERTO", tint, cream, 30)
	for s in [-1, 1]:
		_poster(root, at + Vector3(3.35 * s, 1.75, 3.12), 0.0, ("LIMONEROS\n3 €" if s < 0 else "ABONO\nY RIEGO") if garden else ("VASOS\n1,50 €" if s < 0 else "TODO PARA\nTU PUESTO"), cream, tint, 40)
		# Las paredes de los lados también anuncian la tienda.
		_poster(root, at + Vector3(4.1 * s, 1.9, 0.0), PI / 2 * s, ("LA REGADERA\nplantas y riego" if garden else "HOGAR Y VASOS\ncasi de todo"), tint, cream, 90)
	if garden:
		for i in 2:
			Props.make("props/limonero", root, at + Vector3(-3.5 + i * 7.0, 0.30, 3.75), i * 2.0, 0.72)
			Props.make("props/maceta", root, at + Vector3(-3.5 + i * 7.0, 0, 3.75), 0.0, 1.35)
		for i in 5:
			Props.make("props/saco", root, at + Vector3(2.35 + (i % 3) * 0.36, 0.0, 3.55 - (i / 3) * 0.02 + (0.42 if i > 2 else 0.0)), 0.1 * i, 0.85)
		for i in 4:
			Props.make("props/plantel", root, at + Vector3(-2.75 + (i % 2) * 0.42, 0, 3.55 + (i / 2) * 0.42), i * 1.3, 0.8)
	else:
		var stand := Props.make("props/expositor", root, at + Vector3(-2.7, 0, 3.75), 0.0, 0.85)
		for i in 9:
			Props.make("props/" + ["pila_vasos", "jarra", "exprimidor"][i / 3], stand, Vector3(-0.55 + (i % 3) * 0.55, [0.31, 0.59, 0.87][i / 3], [0.27, 0.0, -0.18][i / 3]), i * 0.8, 0.6 if i > 5 else 1.2)
		Props.make("props/banco", root, at + Vector3(2.9, 0, 3.75))
		Props.make("props/planta", root, at + Vector3(3.95, 0, 3.6), 0.0, 1.1)
	var board := Props.make("props/pizarra", root, at + Vector3(-1.65, 0, 4.35), 0.25)
	Props.label(board, "HOY\n\nsin\nenvío", Vector3(0, 0.55, 0.205), 34, cream, false).rotation.x = deg_to_rad(-14)
	for i in 17:
		var m := Props.color([Color(1.0, 0.80, 0.35), Color(1.0, 0.45, 0.30), Color(0.45, 0.85, 0.50)][i % 3], 0.31)
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = 1.4
		Props.box(root, Vector3(0.07, 0.10, 0.07), at + Vector3(-3.8 + i * 0.475, 2.62 - 0.12 * absf(sin(i * PI / 4.0)), 3.42), m)


static func _poster(root: Node3D, pos: Vector3, turn: float, text: String, back: Color, front: Color, size: int) -> MeshInstance3D:
	var rows := text.split("\n")
	var wide := 0
	for l in rows:
		wide = maxi(wide, l.length())
	var b := Props.box(root, Vector3(wide * size * 0.0027 + 0.18, rows.size() * size * 0.0056 + 0.14, 0.03), pos, Props.color(back))
	b.rotation.y = turn
	Props.label(b, text, Vector3(0, 0, 0.018), size, front, false).shaded = false
	return b


# El resto del pueblo: más calles por delante y por detrás. No se llega andando, solo se ve.
static func _town(root: Node3D) -> void:
	var grass := Props.mat("grass")
	for r: Rect2 in [Rect2(-130, -97, 260, 58), Rect2(-130, -39, 65, 46), Rect2(65, -39, 65, 46), Rect2(-130, 21, 65, 40), Rect2(65, 21, 65, 40), Rect2(-130, 61, 260, 45)]:
		Props.box(root, Vector3(r.size.x, 0.2, r.size.y), Vector3(r.get_center().x, -0.1, r.get_center().y), grass)
	# Dos calles paralelas más
	for z in [-54.0, 60.0]:
		Props.box(root, Vector3(260, 0.04, 7.0), Vector3(0, 0.02, z), Props.mat("asphalt"))
		for s in [-1, 1]:
			Props.box(root, Vector3(260, 0.10, 2.0), Vector3(0, 0.03, z + 4.5 * s), Props.mat("paving"))
		for i in range(-25, 26):
			Props.box(root, Vector3(2.2, 0.01, 0.13), Vector3(i * 5.0, 0.045, z), Props.color(Color(0.92, 0.88, 0.78)))
	var r := RandomNumberGenerator.new()
	r.seed = 11
	var houses := {"casa": [], "casa2": [], "casa3": [], "casa4": [], "casa5": []}
	var kinds := houses.keys()
	var trees := {"arbol": [], "pino": []}
	var lamps := []
	var hedges := []
	# [z, mirando a la calle, hueco sin casas]
	for row: Array in [[-43.5, PI, []], [-66.0, 0.0, []], [48.5, 0.0, [4.0, 32.0]], [71.5, PI, []], [-10.0, 0.0, [-66.0, 66.0]], [28.0, PI, [-46.0, 46.0]]]:
		for i in range(-6, 7):
			var x: float = i * 18.0 + (9.0 if row[0] in [-66.0, 71.5] else 0.0) + r.randf_range(-1.0, 1.0)
			if not row[2].is_empty() and x > row[2][0] - 1.0 and x < row[2][1] + 1.0:
				continue
			houses[kinds[r.randi() % kinds.size()]].append(Transform3D(Basis(Vector3.UP, row[1]), Vector3(x, 0, row[0] + r.randf_range(-0.8, 0.8))))
			var out := 1.0 if row[1] == 0.0 else -1.0
			trees["arbol" if r.randf() < 0.6 else "pino"].append(Transform3D(Basis(Vector3.UP, x).scaled(Vector3.ONE * r.randf_range(0.85, 1.25)), Vector3(x + 9.0, 0, row[0] + out * r.randf_range(-5.5, 4.0))))
			for k in 3:
				hedges.append(Transform3D(Basis(), Vector3(x - 5.0 + k * 1.95, 0, row[0] - out * 7.2)))
	for z in [-49.3, 55.3]:
		for i in range(-5, 6):
			lamps.append(Transform3D(Basis(Vector3.UP, PI if z < 0 else 0.0), Vector3(i * 24.0 + 6.0, 0.06, z)))
	for k: String in houses:
		_forest(root, k, houses[k], true)
	for k: String in trees:
		_forest(root, k, trees[k], true)
	_forest(root, "farola", lamps)
	_forest(root, "seto", hedges)
	# Siluetas altas al fondo
	for b: Array in [["iglesia", Vector3(-34, 0, 88), 0.0, 1.0], ["bloque", Vector3(44, 0, 92), 0.1, 1.1], ["bloque2", Vector3(8, 0, 91), 0.0, 1.0], ["bloque", Vector3(-72, 0, 90), -0.1, 1.0], ["deposito_agua", Vector3(68, 0, -84), 0.0, 1.15],
			["bloque2", Vector3(-30, 0, -86), 0.0, 1.1], ["bloque", Vector3(22, 0, -88), 0.05, 1.0], ["bloque2", Vector3(104, 0, 40), PI / 2, 1.0], ["bloque", Vector3(-108, 0, -32), PI / 2, 1.0], ["deposito_agua", Vector3(-100, 0, 62), 0.0, 0.9]]:
		Props.make("props/" + b[0], root, b[1], b[2], b[3])


# Bosque de pinos y tres filas de montañas, cada vez más claras por la neblina.
static func _horizon(root: Node3D) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 3
	# Muchos árboles iguales: se dibujan de una vez por modelo.
	var spots := {"pino": [], "pino2": []}
	for i in 190:
		var a := TAU * i / 190.0
		var d := r.randf_range(0.0, 16.0)
		var at := Vector3(cos(a) * (128 + d), 0, sin(a) * (106 + d) + 4)
		spots["pino" if i % 2 else "pino2"].append(Transform3D(Basis(Vector3.UP, i * 2.4).scaled(Vector3.ONE * r.randf_range(1.5, 2.4)), at))
	for kind: String in spots:
		_forest(root, kind, spots[kind])
	_ground(root, Rect2(-350, -350, 700, 700), -0.25)
	var noise := FastNoiseLite.new()
	noise.frequency = 1.0
	for row in 3:
		var radius := 150.0 + row * 55.0
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 121:
			var a := TAU * i / 120.0
			var dir := Vector3(cos(a), 0, sin(a))
			var h := 10.0 + row * 17.0 + (12.0 + row * 13.0) * noise.get_noise_2d(cos(a) * 3.2 + row * 9.0, sin(a) * 3.2) * 1.8 + 5.0 * absf(noise.get_noise_1d(i * 0.9 + row * 40.0))
			st.add_vertex(dir * radius + Vector3(0, -2, 0))
			st.add_vertex(dir * (radius + 12) + Vector3(0, maxf(5.0, h), 0))
		for i in 120:
			for k in [0, 2, 1, 1, 2, 3]:
				st.add_index(i * 2 + k)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.disable_fog = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = [Color(0.50, 0.47, 0.50), Color(0.62, 0.56, 0.61), Color(0.75, 0.66, 0.68)][row]
		_hills.append([m, m.albedo_color])
		var n := MeshInstance3D.new()
		n.mesh = st.commit()
		n.material_override = m
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(n)


static func _forest(root: Node3D, kind: String, at: Array, shade := false) -> void:
	if at.is_empty():
		return
	var sample := Props.make("props/" + kind)
	var src: MeshInstance3D = sample if sample is MeshInstance3D else sample.find_children("*", "MeshInstance3D", true, false)[0]
	var mesh: Mesh = src.mesh.duplicate()
	for i in mesh.get_surface_count():
		mesh.surface_set_material(i, src.get_active_material(i))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, at[i])
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	if not shade:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(n)
	sample.free()


static func _wires(root: Node3D) -> void:
	var xs := [-54.0, -28.0, -2.0, 24.0, 50.0]
	for x in xs:
		Props.solid(Props.make("props/poste", root, Vector3(x, 0, 20.6), PI / 2), Vector3(0.35, 4, 0.35))
	var black := Props.color(Color(0.08, 0.07, 0.08))
	for i in xs.size() - 1:
		for off in [-0.8, 0.0, 0.8]:
			for k in 10:
				var a := Vector3(lerpf(xs[i], xs[i + 1], k / 10.0), 7.05 - 4.0 * (k / 10.0) * (1.0 - k / 10.0) * 0.9, 20.6 + off)
				var q := (k + 1) / 10.0
				var b := Vector3(lerpf(xs[i], xs[i + 1], q), 7.05 - 4.0 * q * (1.0 - q) * 0.9, 20.6 + off)
				var w := Props.box(root, Vector3(a.distance_to(b), 0.025, 0.025), (a + b) / 2, black)
				w.rotation.z = atan2(b.y - a.y, b.x - a.x)
				w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _light(root: Node3D) -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-27, 48, 0)
	sun.light_color = Color(1.0, 0.80, 0.55)
	sun.light_energy = 2.1
	sun.shadow_enabled = true
	sun.shadow_blur = 1.2
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 0.6
	sun.directional_shadow_max_distance = 48
	sun.directional_shadow_split_1 = 0.12
	sun.add_to_group("sol")
	root.add_child(sun)
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://assets/sky.gdshader")
	_sky = sky_mat
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.85
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.82
	env.tonemap_white = 6.0
	env.ssao_enabled = true
	env.ssao_radius = 0.9
	env.ssao_intensity = 2.2
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.02
	env.fog_enabled = true
	env.fog_light_color = Color(0.86, 0.70, 0.60)
	env.fog_density = 0.0055
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	var we := WorldEnvironment.new()
	we.environment = env
	we.add_to_group("ambiente")
	root.add_child(we)


# Matas de césped alrededor del jugador. Cada trozo se deja de dibujar de lejos.
static func _lawn(root: Node3D) -> void:
	for gx in range(-3, 3):
		for gz in range(-4, 2):
			var c := Vector3(gx * 6.0 + 3.0, 0, gz * 4.6 + 0.1)
			grass_patch(root, c, Vector2(6.0, 4.6), 620, func(p: Vector3) -> bool: return not _blocked(p))


static func _blocked(p: Vector3) -> bool:
	if p.z > 6.95 or p.z < -13.2 or (absf(p.x) < 6.6 and p.z < -5.4 and p.z > -12.7):
		return true
	if absf(p.x - 3.95) < 1.0 and p.z > -5.4:
		return true
	if (absf(p.x - Garden.SHED.x) < 2.0 and absf(p.z - Garden.SHED.z) < 2.4) or p.distance_to(Sim.STAND) < 0.6:
		return true
	return p.x > -9.0 and p.x < -0.5 and p.z > -2.5 and p.z < 6.0


static func grass_patch(root: Node3D, center: Vector3, size: Vector2, count: int, ok: Callable) -> MultiMeshInstance3D:
	var r := RandomNumberGenerator.new()
	r.seed = hash(center)
	var xf: Array[Transform3D] = []
	for i in count:
		var p := center + Vector3(r.randf_range(-0.5, 0.5) * size.x, 0, r.randf_range(-0.5, 0.5) * size.y)
		if ok.call(p):
			var s := r.randf_range(0.6, 1.2)
			xf.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(s, s * r.randf_range(0.6, 1.1), s)), p - center))
	var quad := QuadMesh.new()
	quad.size = Vector2(0.26, 0.15)
	quad.center_offset = Vector3(0, 0.07, 0)
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/blades.gdshader")
	m.set_shader_parameter("tex", load("res://assets/tex/grass_blades.png"))
	quad.material = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
		var k := r.randf_range(0.8, 1.15)
		mm.set_instance_custom_data(i, Color(k * 0.92, k * 0.96, k * 0.85))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.position = center
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visibility_range_end = 24.0
	n.add_to_group("cesped")
	root.add_child(n)
	return n


## Luz según la hora (9 a 21) y lo cerrada que esté la noche (0 a 1).
static func set_hour(tree: SceneTree, hour: float, night: float) -> void:
	# Cambiar el cielo cuesta: solo cuando se va a notar.
	var step := snappedf(hour, 0.05) + snappedf(night, 0.04) * 100.0
	if is_equal_approx(step, _last_step):
		return
	_last_step = step
	var dusk := smoothstep(16.5, 21.0, hour)
	for sun: DirectionalLight3D in tree.get_nodes_in_group("sol"):
		sun.rotation_degrees = Vector3(lerpf(-46.0, -13.0, smoothstep(9.0, 21.0, hour)) - 22.0 * night, lerpf(78.0, 18.0, (hour - 9.0) / 12.0), 0)
		sun.light_color = Color(1.0, 0.90, 0.74).lerp(Color(1.0, 0.56, 0.30), dusk).lerp(Color(0.45, 0.56, 1.0), night)
		sun.light_energy = lerpf(2.1, 1.7, dusk) * (1.0 - night) + 0.75 * night
	for we: WorldEnvironment in tree.get_nodes_in_group("ambiente"):
		we.environment.ambient_light_energy = lerpf(0.85, 0.75, dusk) + 2.6 * night
		we.environment.fog_light_color = Color(0.86, 0.72, 0.62).lerp(Color(0.86, 0.55, 0.42), dusk).lerp(Color(0.06, 0.07, 0.14), night)
	for h: Array in _hills:
		h[0].albedo_color = h[1].lerp(h[1] * Color(1.05, 0.78, 0.70), dusk).lerp(h[1] * Color(0.16, 0.18, 0.32), night)
	for o: OmniLight3D in tree.get_nodes_in_group("farolas"):
		o.visible = night > 0.02
		o.light_energy = 5.5 * night
	_sky.set_shader_parameter("dusk", dusk)
	_sky.set_shader_parameter("night", night)


## Calidad baja: para gráficas integradas. La resolución del 3D la lleva Screen.
static func set_quality(tree: SceneTree, high: bool) -> void:
	for we: WorldEnvironment in tree.get_nodes_in_group("ambiente"):
		we.environment.ssao_enabled = high
		we.environment.glow_enabled = high
	for g: GeometryInstance3D in tree.get_nodes_in_group("cesped"):
		g.visibility_range_end = 24.0 if high else 7.0
	tree.root.msaa_3d = Viewport.MSAA_4X if high else Viewport.MSAA_DISABLED
	tree.root.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
	RenderingServer.directional_shadow_atlas_set_size(4096 if high else 2048, true)


## Valla del jardín. Hueco para salir a la acera entre x = 0 y x = 6.
static func fence(root: Node3D) -> Node3D:
	var f := Node3D.new()
	root.add_child(f)
	for i in 5:
		Props.make("props/valla", f, Vector3(-9 + i * 2, 0, 6.72))
	for i in 2:
		Props.make("props/valla", f, Vector3(7 + i * 2, 0, 6.72))
	for i in 6:
		Props.make("props/valla", f, Vector3(-10, 0, 5.7 - i * 2), -PI / 2)
		Props.make("props/valla", f, Vector3(10, 0, 5.7 - i * 2), PI / 2)
	Props.wall(f, Vector3(10, 3, 0.2), Vector3(-5, 1.5, 6.72))
	Props.wall(f, Vector3(4, 3, 0.2), Vector3(8, 1.5, 6.72))
	for x in [-10, 10]:
		Props.wall(f, Vector3(0.2, 3, 12), Vector3(x, 1.5, 0.7))
	return f
