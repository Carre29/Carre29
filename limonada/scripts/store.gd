class_name Store
extends RefCounted
## La Limonería: el local de enfrente. Campo de limoneros detrás, obrador en medio y tienda delante.
## Del campo salen limones, las máquinas los convierten en productos, y en la tienda se venden.

signal event(kind: String, data: Dictionary)

const AT := Vector3(18, 0, 21.6)  # umbral de la puerta; el edificio crece hacia +z
const COST := 400000
# lemons: por unidad. time: segundos de máquina. price: lo que se espera pagar.
const PRODUCTS := {
	"clasica": {"name": "Limonada clásica", "short": "limonada", "lemons": 2, "time": 5.0, "price": 300, "recipe": 0, "color": Color(0.96, 0.84, 0.32)},
	"menta": {"name": "Limonada con menta", "short": "limonada con menta", "lemons": 2, "time": 6.0, "price": 390, "recipe": 25000, "color": Color(0.55, 0.78, 0.38)},
	"rosa": {"name": "Limonada rosa", "short": "limonada rosa", "lemons": 2, "time": 6.5, "price": 440, "recipe": 45000, "color": Color(0.93, 0.45, 0.48)},
	"gas": {"name": "Limón con gas", "short": "limón con gas", "lemons": 3, "time": 7.0, "price": 520, "recipe": 75000, "color": Color(0.88, 0.92, 0.72)},
	"granizado": {"name": "Granizado de limón", "short": "granizado", "lemons": 4, "time": 8.0, "price": 640, "recipe": 120000, "color": Color(0.99, 0.93, 0.55)},
	"sorbete": {"name": "Sorbete de limón", "short": "sorbete", "lemons": 5, "time": 9.5, "price": 820, "recipe": 180000, "color": Color(1.0, 0.96, 0.78)},
	"tarta": {"name": "Tarta de limón", "short": "tarta", "lemons": 7, "time": 12.0, "price": 1150, "recipe": 260000, "color": Color(0.97, 0.78, 0.25)},
}
const UPGRADES := {
	"machine": {"name": "Otra máquina", "desc": "Una más en el obrador: hace otro producto a la vez.", "cost": [80000, 150000, 250000]},
	"speed": {"name": "Máquinas más rápidas", "desc": "Un 35 % más deprisa cada nivel.", "cost": [60000, 120000, 220000]},
	"rows": {"name": "Otra hilera de limoneros", "desc": "Ocho árboles más en el campo de atrás.", "cost": [90000, 180000]},
	"storage": {"name": "Almacén más grande", "desc": "Caben 600, 1500 y 4000 limones.", "cost": [50000, 120000]},
	"display": {"name": "Neveras más grandes", "desc": "Caben 12, 24 y 40 de cada producto en la tienda.", "cost": [40000, 100000]},
	"deco": {"name": "Tienda más bonita", "desc": "Mesas, plantas y música: un 25 % más de clientes cada nivel.", "cost": [50000, 120000, 250000]},
}
const STAFF := {
	"clerk": {"name": "Dependienta", "desc": "Atiende en el mostrador con lo que haya en las neveras.", "hire": 12000, "wage": 4000, "max": 2},
	"maker": {"name": "Cocinero", "desc": "Lleva las bandejas del obrador a las neveras.", "hire": 12000, "wage": 4000, "max": 2},
	"farmer": {"name": "Peón del campo", "desc": "Recoge los limones del campo y los lleva al almacén.", "hire": 10000, "wage": 3500, "max": 3},
}
const ROW := 8
const RIPE := 6
const FRUIT_TIME := 7.0
const TRAY := 12
const SPEED := 2.6
const CLIENT_EVERY := 6.5
const PATIENCE := 50.0
const MAX_QUEUE := 5
const SURPLUS := 8  # céntimos por limón que no cabe
# --- Sitios, medidos desde AT ---
const COUNTER := Vector3(0, 0, 5.0)
const REGISTER := Vector3(1.9, 0, 5.0)
const CLERK := Vector3(0, 0, 5.95)
const GATE := Vector3(5.0, 0, 8.0)  # de la tienda al obrador
const BACK := Vector3(5.0, 0, 15.0)  # del obrador al campo
const CRATE := Vector3(2.6, 0, 16.0)
const JAR := Vector3(-4.1, 0, 5.0)

