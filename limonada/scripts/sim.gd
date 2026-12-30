class_name Sim
extends RefCounted
## Reglas del juego. No sabe nada de gráficos ni de teclado: solo avanza con
## tick() y cambia con act(). En multijugador la ejecutará solo el anfitrión.
## El dinero va siempre en céntimos (int) para no arrastrar decimales.

signal event(kind: String, data: Dictionary)

const SAVE_VERSION := 7

# --- Equilibrio ---
const DAY_TIME := 900.0  # segundos con la calle abierta, de 9 a 21 h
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
const FIRST_CUSTOMER := 1.0  # tras exprimir la primera limonada; más unos 17 s andando
const EASY_SERVES := 12  # los primeros clientes llegan más espaciados
const PATIENCE := 45.0
const MAX_QUEUE := 5
const TAKE_TIME := 1.0  # el cliente alarga la mano y coge el vaso
const REACT_TIME := 1.3
const CROWD: Array[float] = [1.0, 1.2, 1.5, 2.0]  # clientes según la mejora del puesto
const CARRY: Array[int] = [5, 12, 30]  # limones que caben en las manos, la cesta o la mochila
const THIEF_AFTER := 20  # clientes servidos
const THIEF_GAP: Array[float] = [1.0, 3.5, 8.0]  # nivel 3 (alarma): no vienen
const FEE := 300  # transporte de las compras por internet
const FAMILY_AFTER: Array[int] = [10, 45]  # limonadas servidas para cada conversación con papá
const FAMILY: Array[int] = [1500, 3500]
const DREAM := 600000  # tu primer piso
const SLEEP_FROM := 18.0  # hora a la que ya puedes terminar el día
const CRATE_MAX := 150  # limones que caben junto a la mesa
const BOX_LEMONS := 100
const STORE_MAX := 12  # cajas en las estanterías del trastero
const BOX_SALE := 2200
const LOW_PRICE := 120  # lo que paga el cliente más tacaño, y abajo el más generoso
const HIGH_PRICE := 380
# Cosas que pasan de vez en cuando: [duración, clientes].
const HAPPENINGS := {"calor": [90.0, 1.8], "turistas": [40.0, 1.0], "vip": [30.0, 1.0], "lluvia": [80.0, 0.6]}
const LEMON_BOX := "caja de limones"
const STAFF := {
	"picker": {"name": "Jardinero", "desc": "Recoge los limones y echa insecticida cuando hay bichos (gasta del tuyo). No riega.", "hire": 6000, "wage": 2000},
	"seller": {"name": "Vendedora", "desc": "Atiende la cola mientras haya limonada.", "hire": 8000, "wage": 3000},
}

# --- Lugares (metros). La calle está hacia +z ---
const PLOTS: Array[Vector3] = [
	Vector3(-1.6, 0, 4.9), Vector3(-3.7, 0, 4.9), Vector3(-1.6, 0, 2.8), Vector3(-3.7, 0, 2.8),
	Vector3(-5.8, 0, 4.9), Vector3(-5.8, 0, 2.8), Vector3(-7.9, 0, 4.9), Vector3(-7.9, 0, 2.8)]
const STAND := Vector3(2.4, 0, 7.55)
const CRATE := Vector3(4.15, 0, 7.45)
const SHELF := Vector3(5.72, 0, 5.3)
const SELLER_AT := Vector3(2.4, 0, 6.75)
const QUEUE_Z := 8.75
const WALK_Z := 9.65
const WALK_SPEED := 1.5
const STREET_X := 28.0
const START_MONEY := 1500
const TRUCK_STOP := 7.2
const TRUCK_FAR := 62.0
const DROP := Vector3(5.6, 0, 7.75)
const GATE: Array[Vector3] = [Vector3(0.35, 0, 8.9), Vector3(0.25, 0, 6.5)]
const SHOPS := {
	"jardin": {"name": "La Regadera", "pos": Vector3(35.0, 0, 3.4)},
	"hogar": {"name": "Hogar y Vasos", "pos": Vector3(44.0, 0, 3.4)},
}

# dest: dónde se coloca al abrir la caja. shop: en qué tienda de la calle se vende.
const SHOP := {
	"sapling": {"tab": "Plantas", "shop": "jardin", "dest": "shelf", "name": "Limonero", "desc": "Se planta en el huerto y da limones para siempre.", "cost": [300], "stock": 1},
	"spray": {"tab": "Plantas", "shop": "jardin", "dest": "shelf", "name": "Insecticida", "desc": "Mata los bichos al instante y protege el árbol 45 segundos. Trae 5 usos.", "cost": [250], "stock": 5},
	"plot": {"tab": "Plantas", "shop": "jardin", "dest": "garden", "name": "Ampliar huerto", "desc": "Sitio para un limonero más.", "cost": [800, 1400, 2200, 3200, 4500, 6000]},
	"basket": {"tab": "Plantas", "shop": "jardin", "dest": "shelf", "levels": ["Cesta", "Mochila"], "descs": ["Llevas 12 limones a la vez, en lugar de 5.", "Llevas 30 limones a la vez."], "cost": [800, 3500]},
	"can": {"tab": "Riego", "shop": "jardin", "dest": "shelf", "name": "Regadera grande", "desc": "El agua dura el doble.", "cost": [2000]},
	"sprinkler": {"tab": "Riego", "shop": "jardin", "dest": "garden", "name": "Riego automático", "desc": "No tienes que regar más el huerto.", "cost": [7000]},
	"cups": {"tab": "Puesto", "shop": "hogar", "dest": "shelf", "name": "Vasos", "desc": "10 vasos. Gastas uno por limonada.", "cost": [150], "stock": 10},
	"juicer": {"tab": "Puesto", "shop": "hogar", "dest": "table", "name": "Exprimidora", "desc": "Hace una limonada cada 3 segundos, sola, con los limones del cajón.", "cost": [3000]},
	"sign": {"tab": "Puesto", "shop": "hogar", "dest": "table", "levels": ["Pizarras", "Toldo", "Luces"], "descs": ["+20 % de clientes.", "+50 % de clientes en total.", "El doble de clientes en total."], "cost": [2500, 6000, 14000]},
	"flavor": {"tab": "Puesto", "shop": "hogar", "dest": "table", "levels": ["Sirope de menta", "Sirope de fresa", "Sirope de jengibre"], "descs": ["Limonada con menta: la gente paga hasta un 20 % más.", "Limonada con fresa: pagan hasta un 40 % más en total.", "Limonada con jengibre: pagan hasta un 60 % más en total."], "cost": [1800, 4500, 9000]},
	"fence": {"tab": "Seguridad", "shop": "hogar", "dest": "garden", "levels": ["Valla", "Cámaras", "Alarma"], "descs": ["Vienen muchos menos ladrones, pero más espabilados.", "Casi nadie se atreve a entrar.", "No vuelve a venir ningún ladrón."], "cost": [2500, 5000, 9000]},
}

