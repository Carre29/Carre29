class_name Sim
extends RefCounted
## Reglas del juego. No sabe nada de gráficos ni de teclado: solo avanza con
## tick() y cambia con act(). En multijugador la ejecutará solo el anfitrión.
## El dinero va siempre en céntimos (int) para no arrastrar decimales.

signal event(kind: String, data: Dictionary)

const SAVE_VERSION := 4

# --- Equilibrio ---
const GROW_TIME := 35.0
const FRUIT_TIME := 8.0
const MAX_RIPE := 5
const DRY_TIME := 70.0
const BUG_EVERY := 80.0
const BUG_GROW := 30.0
const BUG_EAT := 6.0
const BUG_GRACE := 150.0
const SPRAY_PROTECT := 45.0
const LEMONS_PER_GLASS := 2
const JUICER_TIME := 3.0
const CUSTOMER_EVERY := 9.0
const FIRST_CUSTOMER := 4.0  # tras exprimir la primera limonada; más unos 13 s andando
const EASY_SERVES := 12  # los primeros clientes llegan más espaciados
const PATIENCE := 35.0
const MAX_QUEUE := 5
const THIEF_AFTER := 20  # clientes servidos

# --- Lugares (metros). La calle está hacia +z ---
const PLOTS: Array[Vector3] = [
	Vector3(-1.6, 0, 4.9), Vector3(-3.7, 0, 4.9), Vector3(-1.6, 0, 2.8), Vector3(-3.7, 0, 2.8),
	Vector3(-5.8, 0, 4.9), Vector3(-5.8, 0, 2.8), Vector3(-7.9, 0, 4.9), Vector3(-7.9, 0, 2.8)]
const STAND := Vector3(2.4, 0, 7.55)
const QUEUE_Z := 8.75
const WALK_Z := 9.65
const WALK_SPEED := 1.5
const START_MONEY := 1500
const STREET_X := 22.0

const SHOP := {
	"sapling": {"tab": "Plantas", "name": "Limonero", "desc": "Listo para plantar", "cost": [300], "stock": true},
	"spray": {"tab": "Plantas", "name": "Insecticida", "desc": "5 usos", "cost": [250], "stock": true},
	"plot": {"tab": "Plantas", "name": "Ampliar huerto", "desc": "Sitio para otro árbol", "cost": [800, 1400, 2200, 3200, 4500, 6000]},
	"can": {"tab": "Riego", "name": "Regadera grande", "desc": "El agua dura el doble", "cost": [2000]},
	"sprinkler": {"tab": "Riego", "name": "Riego automático", "desc": "Riega solo", "cost": [11000]},
	"cups": {"tab": "Puesto", "name": "Vasos", "desc": "10 unidades", "cost": [150], "stock": true},
	"juicer": {"tab": "Puesto", "name": "Exprimidora", "desc": "Exprime sola", "cost": [4500]},
	"sign": {"tab": "Puesto", "name": "Mejorar puesto", "desc": "Atrae más clientes", "cost": [3500, 8000]},
	"fence": {"tab": "Jardín", "name": "Valla", "desc": "Adiós, ladrones", "cost": [5500]},
	"key": {"tab": "Jardín", "name": "Llave oxidada", "desc": "¿Qué abrirá?", "cost": [12000]},
}
# Etapas para independizarse. El piso todavía no se puede comprar.
const FAMILY_AFTER := 15  # limonadas servidas
const FAMILY := [
	{"name": "Devolver los 15 € a tus padres", "cost": 1500, "line": "Mamá: «¡Anda! Pues va en serio.»"},
	{"name": "Pagar tu parte de los gastos", "cost": 6000, "line": "Papá: «Vaya. Igual no eres tan inútil.»"},
]
const DREAM := 6000000

var rng := RandomNumberGenerator.new()
var time := 0.0
var started := false
var money := 0
var price := 150
var lemons := 0
var cups := 0
var glasses := 0
var spray := 0
var saplings := 0
var rep := 1.0
var family := 0
var up := {"plot": 0, "can": 0, "sign": 0, "juicer": 0, "fence": 0, "sprinkler": 0, "key": 0}
var stats := {"harvested": 0, "squeezed": 0, "served": 0, "lost": 0, "earned": 0, "watered": 0, "planted": 0, "stolen": 0}
var plots: Array[Dictionary] = []
var hatch_open := false
var cellar: Cellar