var owned := false
var lemons := 0
var stock := {}  # en las neveras. La clásica es sim.glasses, para que valga en fiestas y encargos
var price := {}
var known: Array = ["clasica"]
var up := {"machine": 0, "speed": 0, "rows": 0, "storage": 0, "display": 0, "deco": 0}
var staff := {"clerk": 0, "maker": 0, "farmer": 0}
var machines: Array = []  # {product, t, tray, was}
var trees: Array = []  # {ripe, t}
var sold := 0
var placed: Array = []  # cajas de la mudanza ya colocadas
# No se guardan
var hold := {}  # lo que llevas: {k, n}
var clients: Array[Dictionary] = []
var clerk := {"t": 0.0, "k": ""}
var makers: Array[Dictionary] = []
var farmers: Array[Dictionary] = []
var _next_client := 5.0
var _next_id := 1
var rng: RandomNumberGenerator


func _init(random: RandomNumberGenerator) -> void:
	rng = random
	for k: String in PRODUCTS:
		stock[k] = 0
		price[k] = PRODUCTS[k].price
	for i in 4:
		machines.append({"product": "clasica" if i == 0 else "", "t": 0.0, "tray": 0, "was": ""})
	for i in ROW * 3:
		trees.append({"ripe": rng.randi_range(2, 5), "t": rng.randf() * FRUIT_TIME})
	for i: int in STAFF.maker.max:
		makers.append({"pos": AT + Vector3(3.6, 0, 11.0 + i), "path": [], "state": "idle", "k": "", "n": 0, "t": 0.0, "m": -1})
	for i: int in STAFF.farmer.max:
		farmers.append({"pos": AT + CRATE + Vector3(-1.2 - i, 0, 1.0), "path": [], "state": "idle", "load": 0, "t": 0.0, "tree": -1})


# ------------------------------------------------------------------ Datos ---

static func slot(k: String) -> Vector3:
	return Vector3(-4.5 + PRODUCTS.keys().find(k) * 1.27, 0, 7.55)


static func machine_at(i: int) -> Vector3:
	return Vector3(-4.7 + i * 2.35, 0, 14.15)


static func tree_at(i: int) -> Vector3:
	return Vector3(-7.7 + (i % ROW) * 2.2, 0, 19.2 + (i / ROW) * 3.3)


func machine_count() -> int:
	return 1 + up.machine


func tree_count() -> int:
	return ROW * (1 + up.rows)


func storage() -> int:
	return [600, 1500, 4000][up.storage]


func display() -> int:
	return [12, 24, 40][up.display]


## Lo que ofrece la tienda ahora: lo que hay en las neveras o está haciendo una máquina.
func menu(sim: Sim) -> Array:
	return known.filter(func(k: String) -> bool: return have(k, sim) > 0 or range(machine_count()).any(func(i: int) -> bool: return machines[i].product == k))


func have(k: String, sim: Sim) -> int:
	return sim.glasses if k == "clasica" else int(stock[k])


func _put(k: String, n: int, sim: Sim) -> void:
	if k == "clasica":
		sim.glasses += n
	else:
		stock[k] += n


## Precio al que ya casi nadie compra: sirve para orientar en la carta.
func fair(k: String, sim: Sim) -> float:
	return PRODUCTS[k].price * (1.0 + 0.05 * sim.rep)


## Parte de la gente que paga lo que pides (0 a 1).
func demand(k: String, sim: Sim) -> float:
	return clampf((1.7 - price[k] / fair(k, sim)) / 0.95, 0.0, 1.0)


func cost(item: String) -> int:
	return UPGRADES[item].cost[up[item]] if up[item] < UPGRADES[item].cost.size() else -1


func add_lemons(n: int, sim: Sim) -> void:
	var fit := mini(n, storage() - lemons)
	lemons += maxi(0, fit)
	if n > fit:
		sim._surplus((n - maxi(0, fit)) * SURPLUS)


# ----------------------------------------------------------------- Avance ---

func tick(dt: float, sim: Sim) -> void:
	if not owned:
		return
	for i in tree_count():
		var t: Dictionary = trees[i]
		if t.ripe < RIPE:
			t.t += dt
			if t.t >= FRUIT_TIME:
				t.t = 0.0
				t.ripe += 1
	for i in machine_count():
		var m: Dictionary = machines[i]
		if m.product == "" or m.tray >= TRAY or (m.tray > 0 and m.was != m.product):
			continue
		var p: Dictionary = PRODUCTS[m.product]
		if m.t <= 0.0:
			if lemons < p.lemons:
				continue
			lemons -= p.lemons
		m.t += dt * (1.0 + 0.35 * up.speed)
		if m.t >= p.time:
			m.t = 0.0
			m.tray += 1
			m.was = m.product
	for i: int in staff.farmer:
		_tick_farmer(farmers[i], dt, sim)
	for i: int in staff.maker:
		_tick_maker(makers[i], dt, sim)
	_tick_clients(dt, sim)
	_tick_clerk(dt, sim)