var rng := RandomNumberGenerator.new()
var started := false
var time := 0.0
var day := 1
var day_t := 0.0
var today := {}
var money := 0
var price := 150
var lemons := 0  # en el cajón
var cups := 0
var glasses := 0
var spray := 0
var saplings := 0
var rep := 1.0
var family := 0
var has_key := false
var shed_open := false
var rug_moved := false
var store := 0  # cajas de 100 limones en el trastero
var flat := false  # ya tienes tu piso
var shipped := 0  # envíos de hoy: el primero es gratis
var hatch_open := false
var up := {"plot": 0, "can": 0, "sign": 0, "juicer": 0, "fence": 0, "sprinkler": 0, "basket": 0, "flavor": 0}
var stats := {"harvested": 0, "squeezed": 0, "served": 0, "lost": 0, "earned": 0, "watered": 0, "planted": 0, "stolen": 0, "kicked": 0}
var plots: Array[Dictionary] = []
var staff := {"picker": false, "seller": false}
# Lo que lleva el jugador. Con más jugadores habrá uno por persona.
var hands := {"lemons": 0, "box": {}, "bags": {}}
var boxes: Array = []  # {id, pos, items} en el suelo
var parcels: Array = []  # cajas pagadas que aún no han llegado
var cellar: Cellar

# Personas y vehículos: no se guardan, vuelven a aparecer solos.
var customers: Array[Dictionary] = []
var thief := {}
var truck := {}
var happening := {}
var _next_happening := 200.0
var workers := {"picker": {"pos": CRATE + Vector3(0.7, 0, -0.9), "state": "idle", "plot": -1, "t": 0.0, "load": 0}, "seller": {"pos": SELLER_AT, "state": "idle", "t": 0.0}}
var _next_id := 1
var _next_customer := FIRST_CUSTOMER
var _next_thief := 40.0
var _next_truck := 0.0
var _juicer_t := 0.0


func _init(seed_value := -1) -> void:
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	cellar = Cellar.new(rng)
	cellar.event.connect(func(kind: String, data: Dictionary) -> void: event.emit(kind, data))
	today = _new_log()
	for i in PLOTS.size():
		plots.append({"owned": i < 2, "planted": false, "growth": 0.0, "water": 0.0,
			"ripe": 0, "fruit_t": 0.0, "bugs": 0.0, "eat_t": 0.0, "protect": 0.0})


static func _new_log() -> Dictionary:
	return {"served": 0, "sales": 0, "loose": 0, "laundered": 0, "spent": 0, "lost": 0, "stolen": 0, "dirty": 0}


# ---------------------------------------------------------------- Avance ---

func tick(dt: float) -> void:
	if not started:
		return
	time += dt
	var was_open := not is_night()
	day_t += dt
	if was_open and is_night():
		event.emit("night", {})
	for i in plots.size():
		_tick_plot(i, dt)
	if _stranded():
		saplings += 1
		event.emit("rescue", {})
	_tick_juicer(dt)
	_tick_happening(dt)
	_tick_customers(dt)
	_tick_thief(dt)
	_tick_truck(dt)
	_tick_staff(dt)
	if hatch_open:
		cellar.tick(dt)


func is_night() -> bool:
	return day_t >= DAY_TIME


func hour() -> float:
	return 9.0 + 12.0 * minf(1.0, day_t / DAY_TIME)


# Sin árboles y sin dinero para uno no habría forma de seguir.
func _stranded() -> bool:
	if saplings > 0 or in_transit("sapling") > 0 or money + (lemons + hands.lemons) / 5 * 100 + glasses * price >= SHOP.sapling.cost[0]:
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
		_squeeze(true)


func juicer_running() -> bool:
	return up.juicer > 0 and lemons >= LEMONS_PER_GLASS and cups > 0


func _tick_happening(dt: float) -> void:
	if not happening.is_empty():
		happening.t -= dt
		if happening.kind == "lluvia":
			for p in plots:
				if p.planted:
					p.water = 1.0
		if happening.t <= 0.0:
			happening = {}
		return
	if stats.served < 8 or is_night() or day_t > DAY_TIME - 100.0:
		return
	_next_happening -= dt
	if _next_happening <= 0.0:
		_next_happening = rng.randf_range(170, 280)
		start_happening(HAPPENINGS.keys()[rng.randi() % HAPPENINGS.size()])