# Personas: no se guardan, vuelven a aparecer solas.
var customers: Array[Dictionary] = []
var thief := {}
var _next_id := 1
var _next_customer := FIRST_CUSTOMER
var _next_thief := 40.0
var _juicer_t := 0.0


func _init(seed_value := -1) -> void:
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	cellar = Cellar.new(rng)
	cellar.event.connect(func(kind: String, data: Dictionary) -> void: event.emit(kind, data))
	for i in PLOTS.size():
		plots.append({"owned": i < 2, "planted": false, "growth": 0.0, "water": 0.0,
			"ripe": 0, "fruit_t": 0.0, "bugs": 0.0, "eat_t": 0.0, "protect": 0.0})


# ---------------------------------------------------------------- Avance ---

func tick(dt: float) -> void:
	if not started:
		return
	time += dt
	for i in plots.size():
		_tick_plot(i, dt)
	if _stranded():
		saplings += 1
		event.emit("rescue", {})
	_tick_juicer(dt)
	_tick_customers(dt)
	_tick_thief(dt)
	if hatch_open:
		cellar.tick(dt)


# Sin árboles y sin dinero para uno no habría forma de seguir.
func _stranded() -> bool:
	if saplings > 0 or money + lemons / 5 * 100 + glasses * price >= SHOP.sapling.cost[0]:
		return false
	return not plots.any(func(p: Dictionary) -> bool: return p.planted)


func _tick_plot(i: int, dt: float) -> void:
	var p := plots[i]
	if not p.planted:
		return
	if up.sprinkler > 0:
		p.water = 1.0
	else:
		p.water = maxf(0.0, p.water - dt / (DRY_TIME * (1 + up.can)))
	p.protect = maxf(0.0, p.protect - dt)
	var speed := 1.0 if p.water > 0.0 else 0.0
	if p.bugs > 0.0:
		speed *= 0.4
	if p.growth < 1.0:
		p.growth = minf(1.0, p.growth + dt * speed / GROW_TIME)
	elif p.ripe < MAX_RIPE:
		p.fruit_t += dt * speed
		if p.fruit_t >= FRUIT_TIME:
			p.fruit_t = 0.0
			p.ripe += 1
	if p.bugs > 0.0:
		p.bugs = minf(1.0, p.bugs + dt / BUG_GROW)
		if p.bugs >= 1.0:
			p.eat_t += dt
			if p.eat_t >= BUG_EAT:
				p.eat_t = 0.0
				# La planta nunca muere: así nadie se queda atascado sin dinero.
				if p.ripe > 0:
					p.ripe -= 1
				else:
					p.growth = maxf(0.4, p.growth - 0.1)
	elif time > BUG_GRACE and p.protect <= 0.0 and p.growth > 0.3 and rng.randf() < dt / BUG_EVERY:
		p.bugs = 0.05
		p.eat_t = 0.0
		event.emit("bugs", {"plot": i})


func _tick_juicer(dt: float) -> void:
	if not juicer_running():
		_juicer_t = 0.0
		return
	_juicer_t += dt
	if _juicer_t >= JUICER_TIME:
		_juicer_t = 0.0
		_squeeze()


func juicer_running() -> bool:
	return up.juicer > 0 and lemons >= LEMONS_PER_GLASS and cups > 0


## 0 al empezar, 1 cuando el jugador ya le ha cogido el truco.
func practice() -> float:
	return minf(1.0, float(stats.served) / EASY_SERVES)


func max_queue() -> int:
	return 1 + int(practice() * (MAX_QUEUE - 1))


func _tick_customers(dt: float) -> void:
	# Nadie viene hasta que haya limonada: antes hay que comprar y plantar con calma.
	if stats.squeezed > 0:
		_next_customer -= dt
	if _next_customer <= 0.0:
		var pace: float = (1.0 + 0.5 * up.sign) * (1.0 + 0.1 * rep)
		_next_customer = CUSTOMER_EVERY / pace * rng.randf_range(0.6, 1.4) * lerpf(2.4, 1.0, practice())
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		customers.append({"id": _next_id, "pos": Vector3(STREET_X * side, 0, WALK_Z), "dir": -side,
			"state": "walk", "patience": 1.0, "say": "", "say_t": 0.0,
			"max_price": int(rng.randf_range(100, 320) * (1.0 + 0.05 * rep)), "look": rng.randi()})
		_next_id += 1
	var slot := 0
	for c in customers:
		c.say_t = maxf(0.0, c.say_t - dt)
		if c.state == "walk":
			c.pos.x += c.dir * WALK_SPEED * dt
			if absf(c.pos.x - STAND.x) < 0.6:
				_customer_decides(c)
		elif c.state == "queue":
			c.pos = c.pos.move_toward(Vector3(STAND.x + slot * 1.1, 0, QUEUE_Z), WALK_SPEED * dt)
			slot += 1
			c.patience -= dt / (PATIENCE * lerpf(2.0, 1.0, practice()))
			if c.patience <= 0.0:
				_leave(c, "¡Paso de esperar!")
				rep = maxf(0.0, rep - 0.2)
				stats.lost += 1
				event.emit("lost", {"id": c.id})
		else:
			c.pos.z = move_toward(c.pos.z, WALK_Z, WALK_SPEED * dt)
			c.pos.x += c.dir * WALK_SPEED * dt
	customers = customers.filter(func(c: Dictionary) -> bool: return absf(c.pos.x) <= STREET_X + 1.0)