func _tick_farmer(w: Dictionary, dt: float, sim: Sim) -> void:
	match w.state:
		"idle":
			w.t -= dt
			if w.t > 0.0 or sim.is_night():
				return
			w.t = 0.5
			_to_tree(w)
		"go":
			if Sim._follow_path(w, SPEED * dt):
				w.state = "pick"
				w.t = 0.9
		"pick":
			w.t -= dt
			if w.t <= 0.0:
				w.load += trees[w.tree].ripe
				sim.stats.harvested += trees[w.tree].ripe
				trees[w.tree].ripe = 0
				w.tree = -1
				if w.load >= 24 or not _to_tree(w):
					w.path = [AT + CRATE + Vector3(0, 0, 0.9)]
					w.state = "back"
		"back":
			if Sim._follow_path(w, SPEED * dt):
				add_lemons(w.load, sim)
				w.load = 0
				w.state = "idle"
				w.t = 0.3


func _to_tree(w: Dictionary) -> bool:
	var best := -1
	var worth := 2.0
	for i in tree_count():
		if farmers.any(func(o: Dictionary) -> bool: return o.tree == i):
			continue
		var score: float = trees[i].ripe - 0.12 * w.pos.distance_to(AT + tree_at(i))
		if trees[i].ripe >= 3 and score > worth - 2.0:
			worth = score + 2.0
			best = i
	if best < 0:
		return false
	w.tree = best
	w.path = [AT + tree_at(best) + Vector3(0, 0, -1.0)]
	w.state = "go"
	return true


func _tick_maker(w: Dictionary, dt: float, sim: Sim) -> void:
	match w.state:
		"idle":
			w.t -= dt
			if w.t > 0.0:
				return
			w.t = 0.4
			# Primero lo que se está acabando en la tienda.
			var best := -1
			var least := 1.0
			for i in machine_count():
				var m: Dictionary = machines[i]
				if m.tray < 1 or makers.any(func(o: Dictionary) -> bool: return o.m == i):
					continue
				var full := float(have(m.was, sim)) / display()
				if full < least and (m.tray >= 4 or full < 0.2):
					least = full
					best = i
			if best >= 0:
				w.m = best
				w.path = [AT + machine_at(best) + Vector3(0, 0, -1.1)]
				w.state = "go"
		"go":
			if Sim._follow_path(w, SPEED * dt):
				var m: Dictionary = machines[w.m]
				w.k = m.was
				w.n = m.tray
				m.tray = 0
				w.m = -1
				if w.n < 1:
					w.state = "idle"
					return
				w.path = [AT + GATE + Vector3(0, 0, 0.8), AT + GATE + Vector3(0, 0, -1.3), AT + slot(w.k) + Vector3(0, 0, -0.85)]
				w.state = "carry"
		"carry":
			if Sim._follow_path(w, SPEED * dt):
				_put(w.k, w.n, sim)
				w.n = 0
				w.path = [AT + GATE + Vector3(0, 0, -1.3), AT + GATE + Vector3(0, 0, 0.8), AT + Vector3(3.6, 0, 11.4)]
				w.state = "back"
		"back":
			if Sim._follow_path(w, SPEED * dt):
				w.state = "idle"
				w.t = 0.2


func queue() -> Array[Dictionary]:
	return clients.filter(func(c: Dictionary) -> bool: return c.state == "queue")


## Primero de la cola, si ya ha llegado al mostrador.
func first() -> Dictionary:
	var q := queue()
	return q[0] if not q.is_empty() and q[0].path.is_empty() and q[0].pos.distance_to(AT + Vector3(0, 0, 4.1)) < 0.5 else {}


func _spawn(sim: Sim, generous := 1.0, vip := false) -> void:
	# Se pide más lo que más se vende, y siempre algo de la carta.
	var list := menu(sim)
	if list.is_empty():
		list = known
	var want: String = list[rng.randi() % list.size()]
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	clients.append({"id": _next_id, "look": rng.randi(), "pos": Vector3(AT.x + 20.0 * side, 0, 19.8), "path": [Vector3(AT.x + 0.5 * side, 0, 19.8), AT + Vector3(0, 0, 0.6)],
		"state": "walk", "want": want, "max": int(fair(want, sim) * rng.randf_range(0.75, 1.7) * generous), "patience": 1.0, "wait": 0.0, "vip": vip, "t": 0.0, "pay": 0, "mood": "", "cup": false, "say": "", "say_t": 0.0, "side": side, "fx": "", "fx_t": 0.0})
	_next_id += 1