func start_happening(kind: String) -> void:
	happening = {"kind": kind, "t": HAPPENINGS[kind][0]}
	if kind == "turistas":
		for i in 6:
			_add_customer(-1.0, i * 1.3, 1.3)
	elif kind == "vip":
		_add_customer(1.0, 0.0, 9.0)
		customers[-1].vip = true
	event.emit("happening", {"kind": kind})


## Lo más que puede llegar a pagar alguien ahora mismo.
func top_price() -> float:
	return HIGH_PRICE * (1.0 + 0.05 * rep) * (1.0 + 0.2 * up.flavor)


## Qué parte de la gente estaría dispuesta a pagar el precio actual (0 a 1).
func demand() -> float:
	var low: float = LOW_PRICE * (1.0 + 0.05 * rep) * (1.0 + 0.2 * up.flavor)
	return clampf((top_price() - price) / (top_price() - low), 0.0, 1.0)


func _add_customer(side: float, behind := 0.0, generous := 1.0) -> void:
	var k: float = (1.0 + 0.05 * rep) * (1.0 + 0.2 * up.flavor) * generous
	customers.append({"id": _next_id, "pos": Vector3((STREET_X + behind) * side, 0, WALK_Z), "dir": -side,
		"state": "walk", "patience": 1.0, "say": "", "say_t": 0.0, "mood": "", "cup": false, "t": 0.0, "price": 0, "vip": false,
		"max_price": int(rng.randf_range(LOW_PRICE, HIGH_PRICE) * k), "look": rng.randi()})
	_next_id += 1


## 0 al empezar, 1 cuando el jugador ya le ha cogido el truco.
func practice() -> float:
	return minf(1.0, float(stats.served) / EASY_SERVES)


func max_queue() -> int:
	return 1 + int(practice() * (MAX_QUEUE - 1))


# La fama (0 a 5) trae hasta un 50 % más de gente, que paga hasta un 25 % más.
func _tick_customers(dt: float) -> void:
	# Nadie viene hasta que haya limonada: antes hay que comprar y plantar con calma.
	if stats.squeezed > 0 and day_t < DAY_TIME - 8.0:
		_next_customer -= dt
	if _next_customer <= 0.0:
		var pace: float = CROWD[up.sign] * (1.0 + 0.1 * rep) * (HAPPENINGS[happening.kind][1] if not happening.is_empty() else 1.0)
		_next_customer = CUSTOMER_EVERY / pace * rng.randf_range(0.6, 1.4) * lerpf(2.4, 1.0, practice())
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		_add_customer(side)
	# El siguiente espera a que el de delante coja lo suyo y se aparte.
	var slot := 1 if customers.any(func(c: Dictionary) -> bool: return c.state in ["take", "react", "down"] and c.pos.distance_to(Vector3(STAND.x, 0, QUEUE_Z)) < 0.6) else 0
	for c in customers:
		c.say_t = maxf(0.0, c.say_t - dt)
		match c.state:
			"walk":
				c.pos.x += c.dir * WALK_SPEED * dt
				if absf(c.pos.x - STAND.x) < 0.6:
					_customer_decides(c)
			"queue":
				c.pos = c.pos.move_toward(Vector3(STAND.x + slot * 1.1, 0, QUEUE_Z), WALK_SPEED * dt)
				slot += 1
				c.patience -= dt / (PATIENCE * lerpf(2.0, 1.0, practice()))
				if c.patience <= 0.0:
					_react(c, "¡Me voy!", "angry")
					rep = maxf(0.0, rep - 0.1)
					stats.lost += 1
					today.lost += 1
					event.emit("lost", {"id": c.id, "look": c.look})
			"take":
				c.t -= dt
				if c.t <= TAKE_TIME * 0.5:
					c.cup = true
				if c.t <= 0.0:
					_react(c, c.say, "happy")
			"down":
				c.t -= dt
				if c.t <= 0.0:
					_react(c, "¡Pero tú de qué vas!", "angry")
			"react":
				c.t -= dt
				if c.t <= 0.0:
					c.state = "leave"
			"leave":
				c.pos.z = move_toward(c.pos.z, WALK_Z, WALK_SPEED * dt)
				c.pos.x += c.dir * WALK_SPEED * dt
	customers = customers.filter(func(c: Dictionary) -> bool: return absf(c.pos.x) <= STREET_X + 10.0 if c.state == "walk" else absf(c.pos.x) <= STREET_X + 1.0)


func _customer_decides(c: Dictionary) -> void:
	if practice() < 1.0 and queue().size() >= max_queue():
		c.state = "leave"  # sigue su camino sin protestar
	elif price > c.max_price:
		# Ven el precio en el cartel y pasan de largo; solo alguno protesta.
		c.state = "leave"
		if c.id % 4 == 0:
			c.say = "¿%s? ¡Qué caro!" % euros(price)
			c.say_t = 3.0
	elif queue().size() >= MAX_QUEUE:
		c.state = "leave"
		c.say = "Uf, cuánta cola"
		c.say_t = 3.0
	else:
		c.state = "queue"
		c.price = price * 4 if c.vip else price  # el del cartel cuando se puso en la cola


func _react(c: Dictionary, text: String, mood: String) -> void:
	c.state = "react"
	c.t = REACT_TIME
	c.mood = mood
	c.say = text
	c.say_t = 3.0


func queue() -> Array[Dictionary]:
	return customers.filter(func(c: Dictionary) -> bool: return c.state == "queue")


# ---------------------------------------------------------------- Ladrón ---
# Parece un peatón más: entra por el hueco de la acera, como cualquiera.