func _customer_decides(c: Dictionary) -> void:
	if practice() < 1.0 and queue().size() >= max_queue():
		c.state = "leave"  # sigue su camino sin protestar
	elif price > c.max_price:
		_leave(c, "¿%s? ¡Qué caro!" % euros(price))
	elif queue().size() >= MAX_QUEUE:
		_leave(c, "Uf, cuánta cola")
	else:
		c.state = "queue"


func _leave(c: Dictionary, text: String) -> void:
	c.state = "leave"
	c.say = text
	c.say_t = 3.0


func queue() -> Array[Dictionary]:
	return customers.filter(func(c: Dictionary) -> bool: return c.state == "queue")


func _tick_thief(dt: float) -> void:
	if thief.is_empty():
		if up.fence > 0 or stats.served < THIEF_AFTER:
			return
		_next_thief -= dt
		var target := _best_target()
		if _next_thief <= 0.0 and target >= 0:
			_next_thief = rng.randf_range(70, 120)
			thief = {"pos": Vector3(-20, 0, 6.0), "state": "sneak", "plot": target, "t": 0.0, "loot": 0}
			event.emit("thief", {})
		return
	if thief.state == "sneak":
		var goal := PLOTS[thief.plot] + Vector3(0, 0, 0.85)
		thief.pos = thief.pos.move_toward(goal, 2.3 * dt)
		if thief.pos.distance_to(goal) < 0.05:
			thief.t += dt
			if thief.t >= 3.0:
				thief.loot = plots[thief.plot].ripe
				plots[thief.plot].ripe = 0
				stats.stolen += thief.loot
				thief.state = "flee"
				event.emit("stolen", {"n": thief.loot})
	else:
		thief.pos = thief.pos.move_toward(Vector3(-21, 0, 6.0), 3.6 * dt)
		if thief.pos.x < -20.5:
			thief = {}


func _best_target() -> int:
	var best := -1
	for i in plots.size():
		if plots[i].ripe >= 2 and (best < 0 or plots[i].ripe > plots[best].ripe):
			best = i
	return best


# -------------------------------------------------------------- Acciones ---

## Qué se puede hacer ahora en una parcela: {action, label, time}.
## Con action vacía, label solo informa.
func plot_option(i: int) -> Dictionary:
	var p := plots[i]
	if not p.owned:
		return {"action": "", "label": "", "time": 0.0}
	if not p.planted:
		if saplings > 0:
			return {"action": "plant", "label": "Plantar limonero", "time": 0.8}
		return {"action": "", "label": "Necesitas un limonero joven (portátil)", "time": 0.0}
	if p.bugs > 0.0:
		if spray > 0:
			return {"action": "spray", "label": "Echar insecticida", "time": 0.5}
		return {"action": "squash", "label": "Quitar bichos a mano", "time": 2.5}
	var water := {"action": "water", "label": "Regar", "time": 0.5 if up.can > 0 else 1.2}
	if p.water <= 0.0:
		return water
	if p.ripe > 0:
		return {"action": "harvest", "label": "Recoger %d %s" % [p.ripe, "limón" if p.ripe == 1 else "limones"], "time": 0.4}
	if p.water < 0.5:
		return water
	if p.growth < 1.0:
		return {"action": "", "label": "Creciendo... %d %%" % int(p.growth * 100), "time": 0.0}
	return {"action": "", "label": "Los limones están madurando", "time": 0.0}