func _tick_clients(dt: float, sim: Sim) -> void:
	if sim.day_t < Sim.DAY_TIME - 12.0:
		_next_client -= dt
	if _next_client <= 0.0:
		var pace: float = (1.0 + 0.25 * up.deco) * (1.0 + 0.1 * sim.rep) * sim.rival.crowd()
		if not sim.happening.is_empty():
			pace *= Sim.HAPPENINGS[sim.happening.kind][1]
		pace *= (Sim.SPECIAL_CROWD if sim.special.on else 1.0) * (1.25 if sim.style == "fiesta" else 1.0) * (1.1 if sim.wear.body == "limon" else 1.0)
		_next_client = CLIENT_EVERY / pace * rng.randf_range(0.6, 1.4)
		_spawn(sim)
	var place := 1 if clients.any(func(c: Dictionary) -> bool: return c.state in ["take", "react"]) else 0
	for c in clients:
		c.say_t = maxf(0.0, c.say_t - dt)
		if c.fx != "" and c.state != "walk":
			c.fx_t += dt
		match c.state:
			"walk":
				if Sim._follow_path(c, 1.7 * dt):
					_decide(c)
			"queue":
				c.pos = c.pos.move_toward(AT + Vector3(0, 0, 4.1 - place * 0.95), 1.7 * dt)
				place += 1
				c.patience -= dt / (PATIENCE * (1.4 if sim.style == "playa" else 1.0))
				if c.patience <= 0.0:
					sim.rep = maxf(sim.fame_floor(), sim.rep - 0.05)
					sim.stats.lost += 1
					sim.today.lost += 1
					_leave(c, "¡Me voy!", "angry")
			"take", "react":
				c.t -= dt
				if c.t <= 0.0:
					c.cup = true
					_leave(c, c.say, c.mood)
			"leave":
				Sim._follow_path(c, 1.7 * dt)
	var f := first()
	if not f.is_empty() and have(f.want, sim) < 1 and hold.get("k", "") != f.want:
		f.wait += dt
		if f.wait > 5.0:
			_other(f, sim)
	clients = clients.filter(func(c: Dictionary) -> bool: return c.state != "leave" or not c.path.is_empty())


# Al entrar mira la carta.
func _decide(c: Dictionary) -> void:
	c.pay = price[c.want] * (4 if c.vip else 1)
	if not c.vip and price[c.want] > c.max:
		_leave(c, "¿%s? ¡Qué caro!" % Sim.euros(price[c.want]), "")
	elif queue().size() >= MAX_QUEUE:
		_leave(c, "Uf, cuánta cola", "")
	else:
		c.state = "queue"


# No queda lo que quería: se lleva otra cosa que pueda pagar, o se va.
func _other(c: Dictionary, sim: Sim) -> void:
	c.wait = 0.0
	var list := known.filter(func(k: String) -> bool: return have(k, sim) > 0 and price[k] <= maxi(c.max, PRODUCTS[k].price))
	if list.is_empty() or rng.randf() < 0.35:
		sim.stats.lost += 1
		sim.today.lost += 1
		_leave(c, "Pues sin %s, nada" % PRODUCTS[c.want].short, "angry")
		return
	c.want = list[rng.randi() % list.size()]
	c.pay = price[c.want] * (4 if c.vip else 1)
	c.say = "Bueno, pues %s" % PRODUCTS[c.want].short
	c.say_t = 3.0


func _leave(c: Dictionary, text: String, mood: String) -> void:
	c.state = "leave"
	c.mood = mood
	c.say = text
	c.say_t = 3.0
	c.path = [AT + Vector3(0.75 * c.side, 0, 2.6), AT + Vector3(0.45 * c.side, 0, 0.0), Vector3(AT.x + 0.8 * c.side, 0, 19.8), Vector3(AT.x + 21.0 * c.side, 0, 19.8)]


func _tick_clerk(dt: float, sim: Sim) -> void:
	clerk.k = ""
	if staff.clerk < 1:
		return
	var c := first()
	if c.is_empty() or have(c.want, sim) < 1:
		clerk.t = 0.0
		return
	clerk.k = c.want
	clerk.t += dt * staff.clerk * sim.work_speed("seller")
	if clerk.t >= 2.8:
		clerk.t = 0.0
		_put(c.want, -1, sim)
		_sell(c, sim)