func _tick_thief(dt: float) -> void:
	if thief.is_empty():
		if up.fence >= THIEF_GAP.size() or stats.served < THIEF_AFTER or is_night():
			return
		_next_thief -= dt
		var target := _best_target()
		if _next_thief <= 0.0 and target >= 0:
			_next_thief = rng.randf_range(70, 120) * THIEF_GAP[up.fence]
			var side := 1.0 if rng.randf() < 0.5 else -1.0
			var path: Array[Vector3] = [GATE[0], GATE[1], PLOTS[target] + Vector3(0, 0, 1.0)]
			thief = {"pos": Vector3(STREET_X * side, 0, WALK_Z), "state": "walk", "plot": target, "path": path, "t": 0.0,
				"loot": 0, "pro": up.fence > 0, "look": rng.randi()}
		return
	match thief.state:
		"walk":
			if _follow_path(thief, (2.3 if thief.pro and thief.pos.z < 7.5 else WALK_SPEED) * dt):
				thief.state = "steal"
				event.emit("thief", {})
		"steal":
			thief.t += dt
			if thief.t >= (1.8 if thief.pro else 3.5):
				thief.loot = plots[thief.plot].ripe
				plots[thief.plot].ripe = 0
				stats.stolen += thief.loot
				today.stolen += thief.loot
				_thief_runs()
				event.emit("stolen", {"n": thief.loot})
		"down":
			thief.t -= dt
			if thief.t <= 0.0:
				_thief_runs()
		"flee":
			if _follow_path(thief, 4.4 * dt):
				thief = {}


func _thief_runs() -> void:
	thief.state = "flee"
	var path: Array[Vector3] = [GATE[1], GATE[0], Vector3(-STREET_X - 0.5, 0, WALK_Z)]
	thief.path = path


# Avanza por la ruta. Devuelve true al llegar al final.
static func _follow_path(who: Dictionary, step: float) -> bool:
	if who.path.is_empty():
		return true
	who.pos = who.pos.move_toward(who.path[0], step)
	if who.pos.distance_to(who.path[0]) < 0.05:
		who.path.pop_front()
	return who.path.is_empty()


func _best_target() -> int:
	var best := -1
	for i in plots.size():
		if plots[i].ripe >= 2 and (best < 0 or plots[i].ripe > plots[best].ripe):
			best = i
	return best


## Se le puede dar una patada esté donde esté: en el huerto, en la acera o huyendo.
func shoo_possible() -> bool:
	return not thief.is_empty() and thief.state != "down"


## Si el ladrón ya se ha delatado: está dentro del jardín o huye.
func thief_caught_red_handed() -> bool:
	return shoo_possible() and (thief.state == "flee" or thief.pos.z < 7.2)


# Patada a alguien que no había hecho nada: se cae, se enfada y pierdes fama.
func _kick_customer(id: Variant) -> String:
	for c in customers:
		if id is int and c.id == id and c.state != "down":
			c.state = "down"
			c.t = 2.3
			c.say = "¡Ay!"
			c.say_t = 2.0
			c.mood = "angry"
			rep = maxf(0.0, rep - 0.5)
			event.emit("kicked", {"n": 0, "look": c.look, "innocent": true})
			return ""
	return "Ya no está"


func _shoo() -> String:
	if not shoo_possible():
		return "Ya no está"
	if thief.loot > 0:
		lemons += thief.loot
		stats.stolen -= thief.loot
		today.stolen -= thief.loot
	stats.kicked += 1
	event.emit("kicked", {"n": thief.loot, "look": thief.look})
	thief.loot = 0
	thief.state = "down"
	thief.t = 2.3
	return ""


# --------------------------------------------------------------- Reparto ---

func _tick_truck(dt: float) -> void:
	if truck.is_empty():
		if parcels.is_empty():
			return
		_next_truck -= dt
		if _next_truck <= 0.0:
			truck = {"x": TRUCK_FAR, "state": "coming", "t": 0.0, "load": parcels}
			parcels = []
			event.emit("truck", {})
		return
	match truck.state:
		"coming":
			# Frena al acercarse.
			var left: float = truck.x - TRUCK_STOP
			truck.x -= clampf(left * 1.1, 0.6, 12.0) * dt
			if truck.x <= TRUCK_STOP + 0.05:
				truck.state = "unload"
				truck.t = 0.7
		"unload":
			truck.t -= dt
			if truck.t <= 0.0:
				if truck.load.is_empty():
					truck.state = "leaving"
				else:
					var b: Dictionary = truck.load.pop_front()
					b.pos = _free_spot()
					boxes.append(b)
					truck.t = 0.7
					event.emit("box_down", {})
		"leaving":
			truck.x -= clampf((TRUCK_STOP - truck.x) * 1.5 + 1.0, 1.0, 12.0) * dt
			if truck.x < -TRUCK_FAR:
				truck = {}


func _free_spot() -> Vector3:
	for row in 3:
		for k in 4:
			var at := DROP + Vector3(k * 0.85, 0, row * 0.62)
			if not boxes.any(func(b: Dictionary) -> bool: return b.pos.distance_to(at) < 0.4):
				return at
	return DROP


## Unidades compradas que todavía van en una caja, en el suelo o de camino.
func in_transit(item: String) -> int:
	var n: int = hands.box.get(item, 0)
	for list: Array in [boxes, parcels, truck.get("load", [])]:
		for b: Dictionary in list:
			n += b.items.get(item, 0)
	return n


func level(item: String) -> int:
	return up.get(item, 0) + in_transit(item)


## Nombre y explicación de un artículo; los que van por niveles cambian en cada uno.
func info(item: String) -> Dictionary:
	var d: Dictionary = SHOP[item]
	if not d.has("levels"):
		return {"name": d.name, "desc": d.desc}
	var l := mini(level(item), d.levels.size() - 1)
	return {"name": d.levels[l], "desc": d.descs[l]}