## Única puerta de entrada para cambiar la partida. Devuelve "" si ha ido
## bien o el motivo por el que no se puede.
func act(action: String, arg: Variant = null) -> String:
	if not started and action != "start":
		return "Primero empieza el negocio en la mesa"
	match action:
		"start":
			if started:
				return "El negocio ya está en marcha"
			started = true
			money = START_MONEY
			event.emit("start", {})
		"plant", "spray", "squash", "harvest", "water":
			if not (arg is int) or arg < 0 or arg >= plots.size():
				return "Parcela incorrecta"
			if not _plot_allows(action, arg):
				return "Ahora no se puede"
			_do_plot(action, arg)
		"press":
			if lemons < LEMONS_PER_GLASS:
				return "Te faltan limones"
			if cups < 1:
				return "No te quedan vasos"
			_squeeze()
		"serve":
			return _serve()
		"shoo":
			return _shoo()
		"buy":
			return _buy(str(arg))
		"checkout":
			return _checkout(arg)
		"family":
			if family >= FAMILY.size():
				return "Ya no les debes nada"
			var step: Dictionary = FAMILY[family]
			if not family_open():
				return "Primero haz que el negocio funcione"
			if money < step.cost:
				return "Te faltan %s" % euros(step.cost - money)
			money -= step.cost
			family += 1
			event.emit("family", {"line": step.line})
		"sell_lemons":
			if lemons < 5:
				return "Necesitas 5 limones"
			lemons -= 5
			_earn(100)
			event.emit("sold", {"amount": 100})
		"price":
			price = clampi(int(arg), 50, 500)
		"hatch":
			if up.key == 0:
				return "Está cerrada con llave"
			if not hatch_open:
				hatch_open = true
				event.emit("hatch", {})
		_:
			return cellar.act(action, arg, self) if hatch_open else "Acción desconocida"
	return ""


# Regar se permite aunque haya limones o bichos: con varios jugadores la
# planta puede cambiar mientras uno mantiene pulsada la tecla.
func _plot_allows(action: String, i: int) -> bool:
	var p := plots[i]
	match action:
		"plant": return p.owned and not p.planted and saplings > 0
		"spray": return p.planted and p.bugs > 0.0 and spray > 0
		"squash": return p.planted and p.bugs > 0.0
		"harvest": return p.ripe > 0
		"water": return p.planted
	return false


func _do_plot(action: String, i: int) -> void:
	var p := plots[i]
	match action:
		"plant":
			saplings -= 1
			p.planted = true
			p.growth = 0.05
			p.water = 0.0
			stats.planted += 1
		"spray":
			spray -= 1
			p.bugs = 0.0
			p.protect = SPRAY_PROTECT
		"squash":
			p.bugs = 0.0
		"harvest":
			lemons += p.ripe
			stats.harvested += p.ripe
			p.ripe = 0
		"water":
			p.water = 1.0
			stats.watered += 1
	event.emit(action, {"plot": i})


func _squeeze() -> void:
	lemons -= LEMONS_PER_GLASS
	cups -= 1
	glasses += 1
	stats.squeezed += 1
	event.emit("squeezed", {})


func _serve() -> String:
	var q := queue()
	if q.is_empty():
		return "No hay nadie en la cola"
	if glasses < 1:
		return "No te queda limonada"
	var c := q[0]
	if c.pos.distance_to(Vector3(STAND.x, 0, QUEUE_Z)) > 1.5:
		return "Todavía está llegando"
	glasses -= 1
	_earn(price)
	stats.served += 1
	rep = minf(5.0, rep + 0.05)
	_leave(c, ["¡Qué rica!", "¡Gracias!", "Mmm, fresquita", "¡Volveré!"][rng.randi() % 4])
	var clean := cellar.launder()
	_earn(clean)
	event.emit("served", {"id": c.id, "amount": price, "clean": clean})
	return ""


func _shoo() -> String:
	if thief.is_empty():
		return "Ya no está"
	if thief.loot > 0:
		lemons += thief.loot
		stats.stolen -= thief.loot
	event.emit("shooed", {"n": thief.loot})
	thief.loot = 0
	thief.state = "flee"
	return ""


func shoo_possible() -> bool:
	return not thief.is_empty() and (thief.state == "sneak" or thief.loot > 0)


func _earn(cents: int) -> void:
	money += cents
	stats.earned += cents


## Precio actual en céntimos, o -1 si ya no se puede comprar más.
func cost(item: String) -> int:
	var info: Dictionary = SHOP[item]
	if info.has("stock"):
		return info.cost[0]
	var level: int = up[item]
	return info.cost[level] if level < info.cost.size() else -1


func family_open() -> bool:
	return family < FAMILY.size() and stats.served >= FAMILY_AFTER