func _sell(c: Dictionary, sim: Sim) -> void:
	c.state = "take"
	c.t = 0.9
	c.mood = "happy"
	c.say = ["¡Qué rico!", "¡Gracias!", "Mmm, fresquito", "¡Volveré!"][rng.randi() % 4]
	c.say_t = 3.0
	sold += 1
	sim._shop_sale(c)


## Cada noche: los árboles se llenan y las máquinas acaban su bandeja.
func overnight() -> void:
	clients.clear()
	_next_client = 5.0
	for t: Dictionary in trees:
		t.ripe = RIPE
	for w in farmers:
		lemons = mini(storage(), lemons + w.load)
		w.merge({"load": 0, "state": "idle", "tree": -1, "path": []}, true)


## Sueldos del día. Quien no cobra, se va.
func pay_staff(sim: Sim) -> Dictionary:
	var out := {"paid": 0, "quit": []}
	for k: String in staff:
		for i: int in staff[k]:
			if sim.money >= STAFF[k].wage:
				sim.money -= STAFF[k].wage
				out.paid += STAFF[k].wage
			else:
				_dismiss(k, sim)
				out.quit.append(STAFF[k].name)
	return out


func _dismiss(k: String, sim: Sim) -> void:
	staff[k] -= 1
	if k == "farmer":
		var w := farmers[staff[k]]
		add_lemons(w.load, sim)
		w.merge({"load": 0, "state": "idle", "tree": -1, "path": []}, true)
	elif k == "maker":
		var w := makers[staff[k]]
		if w.n > 0:
			_put(w.k, w.n, sim)
		w.merge({"n": 0, "state": "idle", "m": -1, "path": []}, true)


# --------------------------------------------------------------- Acciones ---

func act(action: String, arg: Variant, sim: Sim) -> String:
	if action == "store_buy":
		return _buy(sim)
	if not owned:
		return "El local no es tuyo"
	match action:
		"store_tree":
			if not arg is int or arg < 0 or arg >= tree_count():
				return "Ese árbol no está"
			var n := mini(trees[arg].ripe, sim.carry_max() - sim.hands.lemons)
			if trees[arg].ripe < 1:
				return "Todavía no hay limones"
			if n < 1:
				return "No te caben más: déjalos en el cajón"
			trees[arg].ripe -= n
			sim.hands.lemons += n
			sim.stats.harvested += n
			event.emit("harvest_field", {})
		"store_drop":
			if sim.hands.lemons < 1:
				return "No llevas limones"
			add_lemons(sim.hands.lemons, sim)
			sim.hands.lemons = 0
			event.emit("drop_field", {})
		"store_tray":
			if not arg is int or arg < 0 or arg >= machine_count() or machines[arg].tray < 1:
				return "La bandeja está vacía"
			if not hold.is_empty():
				return "Tienes las manos ocupadas"
			hold = {"k": machines[arg].was, "n": machines[arg].tray}
			machines[arg].tray = 0
			event.emit("store_take", {})
		"store_shelf":
			if hold.is_empty():
				return "No llevas nada"
			_put(hold.k, hold.n, sim)
			hold = {}
			event.emit("store_put", {})
		"store_glass":
			if not PRODUCTS.has(arg) or have(arg, sim) < 1:
				return "No queda"
			if not hold.is_empty():
				return "Tienes las manos ocupadas"
			_put(arg, -1, sim)
			hold = {"k": arg, "n": 1}
			event.emit("store_take", {})
		"store_serve":
			var c := first()
			if c.is_empty():
				return "No hay nadie esperando"
			if hold.get("k", "") != c.want:
				return "Quiere %s" % PRODUCTS[c.want].short
			hold.n -= 1
			if hold.n < 1:
				hold = {}
			_sell(c, sim)
		"store_set":
			if not (arg is Array and arg.size() == 2 and arg[0] is int) or arg[0] < 0 or arg[0] >= machine_count() or not (arg[1] is String and known.has(arg[1])):
				return "Esa máquina no puede hacer eso"
			var m: Dictionary = machines[arg[0]]
			if m.product != arg[1]:
				if m.t > 0.0:  # devuelve los limones de lo que estaba a medias
					lemons += PRODUCTS[m.product].lemons
				m.product = arg[1]
				m.t = 0.0
		"store_price":
			if not (arg is Array and arg.size() == 2 and PRODUCTS.has(arg[0]) and arg[1] is int):
				return "Precio incorrecto"
			price[arg[0]] = clampi(price[arg[0]] + arg[1], 50, 3000)
		"store_recipe":
			if not PRODUCTS.has(arg) or known.has(arg):
				return "Esa receta ya la tienes"
			var why := _pay(PRODUCTS[arg].recipe, sim)
			if why != "":
				return why
			known.append(arg)
			for i in machine_count():
				if machines[i].product == "":
					machines[i].product = arg
					break
			event.emit("store_recipe", {"name": PRODUCTS[arg].name})
		"store_up":
			if not UPGRADES.has(arg) or cost(arg) < 0:
				return "Ya está al máximo"
			var why := _pay(cost(arg), sim)
			if why != "":
				return why
			up[arg] += 1
			if arg == "machine":
				# Empieza con la primera receta que no esté haciendo nadie.
				var busy := machines.map(func(m: Dictionary) -> String: return m.product)
				var free := known.filter(func(k: String) -> bool: return not busy.has(k))
				machines[up.machine].product = free[0] if not free.is_empty() else "clasica"
			event.emit("store_up", {"name": UPGRADES[arg].name})
		"store_hire":
			if not STAFF.has(arg) or staff[arg] >= STAFF[arg].max:
				return "No necesitas más gente"
			var why := _pay(STAFF[arg].hire, sim)
			if why != "":
				return why
			staff[arg] += 1
			event.emit("hired", {"name": STAFF[arg].name})
		"store_fire":
			if not STAFF.has(arg) or staff[arg] < 1:
				return "No trabaja para ti"
			_dismiss(arg, sim)
		_:
			return "Acción desconocida"
	return ""