## Precio actual en céntimos, o -1 si ya no se puede comprar más.
func cost(item: String) -> int:
	var d: Dictionary = SHOP[item]
	if d.has("stock"):
		return d.cost[0]
	var l := level(item)
	return d.cost[l] if l < d.cost.size() else -1


## Total de un carrito {artículo: cantidad}, sin transporte, o -1 si pide algo imposible.
## Las mejoras suben de precio en cada nivel, por eso se suman una a una.
func cart_total(cart: Dictionary, where := "net") -> int:
	var total := 0
	for item: Variant in cart:
		if not SHOP.has(item) or not cart[item] is int or cart[item] < 1 or cart[item] > 99:
			return -1
		var d: Dictionary = SHOP[item]
		if where != "net" and d.shop != where:
			return -1
		if d.has("stock"):
			total += d.cost[0] * cart[item]
			continue
		if level(item) + cart[item] > d.cost.size():
			return -1
		for k in cart[item]:
			total += d.cost[level(item) + k]
	return total


# arg = [dónde, carrito]. Todo o nada: si no llega el dinero, no se compra nada.
func _checkout(arg: Variant) -> String:
	if not (arg is Array and arg.size() == 2 and arg[0] is String and arg[1] is Dictionary) or not (arg[0] == "net" or SHOPS.has(arg[0])):
		return "Compra incorrecta"
	var cart: Dictionary = arg[1]
	if cart.is_empty():
		return "El carrito está vacío"
	var total := cart_total(cart, arg[0])
	if total < 0:
		return "Hay algo en el carrito que no se puede comprar"
	if arg[0] == "net":
		total += fee()
	elif hands.lemons > 0:
		return "Deja antes los limones en el cajón"
	if money < total:
		return "Te faltan %s" % euros(total - money)
	money -= total
	today.spent += total
	if arg[0] == "net":
		shipped += 1
		_send(cart)
	else:
		for item: String in cart:
			hands.box[item] = hands.box.get(item, 0) + cart[item]
	event.emit("bought", {"where": arg[0]})
	return ""


## El primer envío de cada día es gratis.
func fee() -> int:
	return FEE if shipped > 0 else 0


# Lo que va a la estantería viaja junto; cada mejora, en su propia caja.
func _send(cart: Dictionary) -> void:
	var small := {}
	if parcels.is_empty():
		_next_truck = 3.0
	for item: String in cart:
		if SHOP[item].dest == "shelf":
			small[item] = cart[item]
		else:
			parcels.append({"id": _next_id, "pos": Vector3.ZERO, "items": {item: cart[item]}})
			_next_id += 1
	if not small.is_empty():
		parcels.append({"id": _next_id, "pos": Vector3.ZERO, "items": small})
		_next_id += 1


func box_for(target: String) -> Array:
	return hands.box.keys().filter(func(k: String) -> bool: return SHOP.has(k) and SHOP[k].dest == target)


func _unpack(target: Variant) -> String:
	if not target is String:
		return "Sitio incorrecto"
	var items := box_for(target)
	if items.is_empty():
		return "Eso no va aquí"
	var names: Array[String] = []
	for item: String in items:
		names.append(info(item).name if SHOP[item].has("stock") else _level_name(item, up[item]))
		for k in hands.box[item]:
			match item:
				"cups": cups += 10
				"spray": spray += 5
				"sapling": saplings += 1
				_:
					up[item] += 1
					if item == "plot":
						plots[1 + up.plot].owned = true
		hands.box.erase(item)
	event.emit("unpacked", {"text": ", ".join(names), "items": items})
	return ""


static func _level_name(item: String, l: int) -> String:
	var d: Dictionary = SHOP[item]
	return d.levels[mini(l, d.levels.size() - 1)] if d.has("levels") else d.name


# -------------------------------------------------------------- Personal ---

func _tick_staff(dt: float) -> void:
	if staff.picker:
		_tick_picker(workers.picker, dt)
	if staff.seller:
		var w: Dictionary = workers.seller
		if glasses > 0 and _first_ready():
			w.state = "serve"
			w.t += dt
			if w.t >= 2.6:
				w.t = 0.0
				_serve()
		else:
			w.state = "idle"
			w.t = 0.0


func _tick_picker(w: Dictionary, dt: float) -> void:
	match w.state:
		"idle":
			w.t -= dt
			if w.t <= 0.0 and not is_night() and lemons < CRATE_MAX:
				w.plot = _next_chore()
				if w.plot >= 0:
					w.path = [PLOTS[w.plot] + Vector3(0, 0, 1.0)]
					w.state = "go"
				else:
					w.t = 0.5
		"go":
			if _follow_path(w, 1.9 * dt):
				w.state = "pick"
				w.t = 1.8
		"pick":
			w.t -= dt
			if w.t <= 0.0:
				var p := plots[w.plot]
				if p.bugs > 0.0 and spray > 0:
					spray -= 1
					p.bugs = 0.0
					p.protect = SPRAY_PROTECT
				w.load = p.ripe
				p.ripe = 0
				stats.harvested += w.load
				w.path = [CRATE + Vector3(0.55, 0, -0.85)]
				w.state = "back"
		"back":
			if _follow_path(w, 1.9 * dt):
				lemons += w.load
				w.load = 0
				w.state = "idle"
				if lemons >= CRATE_MAX and shed_open and store < STORE_MAX:
					lemons -= BOX_LEMONS
					store += 1
				w.t = 0.6


# Primero los bichos, luego el árbol más cargado.
func _next_chore() -> int:
	if spray > 0:
		for i in plots.size():
			if plots[i].bugs > 0.0:
				return i
	return _best_target()


func _first_ready() -> bool:
	var q := queue()
	return not q.is_empty() and q[0].pos.distance_to(Vector3(STAND.x, 0, QUEUE_Z)) <= 1.5