## Total de un carrito {artículo: cantidad}, o -1 si pide algo imposible.
## Las mejoras suben de precio en cada nivel, por eso se suman una a una.
func cart_total(cart: Dictionary) -> int:
	var total := 0
	for item: Variant in cart:
		if not SHOP.has(item) or not cart[item] is int or cart[item] < 1 or cart[item] > 99:
			return -1
		var info: Dictionary = SHOP[item]
		if info.has("stock"):
			total += info.cost[0] * cart[item]
			continue
		if up[item] + cart[item] > info.cost.size():
			return -1
		for k in cart[item]:
			total += info.cost[up[item] + k]
	return total


# Todo o nada: si no llega el dinero, no se compra ninguna parte.
func _checkout(cart: Variant) -> String:
	if not cart is Dictionary or cart.is_empty():
		return "El carrito está vacío"
	var total := cart_total(cart)
	if total < 0:
		return "Hay algo en el carrito que no se puede comprar"
	if money < total:
		return "Te faltan %s" % euros(total - money)
	for item: String in cart:
		for k in cart[item]:
			_buy(item)
	return ""


func _buy(item: String) -> String:
	if not SHOP.has(item):
		return "Ese producto no existe"
	var c := cost(item)
	if c < 0:
		return "Ya lo tienes"
	if money < c:
		return "Te faltan %s" % euros(c - money)
	money -= c
	match item:
		"cups": cups += 10
		"spray": spray += 5
		"sapling": saplings += 1
		_:
			up[item] += 1
			if item == "plot":
				plots[1 + up.plot].owned = true
	event.emit("bought", {"item": item})
	return ""


# ------------------------------------------------------------- Objetivos ---

func goal() -> String:
	if not started: return "Ve a la mesa y empieza tu negocio"
	if stats.planted == 0 and saplings == 0: return "Abre el portátil y compra un limonero joven"
	if stats.planted == 0: return "Planta el limonero en el huerto, al lado de la mesa"
	if stats.watered == 0: return "Riega el limonero: mantén E mirándolo"
	if stats.harvested == 0: return "Espera a que salgan limones y recógelos"
	if stats.squeezed == 0 and cups == 0: return "Compra vasos en el portátil"
	if stats.squeezed == 0: return "Exprime 2 limones en la mesa"
	if stats.served == 0: return "Sirve a tu primer cliente en la mesa"
	if up.plot == 0: return "Amplía el huerto desde el portátil"
	if stats.served < 15: return "Sirve 15 limonadas (%d/15)" % stats.served
	if family == 0: return "Devuelve los 15 € a tus padres (portátil, Mi negocio)"
	if up.juicer == 0: return "Ahorra para la exprimidora eléctrica"
	if up.fence == 0: return "Compra la valla para que no te roben"
	if family == 1: return "Paga tu parte de los gastos de casa (Mi negocio)"
	if up.key == 0: return "Descubre qué hay bajo la trampilla: compra la llave"
	if not hatch_open: return "Abre la trampilla del jardín"
	return cellar.goal()


static func euros(cents: int) -> String:
	return "%d,%02d €" % [cents / 100, cents % 100]


# --------------------------------------------------------------- Guardado ---

const SAVED: Array[String] = ["started", "time", "money", "price", "lemons", "cups", "glasses", "spray",
	"saplings", "rep", "family", "up", "stats", "plots", "hatch_open"]


func to_dict() -> Dictionary:
	var d := {"version": SAVE_VERSION}
	for k in SAVED:
		var v: Variant = get(k)
		d[k] = v.duplicate(true) if v is Dictionary or v is Array else v
	d.cellar = cellar.to_dict()
	return d


## Devuelve false, sin tocar nada, si los datos no son de una partida válida.
func from_dict(d: Dictionary) -> bool:
	if d.get("version") == 3:  # partidas de antes del sótano
		d = d.duplicate()
		d.merge({"version": SAVE_VERSION, "cellar": Cellar.new().to_dict()}, true)
	if d.get("version") != SAVE_VERSION or not cellar.valid(d.get("cellar")):
		return false
	for k in SAVED:
		if not d.has(k) or typeof(d[k]) != typeof(get(k)):
			return false
	if d.plots.size() != PLOTS.size():
		return false
	for k in SAVED:
		if k == "plots":
			for i in plots.size():
				plots[i].merge(d.plots[i], true)
		elif d[k] is Dictionary:
			get(k).merge(d[k], true)
		else:
			set(k, d[k])
	cellar.from_dict(d.cellar)
	return true