func _pay(cents: int, sim: Sim) -> String:
	if sim.money < cents:
		return "Te faltan %s" % Sim.euros(cents - sim.money)
	sim.money -= cents
	sim.today.spent += cents
	return ""


func _buy(sim: Sim) -> String:
	if owned:
		return "Ya es tuyo"
	if not sim.flat:
		return "Primero necesitas tu casa"
	var why := _pay(COST, sim)
	if why != "":
		return why
	owned = true
	# Te traes lo que había en la mesa; quien vendía allí, vende aquí.
	add_lemons(sim.lemons, sim)
	sim.lemons = 0
	if sim.staff.seller > 0:
		sim.staff.seller = 0
		staff.clerk = 1
	# Las parcelas vacías desaparecen; los limoneros los cortas tú, o los dejas.
	for q in sim.plots:
		if not q.planted:
			q.owned = false
	sim._orchard_gone()
	sim.customers.clear()
	sim._start_move()
	event.emit("store_open", {})
	return ""


# --------------------------------------------------------------- Guardado ---

const SAVED: Array[String] = ["owned", "lemons", "stock", "price", "known", "up", "staff", "machines", "trees", "sold", "placed"]


func to_dict() -> Dictionary:
	var d := {}
	for k in SAVED:
		d[k] = get(k).duplicate(true) if get(k) is Dictionary or get(k) is Array else get(k)
	# Lo que está de camino no se pierde.
	for w in farmers:
		d.lemons += w.load
	for w in makers + ([hold] as Array):
		if w.get("n", 0) > 0 and w.k != "clasica":
			d.stock[w.k] += w.n
	return d


func from_dict(d: Variant) -> void:
	if not d is Dictionary:
		return
	for k in SAVED:
		if typeof(d.get(k)) != typeof(get(k)):
			continue
		match k:
			"stock", "price", "up", "staff":
				for n: String in get(k):
					if d[k].get(n) is int:
						get(k)[n] = maxi(0, d[k][n])
			"known":
				known = ["clasica"] + d.known.filter(func(v: Variant) -> bool: return v is String and v != "clasica" and PRODUCTS.has(v))
			"machines", "trees":
				for i in mini(d[k].size(), get(k).size()):
					if d[k][i] is Dictionary:
						get(k)[i].merge(d[k][i], true)
			_:
				set(k, d[k])
	placed = placed.filter(func(v: Variant) -> bool: return v is String and Sim.MOVE.has(v)) if d.get("placed") is Array else Sim.MOVE.keys()
	for k: String in up:
		up[k] = mini(up[k], UPGRADES[k].cost.size())
	for k: String in staff:
		staff[k] = mini(staff[k], STAFF[k].max)
	for m: Dictionary in machines:
		if not known.has(m.product):
			m.product = ""