# ------------------------------------------------------------------- Día ---

func can_sleep() -> bool:
	return stats.served > 0 and hour() >= SLEEP_FROM


# Pasa la noche: resumen, sueldos y las plantas siguen creciendo.
func _sleep() -> String:
	if not can_sleep():
		return "Es pronto: puedes terminar el día a partir de las 18 h"
	var wages := 0
	var quit: Array[String] = []
	for k: String in staff:
		if not staff[k]:
			continue
		if money >= STAFF[k].wage:
			money -= STAFF[k].wage
			wages += STAFF[k].wage
		else:
			staff[k] = false
			quit.append(STAFF[k].name)
	var report := today.duplicate()
	report.merge({"day": day, "wages": wages, "quit": quit, "money": money, "rep": rep})
	report.profit = report.sales + report.loose + report.laundered - report.spent - wages
	day += 1
	day_t = 0.0
	today = _new_log()
	shipped = 0
	happening = {}
	customers.clear()
	thief = {}
	_next_customer = 6.0
	for p in plots:
		if not p.planted:
			continue
		if p.growth < 1.0:
			p.growth = minf(1.0, p.growth + 0.5)
		else:
			p.ripe = mini(MAX_RIPE, p.ripe + 3)
		p.water = maxf(p.water, 0.4)
		p.bugs = 0.0
	cellar.overnight()
	event.emit("day_end", report)
	return ""


# ----------------------------------------------------------------- Padre ---

## Lo que dice papá en la puerta y lo que puedes contestar: [{label, action}].
func dad_talk() -> Dictionary:
	var out: Array[Dictionary] = []
	var line := "¿Ya te has cansado de los limones? Cuando vendas %d limonadas, hablamos." % FAMILY_AFTER[0]
	if family == 0 and stats.served >= FAMILY_AFTER[0]:
		line = "Anda, si hasta vendes. ¿Y mis 15 €?"
		out.append({"label": "Toma, tus 15 €", "action": "family"})
	elif family == 1 and not shed_open:
		line = "Pues mira, me los devuelve. Toma la llave del trastero del abuelo y guarda ahí los limones, que tienes el jardín hecho un asco."
	elif family == 1 and stats.served >= FAMILY_AFTER[1]:
		line = "Ya que ganas dinero, podrías pagar tu parte de luz, agua y comida. Son 35 €."
		out.append({"label": "Pagar 35 € de luz, agua y comida", "action": "family"})
	elif family == 1:
		line = "El trastero era de tu abuelo. Se pasaba allí las horas... Nunca supimos qué hacía."
	elif family == 2:
		line = "Le he hablado de tu limonada a todo el barrio. No te acostumbres."
	return {"line": line, "options": out}


# -------------------------------------------------------------- Acciones ---

## Qué se puede hacer ahora en una parcela: {action, label, time}.
## Con action vacía, label solo informa.
func plot_option(i: int) -> Dictionary:
	var p := plots[i]
	if not p.owned:
		return {"action": "", "label": "", "time": 0.0}
	if not p.planted:
		if saplings > 0:
			return {"action": "plant", "label": "Plantar limonero", "time": 0.9}
		return {"action": "", "label": "Falta un limonero", "time": 0.0}
	if p.bugs > 0.0:
		if spray > 0:
			return {"action": "spray", "label": "Echar insecticida", "time": 0.6}
		return {"action": "squash", "label": "Quitar bichos a mano", "time": 2.2}
	var water := {"action": "water", "label": "Regar", "time": 1.0}
	if p.water <= 0.0:
		return water
	if p.ripe > 0:
		if hands.lemons >= carry_max():
			return {"action": "", "label": "Ya llevas %d limones, no puedes llevar más" % hands.lemons, "time": 0.0}
		return {"action": "harvest", "label": "Recoger", "time": 0.5}
	if p.water < 0.5:
		return water
	return {"action": "", "label": "", "time": 0.0}


func carry_max() -> int:
	return CARRY[up.basket]


## Única puerta de entrada para cambiar la partida. Devuelve "" si ha ido
## bien o el motivo por el que no se puede.
func act(action: String, arg: Variant = null) -> String:
	if not started and action != "start":
		return "Primero empieza el negocio en la mesa"
	if not hands.box.is_empty() and action in ["plant", "spray", "squash", "harvest", "water", "press", "serve", "drop_lemons", "shoo", "kick", "take_box"]:
		return "Tienes las manos ocupadas con la caja"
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
		"drop_lemons":
			if hands.lemons < 1:
				return "No llevas limones"
			if lemons >= CRATE_MAX:
				return "El cajón está lleno: llena una caja y llévala al trastero" if has_key else "El cajón está lleno"
			var n := mini(hands.lemons, CRATE_MAX - lemons)
			lemons += n
			hands.lemons -= n
			event.emit("drop_lemons", {"n": n})
		"fill_box":
			if lemons < BOX_LEMONS:
				return "Hacen falta %d limones para llenar una caja" % BOX_LEMONS
			if not hands.box.is_empty() or hands.lemons > 0:
				return "Tienes las manos ocupadas"
			lemons -= BOX_LEMONS
			hands.box = {LEMON_BOX: 1}
			event.emit("take_box", {})
		"store_box":
			if not hands.box.has(LEMON_BOX) or not shed_open:
				return "Aquí van las cajas de limones"
			if store >= STORE_MAX:
				return "No caben más cajas"
			store += 1
			hands.box.erase(LEMON_BOX)
			event.emit("box_down", {})
		"unstore_box":
			if store < 1 or not hands.box.is_empty() or hands.lemons > 0:
				return "Tienes las manos ocupadas" if store > 0 else "No quedan cajas"
			store -= 1
			hands.box = {LEMON_BOX: 1}
			event.emit("take_box", {})
		"empty_box":
			if not hands.box.has(LEMON_BOX):
				return "No llevas limones"
			if lemons + BOX_LEMONS > CRATE_MAX + 50:
				return "Todavía no caben en el cajón"
			lemons += BOX_LEMONS
			hands.box.erase(LEMON_BOX)
			event.emit("drop_lemons", {"n": BOX_LEMONS})
		"sell_box":
			if store < 1:
				return "No tienes cajas en el trastero"
			store -= 1
			_earn(BOX_SALE)
			today.loose += BOX_SALE
			event.emit("sold", {"amount": BOX_SALE})
		"rug":
			if not shed_open or rug_moved:
				return "Ahora no"
			rug_moved = true
			event.emit("rug", {})
		"flat":
			if flat or money < DREAM:
				return "Te faltan %s" % euros(DREAM - money)
			money -= DREAM
			today.spent += DREAM
			flat = true
			event.emit("flat", {"day": day})
		"press":
			if lemons < LEMONS_PER_GLASS:
				return "Faltan limones en el cajón"
			if cups < 1:
				return "No te quedan vasos"
			_squeeze(false)
		"serve":
			return _serve()
		"shoo":
			return _shoo()
		"kick":
			return _kick_customer(arg)
		"checkout":
			return _checkout(arg)
		"take_box":
			var found := boxes.filter(func(b: Dictionary) -> bool: return arg is int and b.id == arg)
			if found.is_empty():
				return "Esa caja ya no está"
			if hands.lemons > 0:
				return "Deja antes los limones en el cajón"
			hands.box = found[0].items
			boxes.erase(found[0])
			event.emit("take_box", {})
		"drop_box":
			if hands.box.is_empty() or not arg is Vector3 or not arg.is_finite():
				return "No llevas ninguna caja"
			boxes.append({"id": _next_id, "pos": Vector3(clampf(arg.x, -12.0, 52.0), 0, clampf(arg.z, -15.0, 20.0)), "items": hands.box})
			_next_id += 1
			hands.box = {}
			event.emit("box_down", {})
		"unpack":
			return _unpack(arg)
		"hire":
			if not STAFF.has(arg) or staff[arg]:
				return "Ya trabaja para ti"
			if money < STAFF[arg].hire:
				return "Te faltan %s" % euros(STAFF[arg].hire - money)
			money -= STAFF[arg].hire
			today.spent += STAFF[arg].hire
			staff[arg] = true
			event.emit("hired", {"name": STAFF[arg].name})
		"fire":
			if not STAFF.has(arg) or not staff[arg]:
				return "No trabaja para ti"
			staff[arg] = false
			if arg == "picker":
				lemons += workers.picker.load
				workers.picker.merge({"load": 0, "state": "idle", "t": 0.0}, true)
		"family":
			if family >= FAMILY.size() or stats.served < FAMILY_AFTER[family]:
				return "Ahora no"
			if money < FAMILY[family]:
				return "Te faltan %s" % euros(FAMILY[family] - money)
			money -= FAMILY[family]
			today.spent += FAMILY[family]
			family += 1
			if family == 1:
				has_key = true
			else:
				rep = minf(5.0, rep + 1.0)
			event.emit("family", {"step": family})
		"shed":
			if not has_key:
				return "Cerrado. La llave la tendrá papá"
			shed_open = true
			event.emit("door", {})
		"hatch":
			if not rug_moved:
				return "Aquí no hay nada"
			if not hatch_open:
				hatch_open = true
				event.emit("hatch", {})
		"sleep":
			return _sleep()
		"sell_lemons":
			if lemons < 5:
				return "Necesitas 5 limones en el cajón"
			lemons -= 5
			_earn(100)
			today.loose += 100
			event.emit("sold", {"amount": 100})
		"price":
			price = clampi(int(arg), 50, 500)
		_:
			return cellar.act(action, arg, self) if hatch_open else "Acción desconocida"
	return ""


# Regar se permite aunque haya limones o bichos: con varios jugadores la
# planta puede cambiar mientras uno está haciendo la acción.
func _plot_allows(action: String, i: int) -> bool:
	var p := plots[i]
	match action:
		"plant": return p.owned and not p.planted and saplings > 0
		"spray": return p.planted and p.bugs > 0.0 and spray > 0
		"squash": return p.planted and p.bugs > 0.0
		"harvest": return p.ripe > 0 and hands.lemons < carry_max()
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
			var n := mini(p.ripe, carry_max() - hands.lemons)
			hands.lemons += n
			stats.harvested += n
			p.ripe -= n
		"water":
			p.water = 1.0
			stats.watered += 1
	event.emit(action, {"plot": i})


func _squeeze(auto: bool) -> void:
	lemons -= LEMONS_PER_GLASS
	cups -= 1
	glasses += 1
	stats.squeezed += 1
	event.emit("squeezed", {"auto": auto})


func _serve() -> String:
	var q := queue()
	if q.is_empty():
		return "No hay nadie en la cola"
	if glasses < 1:
		return "No te queda limonada"
	if not _first_ready():
		return "Todavía está llegando"
	var c := q[0]
	glasses -= 1
	_earn(c.price)
	stats.served += 1
	today.served += 1
	today.sales += c.price
	rep = minf(5.0, rep + 0.05)
	c.state = "take"
	c.t = TAKE_TIME
	c.say = ["¡Qué rica!", "¡Gracias!", "Mmm, fresquita", "¡Volveré!"][rng.randi() % 4]
	var clean := cellar.launder(c.price * 3)
	_earn(clean)
	today.laundered += clean
	event.emit("served", {"id": c.id, "amount": c.price, "clean": clean, "look": c.look})
	return ""


func _earn(cents: int) -> void:
	money += cents
	stats.earned += cents


# ------------------------------------------------------------- Objetivos ---

func goal() -> String:
	if not started: return "Ve a la mesa y empieza tu negocio"
	if hands.box.has(LEMON_BOX): return "Lleva la caja al trastero o al cajón de la mesa"
	if not hands.box.is_empty():
		for t: Array in [["shelf", "Deja la caja en la estantería"], ["table", "Lleva la caja a la mesa"], ["garden", "Lleva la caja al huerto"]]:
			if not box_for(t[0]).is_empty(): return t[1]
	if is_night() and stats.served > 0: return "Es de noche. Entra en casa para terminar el día" if not hatch_open else "Es de noche: buen momento para el sótano. Entra en casa para dormir"
	if stats.planted == 0 and saplings == 0:
		if in_transit("sapling") == 0: return "Abre el portátil y compra un limonero y vasos"
		return "Coge la caja de la acera" if not boxes.is_empty() else "Espera al camión de reparto"
	if stats.planted == 0: return "Planta el limonero en el huerto"
	if stats.watered == 0: return "Riega el limonero"
	if stats.harvested == 0: return "Espera a que salgan limones y recógelos"
	if stats.squeezed == 0 and lemons == 0: return "Deja los limones en el cajón de la mesa"
	if stats.squeezed == 0 and cups == 0: return "Compra vasos en el portátil"
	if stats.squeezed == 0: return "Exprime 2 limones en la mesa"
	if stats.served == 0: return "Sirve a tu primer cliente en la mesa"
	if family == 0 and stats.served < FAMILY_AFTER[0]: return "Sirve %d limonadas (%d)" % [FAMILY_AFTER[0], stats.served]
	if family == 0: return "Llama a la puerta de casa y devuelve los 15 €"
	if not shed_open: return "Abre el trastero del abuelo, a la derecha de la casa"
	if not rug_moved: return "En el trastero se oye un zumbido... ¿Qué hay bajo la alfombra?"
	if not hatch_open: return "Abre la trampilla"
	if up.juicer == 0 and cellar.delivered > 0 and cellar.stats.laundered > 0: return "Compra la exprimidora en el portátil (%s)" % euros(SHOP.juicer.cost[0])
	if family == 1 and stats.served >= FAMILY_AFTER[1]: return "Papá quiere hablar contigo en la puerta de casa"
	if cellar.known.size() == Cellar.PLANTS.size() and not flat: return "Ahorra %s para tu primer piso" % euros(DREAM)
	return cellar.goal(self)


static func euros(cents: int) -> String:
	return ("-" if cents < 0 else "") + "%d,%02d €" % [absi(cents) / 100, absi(cents) % 100]


# --------------------------------------------------------------- Guardado ---

const SAVED: Array[String] = ["rug_moved", "store", "flat", "shipped", "started", "time", "day", "day_t", "today", "money", "price", "lemons", "cups", "glasses", "spray",
	"saplings", "rep", "family", "has_key", "shed_open", "hatch_open", "up", "stats", "plots", "staff", "hands", "boxes", "parcels"]


func to_dict() -> Dictionary:
	var d := {"version": SAVE_VERSION}
	for k in SAVED:
		var v: Variant = get(k)
		d[k] = v.duplicate(true) if v is Dictionary or v is Array else v
	# Lo que va en el camión se guarda como pendiente.
	for b: Dictionary in truck.get("load", []):
		d.parcels.append(b.duplicate(true))
	d.cellar = cellar.to_dict()
	return d


# Partidas de versiones anteriores: se rellena lo que no existía.
func _migrate(old: Dictionary) -> Dictionary:
	var d := to_dict()
	d.merge(old, true)
	d.version = SAVE_VERSION
	if old.get("version") == 3:
		d.cellar = Cellar.new().to_dict()
	d.rug_moved = old.get("hatch_open", false)
	if old.get("version") in [5, 6]:
		d.up = up.duplicate()
		d.up.merge(old.up, true)
		d.has_key = d.has_key or d.family > 0
		return d
	if old.get("up") is Dictionary:
		d.up = up.duplicate()
		for k: String in up:
			d.up[k] = old.up.get(k, 0)
		d.has_key = old.up.get("key", 0) > 0
		d.shed_open = d.has_key
	return d


## Devuelve false, sin tocar nada, si los datos no son de una partida válida.
func from_dict(d: Dictionary) -> bool:
	if d.get("version") in [3, 4, 5, 6]:
		d = _migrate(d)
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
		elif k in ["boxes", "parcels"]:
			set(k, d[k].duplicate(true))
		elif d[k] is Dictionary:
			get(k).merge(d[k].duplicate(true), true)
		else:
			set(k, d[k])
	for list: Array in [boxes, parcels]:
		for b: Dictionary in list:
			_next_id = maxi(_next_id, int(b.id) + 1)
	cellar.from_dict(d.cellar)
	return true


## Partida de prueba: negocio en marcha y sótano abierto.
func merge_trial() -> void:
	money = 15000
	family = FAMILY.size()
	has_key = true
	shed_open = true
	hatch_open = true
	rug_moved = true
	store = 2
	family = 1
	cups = 20
	lemons = 14
	glasses = 4
	spray = 5
	stats.merge({"planted": 2, "watered": 2, "harvested": 20, "squeezed": 40, "served": 40}, true)
	up.merge({"plot": 1, "juicer": 1, "basket": 1}, true)
	for i in 3:
		plots[i].merge({"owned": true, "planted": i < 2, "growth": 1.0 if i < 2 else 0.0, "ripe": 3 if i < 2 else 0, "water": 1.0}, true)
