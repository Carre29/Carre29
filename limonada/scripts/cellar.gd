class_name Cellar
extends RefCounted
## Reglas del sótano: macetas, cruces, pedidos secretos y policía.
## Igual que Sim, no sabe nada de gráficos. Sim la hace avanzar y le pasa las acciones.
## Todas las plantas son inventadas.

signal event(kind: String, data: Dictionary)

# price: lo que pagan por bolsita, en céntimos. cred: entregas necesarias para que te vendan la semilla.
const PLANTS := {
	"azul": {"name": "Nube Azul", "fx": "Flotas a un palmo del suelo", "price": 800, "grow": 50.0, "seed": 200, "cred": 0},
	"verde": {"name": "Risa Verde", "fx": "Te ríes hasta de las facturas", "price": 1100, "grow": 60.0, "seed": 300, "cred": 0},
	"roja": {"name": "Luna Roja", "fx": "Solo puedes hablar cantando", "price": 1500, "grow": 70.0, "seed": 500, "cred": 3},
	"oro": {"name": "Oro Lento", "fx": "Lo ves todo a cámara lenta", "price": 2000, "grow": 80.0, "seed": 800, "cred": 7},
	"globo": {"name": "Globo Loco", "fx": "Te ríes y sales volando", "price": 2600, "grow": 80.0, "from": ["azul", "verde"]},
	"opera": {"name": "Ópera Celeste", "fx": "Cantas ópera a tres metros de altura", "price": 3000, "grow": 85.0, "from": ["azul", "roja"]},
	"karaoke": {"name": "Karaoke Salvaje", "fx": "Nadie puede quitarte el micrófono", "price": 3300, "grow": 85.0, "from": ["verde", "roja"]},
	"pluma": {"name": "Pluma Eterna", "fx": "Caes... pero tardas una hora", "price": 3700, "grow": 90.0, "from": ["azul", "oro"]},
	"siesta": {"name": "Siesta Feliz", "fx": "Duermes diez minutos, parecen diez días", "price": 4000, "grow": 90.0, "from": ["verde", "oro"]},
	"eco": {"name": "Eco Dorado", "fx": "Todo lo que dices se repite, bonito", "price": 4500, "grow": 95.0, "from": ["roja", "oro"]},
	# La que el abuelo nunca terminó: hacen falta las cuatro páginas de su diario.
	"sol": {"name": "Sol de Limón", "fx": "Brillas y calientas como un sol", "price": 9000, "grow": 120.0, "from": ["karaoke", "siesta"], "secret": true},
}
const MARKET := {
	"bags": {"name": "10 bolsitas", "cost": [300], "stock": true},
	"pot": {"name": "Otra maceta", "cost": [1500, 2500, 4000, 6000, 9000, 13000]},
	"packet": {"name": "Sobre de semillas sorpresa", "cost": [1500], "stock": true},
	"washer": {"name": "Sala de blanqueo", "cost": [18000, 25000, 40000], "cred": 5},
	"room": {"name": "Ampliar el sótano (8 macetas)", "cost": [30000, 50000]},
	"helper": {"name": "Ayudante (30 € al día)", "desc": "Hace de todo: planta, riega, poda, recoge y embolsa.", "cost": [15000, 25000, 40000], "cred": 6},
	"packer": {"name": "Embolsadora", "desc": "Mete las hojas en bolsitas, sola.", "cost": [12000], "cred": 4},
	"cutter": {"name": "Brazo: recoger", "desc": "Un brazo que corre por un raíl del techo. Cosecha en cuanto están listas.", "cost": [16000], "cred": 5},
	"trimmer": {"name": "Brazo: podar", "desc": "El brazo del techo poda cada planta en su momento: mejor calidad.", "cost": [14000], "cred": 5},
	"planter": {"name": "Brazo: sembrar", "desc": "El brazo del techo planta en cada maceta lo que hayas elegido.", "cost": [18000], "cred": 6},
	"runner": {"name": "Repartidor (se queda el 20 %)", "cost": [15000], "cred": 7},
	"sack": {"name": "Bolsa de deporte (llevas 40)", "cost": [8000], "cred": 4},
	"lamp": {"name": "Luces de cultivo", "desc": "Cada nivel, las plantas crecen un 40 % más rápido.", "cost": [12000, 25000, 45000]},
	"drip": {"name": "Riego automático", "desc": "Tubos a cada maceta. No hay que regar nunca más.", "cost": [15000]},
	"fan": {"name": "Ventiladores", "desc": "Con aire salen más flores: una hoja más por planta y nivel.", "cost": [13000, 30000]},
	"rack": {"name": "Estanterías más grandes", "desc": "Caben muchas más hojas y bolsas antes de que se pare todo.", "cost": [8000, 20000]},
	"phone": {"name": "Móvil de segunda mano", "cost": [5000]},
}
# pay: multiplicador. Cuanto más a la vista, mejor pagan.
const PLACES := [
	{"name": "Detrás de la casa", "pos": Vector3(-2.0, 0, -14.2), "from": Vector3(-20, 0, -14.2), "pay": 1.0, "face": 0.0},
	{"name": "En la verja de atrás", "pos": Vector3(9.0, 0, -13.6), "from": Vector3(24, 0, -13.6), "pay": 1.15, "face": -PI / 2},
	{"name": "Detrás de Hogar y Vasos", "pos": Vector3(32.3, 0, -2.0), "from": Vector3(32.3, 0, -21), "pay": 1.2, "face": 0.0},
	{"name": "Al lado del coche naranja", "pos": Vector3(-8.6, 0, 9.95), "from": Vector3(-22, 0, 9.95), "pay": 1.5, "face": PI},
	{"name": "Al otro lado de la calle", "pos": Vector3(-8.0, 0, 19.7), "from": Vector3(-23, 0, 19.7), "pay": 1.4, "face": PI},
	{"name": "En la farola de Hogar y Vasos", "pos": Vector3(30.6, 0, 9.3), "from": Vector3(51, 0, 9.3), "pay": 1.6, "face": PI},
]
# Clientes con historia. steps: [planta, cuántas, lo que te dicen]. Al acabar, un favor y una página del diario.
const STORY := {
	"paquita": {"name": "Doña Paquita", "look": "madre", "gift": "Vigila la calle desde su balcón: pasa la mitad de policías", "steps": [
		["verde", 2, "Es para el bingo de los jueves. Allí no se ríe nadie desde 2009."],
		["siesta", 2, "Mi marido ronca. Si va a roncar, que al menos lo disfrute."],
		["globo", 3, "La excursión del centro de mayores. Queremos ver el pueblo desde arriba."]],
		"page": "«Paquita me guardó el secreto cuarenta años. A cambio, solo me pidió reírse.»"},
	"rulo": {"name": "Rulo", "look": "kenji", "gift": "Habla bien de ti: todos los pedidos pagan un 15 % más", "steps": [
		["roja", 2, "Mi grupo necesita un cantante. Yo soy el batería, pero algo habrá que hacer."],
		["opera", 2, "Tenemos concierto en la plaza y el escenario es muy bajo."],
		["karaoke", 3, "Nos ha llamado una discográfica. Ahora o nunca."]],
		"page": "«El Karaoke Salvaje es media receta. La mitad ruidosa.»"},
	"fermin": {"name": "Don Fermín", "look": "jordi", "gift": "Te enseña a podar: las plantas crecen un 25 % más rápido", "steps": [
		["azul", 3, "Di clase de física treinta años. Quiero comprobar una cosa sobre la gravedad."],
		["pluma", 2, "Mis cálculos dicen que caeré en una hora. Traeré un libro."],
		["eco", 2, "Conocí a tu abuelo. Le gustaba oírse hablar. Le gustaba oírse hablar."]],
		"page": "«La Siesta Feliz es la otra media. La mitad tranquila.»"},
	"alcaldesa": {"name": "La alcaldesa", "look": "mei", "gift": "Hace una llamada: las multas se quedan en la mitad", "steps": [
		["oro", 2, "Usted no me ha visto. El pleno de hoy dura seis horas y quiero que se note menos."],
		["eco", 3, "Es para mi discurso. Así el aplauso parecerá más largo."],
		["siesta", 4, "Para la oposición. No haga preguntas."]],
		"page": "«Juntas hacen el Sol de Limón. Nunca me atreví a plantarlo. Si lo consigues... avísame.»"},
	"abuelo": {"name": "Un señor con gafas de sol", "look": "abuelo", "gift": "Se queda por aquí: todos los pedidos pagan un 25 % más", "steps": [
		["sol", 1, "He olido limones desde la playa. ¿Es lo que creo que es?"]], "page": ""},
}
const STORY_AFTER := 3  # entregas
const STORY_PAY := 1.6
const HELP_TIME := 2.0
const HELP_WAGE := 3000
# Calidad: 0 normal, 1 buena, 2 perfecta. Un punto por no dejarla seca y otro por podarla.
const QUALITY_PAY := 0.25
const DRY_LIMIT := 10.0  # segundos sin agua que aguanta sin perder calidad
const TRIM_FROM := 0.35
const TRIM_TO := 0.9
# Sobres: probabilidad de cada una de las tres cartas.
const SHINY_CHANCE := 0.05
const NEW_CHANCE := 0.12
const SHINY_SURE := 12  # sobres sin brillante, como mucho
const SHINY_PAY := 1.1
# Sala de blanqueo: cada máquina limpia esto por segundo, sola, mientras quede dinero dentro.
const WASH_SPEED := 300
# Cintas del abuelo: dónde están, qué cuentan y una pista. Cada una esconde un número de la caja fuerte.
const TAPES := [
	{"name": "Cinta 1", "hint": "«Me sentaba a verlos pasar, y lo que se caía, se quedaba debajo.»", "text": "«Probando, probando. Hoy he vendido mi primera limonada. A un señor que solo quería preguntar la hora.»"},
	{"name": "Cinta 2", "hint": "«Encima de lo azul, donde guardo lo que no quiero que tu abuela encuentre.»", "text": "«Le he dicho a tu abuela que en el trastero hay humedades. Lleva doce años sin entrar. Funciona de maravilla.»"},
	{"name": "Cinta 3", "hint": "«Detrás de Hogar y Vasos. Allí me fiaban los vasos y la compañía.»", "text": "«Hoy he flotado por primera vez. He roto una lámpara. Le he echado la culpa al gato. No tenemos gato.»"},
	{"name": "Cinta 4", "hint": "«Cruzando la calle, junto a lo rojo que nunca apaga nada.»", "text": "«El policía nuevo me ha preguntado qué llevo en la bolsa. Le he dicho que la compra. Me ha pedido la receta.»"},
	{"name": "Cinta 5", "hint": "«Abajo, detrás de la escalera. El último escalón guarda el último número.»", "text": "«Si escuchas esto es que has bajado hasta el final. Detrás del cuadro hay algo para ti. Riega con cariño.»"},
]
const SAFE_CASH := 50000
const PACKER_TIME := 2.5
const RUN_TIME := 14.0  # lo que tarda el repartidor en cada pedido
const RUN_CUT := 0.2
const HELP_KEEP := 4  # hojas de cada planta que ni ayudantes ni máquina embolsan, para cruces
const HELP_LEAVES := 40
const HELP_BAGS := 15  # bolsas de cada planta que llega a guardar
const BULK_PAY := 0.75
const YIELD := 3
const ARM_TIME := {"pick": 1.7, "trim": 1.2, "plant": 1.5}  # segundos, contando el viaje
const ARM_NEEDS := {"pick": "cutter", "trim": "trimmer", "plant": "planter"}
const BAG_PACK := 10  # bolsitas que compran solos cuando se acaban
const LEAF_CARRY := 12  # hojas que te caben encima
const CARRY := 10  # bolsas que te puedes llevar encima...
const CARRY_BIG := 40  # ...y con la bolsa de deporte
const TAKE_TIME := 1.0
const SHOW_TIME := 9.0  # lo prueba allí mismo, y se nota
const DRY_TIME := 45.0
const CROSS_LEAVES := 2
const LAUNDER := 500  # céntimos sucios que limpia cada limonada servida
const OFFER_TIME := 150.0
const DELIVER_TIME := 240.0
const MAX_ORDERS := 3
const COP_SIGHT := 12.0
const COP_SPEED := 1.25

var rng: RandomNumberGenerator
var cash := 0  # dinero sucio
var bags_empty := 10
var seeds := {"azul": 2}
var leaves := {}
var bags := {}
var known: Array = ["azul"]
var delivered := 0
var up := {"pot": 0, "lamp": 0, "drip": 0, "phone": 0, "room": 0, "helper": 0, "sack": 0, "packer": 0, "cutter": 0, "washer": 0, "runner": 0, "fan": 0, "rack": 0, "trimmer": 0, "planter": 0}
var quality := {}  # calidad media de lo que tienes de cada planta
var packets := 0
var packs_dry := 0  # sobres seguidos sin brillante
var shiny := {}  # plantas brillantes encontradas
var wash := {"amount": 0, "t": 0.0, "done": 0}  # céntimos dentro, resto y lo limpiado en esta tanda
var tapes := {}
var safe_open := false  # y con ella, la regadera dorada
var machines := {"packer": true, "cutter": true, "runner": true, "trimmer": true, "planter": true, "arm": true}  # encendidas o apagadas
var story := {}  # pasos hechos de cada cliente de STORY
var rival: Rival = null  # quién manda en cada zona
var stats := {"planted": 0, "picked": 0, "packed": 0, "failed": 0, "caught": 0, "laundered": 0}
var pots: Array = []

# No se guardan: los pedidos y el policía vuelven a aparecer solos.
var orders: Array[Dictionary] = []
var leaving: Array[Dictionary] = []  # compradores que ya se van
var cop := {}
var _next_order := 8.0
var _next_cop := 60.0
var _next_id := 1
var _next_story := 40.0
var _next_bulk := 60.0
var helpers: Array[Dictionary] = []  # {kind, pot, plant, t}: qué hace cada ayudante
var _no_bags := false
var runner := {"id": -1, "t": 0.0, "qty": 0, "plant": ""}  # pedido que lleva
var helper_speed := 1.0  # según su nivel; lo pone Sim
var packer_t := 0.0  # cuánto lleva con la bolsa de ahora; 0 si está parada
var arms: Array[Dictionary] = []  # un brazo por sala: {pot, kind, t}


func _init(random: RandomNumberGenerator = null) -> void:
	rng = random if random else RandomNumberGenerator.new()
	for i in 24:
		pots.append({"plant": "", "growth": 0.0, "water": 0.0, "want": "", "dry": 0.0, "trim": false})
	for i in 3:
		arms.append({"pot": -1, "kind": "", "t": 0.0})
		helpers.append({"kind": "", "pot": -1, "plant": "", "t": 0.0})


## Hojas que salen de cada planta.
func harvest_size() -> int:
	return YIELD + up.fan


func leaves_max() -> int:
	return HELP_LEAVES * (1 + up.rack)


func bags_max() -> int:
	return (HELP_BAGS + 10 * up.room) * (1 + up.rack)


## Por qué están parados el ayudante y las máquinas, o "" si no les falta nada.
func stopped() -> String:
	var ripe := pots.slice(0, pot_count()).filter(func(p: Dictionary) -> bool: return p.plant != "" and p.growth >= 1.0)
	if not ripe.is_empty() and ripe.all(func(p: Dictionary) -> bool: return leaves.get(p.plant, 0) >= leaves_max()):
		return "Faltan bolsitas" if bags_empty < 1 else "La estantería está llena"
	return ""


func pot_count() -> int:
	return 2 + up.pot + 8 * up.room


## ¿Ha terminado la historia de ese cliente? Cada uno deja un favor para siempre.
func friend(who: String) -> bool:
	return story.get(who, 0) >= STORY[who].steps.size()


## Páginas del diario del abuelo que has encontrado.
func pages() -> Array[String]:
	var out: Array[String] = []
	for k: String in STORY:
		if STORY[k].page != "" and friend(k):
			out.append(STORY[k].page)
	return out


## ¿Conoces la receta de un cruce? La secreta se aprende con el diario.
func recipe_known(plant: String) -> bool:
	return PLANTS[plant].has("from") and (known.has(plant) or (PLANTS[plant].has("secret") and pages().size() == 4))


# ---------------------------------------------------------------- Avance ---

func tick(dt: float, tempting := false) -> void:
	for p: Dictionary in pots:
		if p.plant == "" or p.growth >= 1.0:
			continue
		p.water = 1.0 if up.drip > 0 else maxf(0.0, p.water - dt / (DRY_TIME * (2.0 if safe_open else 1.0)))
		if p.water <= 0.0 and p.growth > 0.0:
			p.dry += dt
		if p.water > 0.0:
			p.growth = minf(1.0, p.growth + dt * (1.0 + 0.4 * up.lamp + (0.1 if up.lamp > 0 else 0.0)) * (1.25 if friend("fermin") else 1.0) / PLANTS[p.plant].grow)
	_tick_orders(dt)
	_tick_story(dt)
	_tick_bulk(dt)
	# Sin bolsitas se para todo: las compran ellos con dinero sucio.
	if bags_empty < 1 and (up.helper > 0 or (up.packer > 0 and machines.packer)) and cash >= MARKET.bags.cost[0] and not leaves.is_empty():
		cash -= MARKET.bags.cost[0]
		bags_empty += BAG_PACK
	for i: int in up.helper:
		_tick_helper(helpers[i], dt * helper_speed)
	_tick_machines(dt)
	_tick_runner(dt)
	for l in leaving:
		l.t -= dt
		if l.t <= 0.0:
			l.pos = l.pos.move_toward(l.to, (0.5 if l.plant == "oro" else 1.8) * dt)
	leaving = leaving.filter(func(l: Dictionary) -> bool: return l.pos != l.to)
	# Con la jarra especial a la vista, la policía pasa más.
	_tick_cop(dt * (1.6 if tempting and cop.is_empty() else 1.0))


func _tick_orders(dt: float) -> void:
	if stats.picked > 0 and orders.filter(func(o: Dictionary) -> bool: return o.get("who", "") == "").size() < MAX_ORDERS:
		_next_order -= dt
		if _next_order <= 0.0:
			_next_order = rng.randf_range(35, 65)
			_new_order()
	for o in orders:
		# Los clientes con historia no tienen prisa hasta que les dices que sí.
		if o.accepted or o.get("who", "") == "" or o.who == "mayorista":
			o.t -= dt
		if o.accepted:
			var spot: Vector3 = PLACES[o.place].pos
			var there: bool = o.pos == spot
			o.pos = o.pos.move_toward(spot, 2.0 * dt)
			if not there and o.pos == spot:
				event.emit("arrived", {"name": PLACES[o.place].name})
		if o.t <= 0.0:
			if o.accepted:
				stats.failed += 1
				_send_away(o, 0.0, false)
				event.emit("order_failed", {"name": PLACES[o.place].name})
	orders = orders.filter(func(o: Dictionary) -> bool: return o.t > 0.0)


func _send_away(o: Dictionary, wait: float, happy: bool) -> void:
	leaving.append({"id": o.id, "pos": o.pos, "to": PLACES[o.place].from, "place": o.place, "look": o.look, "plant": o.plant if happy else "", "t": wait, "happy": happy, "who": o.get("who", "")})


func _new_order() -> void:
	# Solo piden plantas que ya sabes cultivar.
	var plant: String = known[rng.randi() % known.size()]
	var qty := rng.randi_range(1, clampi(1 + delivered / 3, 1, 4))
	# Cada comprador, en un sitio distinto. Las primeras entregas, en los más tranquilos.
	var free := range(3 if delivered < 2 else PLACES.size()).filter(func(i: int) -> bool: return not _busy(i) and not (rival and rival.closed(i)))
	if free.is_empty():
		return
	var place: int = free[0] if delivered < 2 else free[rng.randi() % free.size()]
	var pay := int(PLANTS[plant].price * qty * PLACES[place].pay * (rival.pay(place) if rival else 1.0) * _bonus() * rng.randf_range(0.95, 1.25) / 50.0) * 50
	orders.append({"id": _next_id, "plant": plant, "qty": qty, "place": place, "pay": pay,
		"accepted": false, "t": OFFER_TIME, "pos": PLACES[place].from, "look": rng.randi()})
	_next_id += 1
	event.emit("order", {"text": "%d × %s" % [qty, PLANTS[plant].name]})


func _bonus() -> float:
	return (1.15 if friend("rulo") else 1.0) * (1.25 if friend("abuelo") else 1.0)


# De uno en uno: primero quien pide algo que ya sabes hacer.
func _tick_story(dt: float) -> void:
	if delivered < STORY_AFTER or orders.any(func(o: Dictionary) -> bool: return STORY.has(o.get("who", ""))):
		return
	_next_story -= dt
	if _next_story > 0.0:
		return
	_next_story = rng.randf_range(50, 90)
	var ready: Array[String] = []
	for k: String in STORY:
		if friend(k) or (k == "abuelo" and not known.has("sol")):
			continue
		if known.has(STORY[k].steps[story.get(k, 0)][0]):
			ready.append(k)
	if ready.is_empty():
		return
	var who: String = ready[rng.randi() % ready.size()]
	var step: Array = STORY[who].steps[story.get(who, 0)]
	_add_order(who, step[0], step[1], [0, 1, 2], int(PLANTS[step[0]].price * step[1] * STORY_PAY / 50.0) * 50)


# El mayorista: muchas bolsas de golpe, más baratas. Hace falta la bolsa de deporte.
func _tick_bulk(dt: float) -> void:
	if up.sack < 1 or orders.any(func(o: Dictionary) -> bool: return o.get("who", "") == "mayorista"):
		return
	_next_bulk -= dt
	if _next_bulk > 0.0:
		return
	_next_bulk = rng.randf_range(110, 170)
	var plant: String = known[rng.randi() % known.size()]
	var qty := rng.randi_range(4, 6 + 4 * up.room) * 2
	_add_order("mayorista", plant, qty, [0, 2], int(PLANTS[plant].price * qty * BULK_PAY * _bonus() / 50.0) * 50)


func _add_order(who: String, plant: String, qty: int, places: Array, pay: int) -> void:
	var free := places.filter(func(i: int) -> bool: return not _busy(i))
	if free.is_empty():
		_next_story = maxf(_next_story, 10.0)
		_next_bulk = maxf(_next_bulk, 10.0)
		return
	var place: int = free[rng.randi() % free.size()]
	orders.append({"id": _next_id, "plant": plant, "qty": qty, "place": place, "pay": pay, "who": who,
		"accepted": false, "t": OFFER_TIME * (1.5 if who == "mayorista" else 1.0), "pos": PLACES[place].from, "look": rng.randi()})
	_next_id += 1
	event.emit("order", {"text": "%d × %s" % [qty, PLANTS[plant].name], "who": who_name(who)})


static func who_name(who: String) -> String:
	return "El mayorista" if who == "mayorista" else STORY[who].name if STORY.has(who) else ""


# ------------------------------------------------------------- Ayudantes ---
# Hacen lo repetitivo. Qué se planta en cada maceta lo decides tú (want).

func _tick_helper(h: Dictionary, dt: float) -> void:
	h.t -= dt
	if h.t > 0.0:
		return
	if h.kind != "":
		_help(h)
		h.kind = ""
	var job := _help_job()
	h.merge(job, true)
	h.t = 0.6 if h.kind == "" else 1.1 if h.kind == "trim" else HELP_TIME


# Las máquinas solo hacen una cosa cada una: embolsar o cortar. Plantar y regar, no.
func _tick_machines(dt: float) -> void:
	var job := _pack_job(HELP_KEEP) if up.packer > 0 and machines.packer else {"kind": ""}
	if job.kind == "":
		packer_t = 0.0
	else:
		packer_t += dt
		if packer_t >= PACKER_TIME:
			packer_t = 0.001
			_add(leaves, job.plant, -1)
			bags_empty -= 1
			_add(bags, job.plant, 1)
			stats.packed += 1
	for i: int in 1 + up.room:
		_tick_arm(i, dt)


## ¿Hay brazo? Cada compra le enseña una tarea más.
func has_arm() -> bool:
	return up.cutter + up.trimmer + up.planter > 0


func _needs_trim(i: int) -> bool:
	var p: Dictionary = pots[i]
	return p.plant != "" and not p.trim and p.growth > TRIM_FROM + 0.02 and p.growth < TRIM_TO


func _needs_seed(i: int) -> bool:
	return pots[i].plant == "" and pots[i].want != "" and _can_seed(pots[i].want)


func _needs_pick(i: int) -> bool:
	return pots[i].plant != "" and pots[i].growth >= 1.0 and leaves.get(pots[i].plant, 0) < leaves_max()


func _arm_can(kind: String, i: int) -> bool:
	return up[ARM_NEEDS[kind]] > 0 and (_needs_pick(i) if kind == "pick" else _needs_trim(i) if kind == "trim" else _needs_seed(i))


# El brazo de una sala va de maceta en maceta haciendo lo que sepa hacer.
func _tick_arm(room: int, dt: float) -> void:
	var a := arms[room]
	if not machines.arm:
		a.pot = -1
		return
	if a.pot >= 0:
		a.t += dt
		if not _arm_can(a.kind, a.pot):
			a.pot = -1  # alguien se ha adelantado
		elif a.t >= ARM_TIME[a.kind]:
			match a.kind:
				"pick": _harvest_to_rack(pots[a.pot])
				"trim": pots[a.pot].trim = true
				"plant": _help({"kind": "plant", "pot": a.pot, "plant": pots[a.pot].want})
			a.pot = -1
	if a.pot < 0:
		for kind: String in ARM_TIME:
			for i in range(room * 8, mini(room * 8 + 8, pot_count())):
				if _arm_can(kind, i) and not helpers.any(func(o: Dictionary) -> bool: return o.kind != "" and o.pot == i):
					a.merge({"pot": i, "kind": kind, "t": 0.0}, true)
					return


## Lo que sale limpio en este rato, en céntimos. Sim lo ingresa en el banco.
func wash_step(dt: float) -> int:
	if wash.amount <= 0:
		return 0
	wash.t += dt * WASH_SPEED * up.washer
	# De euro en euro, para que se vea subir el saldo.
	var out := mini(wash.amount, int(wash.t / 100.0) * 100)
	if out <= 0:
		return 0
	wash.t -= out
	return _wash_out(out)


func _wash_out(out: int) -> int:
	wash.amount -= out
	wash.done += out
	stats.laundered += out
	if wash.amount <= 0:
		event.emit("washed", {"amount": wash.done})
		wash.merge({"t": 0.0, "done": 0}, true)
	return out


## 0, 1 o 2 según cómo se ha cuidado la planta.
static func grade(p: Dictionary) -> int:
	return int(p.dry < DRY_LIMIT) + int(p.trim)


static func grade_name(q: float) -> String:
	return "perfecta" if q > 1.6 else "buena" if q > 0.6 else "normal"


# La calidad es la media de todo lo que tienes de esa planta: mezclar baja o sube el nivel.
func _blend(plant: String, p: Dictionary, sim: Sim) -> void:
	var had: int = leaves.get(plant, 0) + bags.get(plant, 0) + (sim.hands.leaves.get(plant, 0) + sim.hands.bags.get(plant, 0) if sim else 0)
	quality[plant] = (quality.get(plant, 0.0) * had + grade(p) * harvest_size()) / (had + harvest_size())


## Cuánto se multiplica el precio de una planta por su calidad y por tenerla brillante.
func worth(plant: String) -> float:
	return (1.0 + QUALITY_PAY * quality.get(plant, 0.0)) * (SHINY_PAY if shiny.has(plant) else 1.0)


## Lo que pagará de verdad ese pedido con lo que tienes.
func pay_for(o: Dictionary) -> int:
	return int(o.pay * worth(o.plant) / 50.0) * 50


# Lleva los pedidos normales con lo que hay en la estantería. Los vecinos, el mayorista
# y los que ya has aceptado tú son cosa tuya. Si hay policía cerca, espera.
func _tick_runner(dt: float) -> void:
	if up.runner < 1:
		return
	if runner.id >= 0:
		var o := _order(runner.id)
		if o.is_empty():
			_add(bags, runner.plant, runner.qty)
			runner.id = -1
			return
		runner.t -= dt
		if runner.t > 0.0 or o.pos != PLACES[o.place].pos or cop_near(o.pos):
			o.t = maxf(o.t, 5.0)
			return
		var pay := int(pay_for(o) * (1.0 - RUN_CUT) / 10.0) * 10
		cash += pay
		delivered += 1
		_send_away(o, TAKE_TIME + SHOW_TIME, true)
		orders.erase(o)
		runner.id = -1
		event.emit("ran", {"amount": pay})
		return
	if not machines.runner:
		return
	for o in orders:
		if not o.accepted and o.get("who", "") == "" and bags.get(o.plant, 0) >= o.qty:
			o.accepted = true
			o.runner = true
			o.t = DELIVER_TIME
			_add(bags, o.plant, -o.qty)
			runner = {"id": o.id, "t": RUN_TIME, "qty": o.qty, "plant": o.plant}
			return


func _harvest_to_rack(p: Dictionary) -> void:
	_blend(p.plant, p, null)
	_add(leaves, p.plant, harvest_size())
	stats.picked += 1
	_learn(p.plant)
	p.merge({"plant": "", "growth": 0.0, "water": 0.0, "dry": 0.0, "trim": false}, true)


func _help_job() -> Dictionary:
	var taken := func(i: int) -> bool: return arms.any(func(a: Dictionary) -> bool: return a.pot == i) or helpers.any(func(o: Dictionary) -> bool: return o.kind != "" and o.pot == i)
	# Si se amontonan hojas, primero se embolsa; y con la estantería a tope se deja la planta en la maceta.
	var pile := _pack_job(HELP_KEEP + 8)
	if pile.kind != "":
		return pile
	for i in pot_count():
		if pots[i].plant != "" and pots[i].growth >= 1.0 and leaves.get(pots[i].plant, 0) < leaves_max() and not taken.call(i):
			return {"kind": "pick", "pot": i, "plant": pots[i].plant}
	for i in pot_count():
		if _needs_trim(i) and not taken.call(i):
			return {"kind": "trim", "pot": i, "plant": pots[i].plant}
	for i in pot_count():
		if pots[i].plant != "" and pots[i].growth < 1.0 and pots[i].water < 0.25 and not taken.call(i):
			return {"kind": "water", "pot": i, "plant": pots[i].plant}
	for i in pot_count():
		if pots[i].plant == "" and pots[i].want != "" and not taken.call(i) and _can_seed(pots[i].want):
			return {"kind": "plant", "pot": i, "plant": pots[i].want}
	return _pack_job(HELP_KEEP)


func _pack_job(over: int) -> Dictionary:
	for k: String in leaves:
		if leaves[k] > over and bags.get(k, 0) < bags_max():
			if bags_empty > 0:
				_no_bags = false
				return {"kind": "pack", "pot": -1, "plant": k}
			if not _no_bags:
				_no_bags = true
				event.emit("no_bags", {})
	return {"kind": "", "pot": -1, "plant": ""}


# Usa una semilla guardada; si no hay, compra la básica en sucio o hace el cruce si sabe la receta.
func _can_seed(plant: String) -> bool:
	if seeds.get(plant, 0) > 0:
		return true
	if PLANTS[plant].has("from"):
		return recipe_known(plant) and PLANTS[plant].from.all(func(k: String) -> bool: return leaves.get(k, 0) >= CROSS_LEAVES)
	return seed_for_sale(plant) and cash >= PLANTS[plant].seed


func _help(h: Dictionary) -> void:
	var p: Dictionary = pots[h.pot] if h.pot >= 0 else {}
	match h.kind:
		"pick":
			if p.plant != "" and p.growth >= 1.0:
				_harvest_to_rack(p)
		"water":
			p.water = 1.0
		"trim":
			if p.plant != "" and p.growth < 1.0:
				p.trim = true
		"plant":
			if p.plant == "" and _can_seed(h.plant):
				if seeds.get(h.plant, 0) < 1:
					if PLANTS[h.plant].has("from"):
						_cross(PLANTS[h.plant].from, true)
					else:
						cash -= PLANTS[h.plant].seed
						_add(seeds, h.plant, 1)
				_add(seeds, h.plant, -1)
				p.merge({"plant": h.plant, "growth": 0.0, "water": 1.0, "dry": 0.0, "trim": false}, true)
				stats.planted += 1
		"pack":
			var n := mini(3, mini(leaves.get(h.plant, 0) - HELP_KEEP, bags_empty))
			if n > 0:
				_add(leaves, h.plant, -n)
				bags_empty -= n
				_add(bags, h.plant, n)
				stats.packed += n


## Cobran al acabar el día, primero en sucio. Quien no cobra, se va.
func pay_helpers(sim: Sim) -> Dictionary:
	var out := {"paid": 0, "left": 0}
	for i: int in up.helper:
		if cash + sim.money < HELP_WAGE:
			up.helper -= 1
			out.left += 1
			continue
		var dirty := mini(cash, HELP_WAGE)
		cash -= dirty
		sim.money -= HELP_WAGE - dirty
		out.paid += HELP_WAGE - dirty
	return out


func _busy(place: int) -> bool:
	var here := func(o: Dictionary) -> bool: return o.place == place
	return orders.any(here) or leaving.any(here) or (rival != null and rival.attack.get("place", -1) == place)


func _tick_cop(dt: float) -> void:
	if cop.is_empty():
		if delivered < 2:
			return
		_next_cop -= dt
		if _next_cop <= 0.0:
			_next_cop = rng.randf_range(70, 130) * (2.0 if friend("paquita") else 1.0)
			var side := 1.0 if rng.randf() < 0.5 else -1.0
			cop = {"pos": Vector3(Sim.STREET_X * side, 0, Sim.WALK_Z + 0.35), "dir": -side}
			event.emit("cop", {})
	else:
		cop.pos.x += cop.dir * COP_SPEED * dt
		if absf(cop.pos.x) > Sim.STREET_X + 1.0:
			cop = {}


func cop_near(pos: Vector3) -> bool:
	return not cop.is_empty() and cop.pos.distance_to(pos) < COP_SIGHT


## Lo que marca el móvil para un sitio: 0 sin peligro, 1 no se puede vender.
func danger(pos: Vector3) -> float:
	return 0.0 if cop.is_empty() else clampf(1.0 - (cop.pos.distance_to(pos) - COP_SIGHT) / 18.0, 0.0, 1.0)


# Al dormir se olvidan los pedidos y las plantas regadas crecen.
func overnight() -> void:
	if runner.id >= 0:
		_add(bags, runner.plant, runner.qty)
		runner.id = -1
	orders.clear()
	leaving.clear()
	cop = {}
	_next_order = 15.0
	for p: Dictionary in pots:
		if p.plant != "" and p.growth < 1.0 and p.water > 0.0:
			p.growth = minf(1.0, p.growth + 0.5)


# -------------------------------------------------------------- Acciones ---

func pot_option(i: int, seed_pick: String) -> Dictionary:
	if i >= pot_count():
		return {"action": "", "label": "", "time": 0.0}
	var p: Dictionary = pots[i]
	if p.plant == "":
		if seed_pick == "":
			return {"action": "", "label": "Maceta vacía", "time": 0.0}
		if seeds.get(seed_pick, 0) > 0:
			return {"action": "pot_plant", "label": "Plantar %s" % PLANTS[seed_pick].name, "time": 0.8}
		return {"action": "", "label": "Falta una semilla de %s" % PLANTS[seed_pick].name, "time": 0.0}
	if p.growth >= 1.0:
		return {"action": "pot_pick", "label": "Cosechar %s" % PLANTS[p.plant].name, "time": 0.8}
	if p.water < 0.5:
		return {"action": "pot_water", "label": "Regar", "time": 0.8}
	if not p.trim and p.growth > TRIM_FROM and p.growth < TRIM_TO:
		return {"action": "pot_trim", "label": "Podar (sube la calidad)", "time": 1.0}
	return {"action": "", "label": "%s, %d %%" % [PLANTS[p.plant].name, int(p.growth * 100)], "time": 0.0}


## Devuelve "" si ha ido bien o el motivo por el que no.
func act(action: String, arg: Variant, sim: Sim) -> String:
	match action:
		"pot_plant":
			if not (arg is Array and arg.size() == 2 and _pot_ok(arg[0]) and arg[1] is String):
				return "Maceta incorrecta"
			if pots[arg[0]].plant != "" or seeds.get(arg[1], 0) < 1:
				return "Ahora no se puede"
			_add(seeds, arg[1], -1)
			pots[arg[0]].merge({"plant": arg[1], "growth": 0.0, "water": 0.0, "want": arg[1], "dry": 0.0, "trim": false}, true)
			stats.planted += 1
			event.emit("plant", {})
		"pot_want":
			if not (arg is Array and arg.size() == 2 and _pot_ok(arg[0]) and (arg[1] is String and (arg[1] == "" or PLANTS.has(arg[1])))):
				return "Maceta incorrecta"
			pots[arg[0]].want = arg[1]
		"pot_water":
			if not _pot_ok(arg) or pots[arg].plant == "":
				return "Ahora no se puede"
			pots[arg].water = 1.0
			event.emit("water", {})
		"pot_trim":
			if not _pot_ok(arg) or pots[arg].plant == "" or pots[arg].trim or pots[arg].growth <= TRIM_FROM or pots[arg].growth >= 1.0:
				return "Ahora no se puede podar"
			pots[arg].trim = true
			event.emit("trim", {})
		"open_packet":
			return _open_packet()
		"wash":
			# arg: céntimos que metes; si pides de más, entra todo lo que tengas.
			if up.washer < 1:
				return "Todavía no tienes sala de blanqueo"
			if not arg is int or arg < 1 or cash < 1:
				return "No tienes dinero sucio"
			var put := mini(arg, cash)
			cash -= put
			wash.amount += put
			event.emit("wash", {"amount": put})
		"tape":
			if not arg is int or arg < 0 or arg >= TAPES.size() or tapes.has(arg):
				return "Aquí no hay nada"
			tapes[arg] = true
			event.emit("tape", {"i": arg, "found": tapes.size()})
		"safe":
			if safe_open or tapes.size() < TAPES.size():
				return "Faltan números"
			safe_open = true
			cash += SAFE_CASH
			event.emit("safe", {})
		"pot_pick":
			if not _pot_ok(arg) or pots[arg].plant == "" or pots[arg].growth < 1.0:
				return "Todavía no está lista"
			var plant: String = pots[arg].plant
			if _count(sim.hands.leaves) + harvest_size() > LEAF_CARRY:
				return "No te caben más hojas: guárdalas en la estantería"
			var got := grade(pots[arg])
			_blend(plant, pots[arg], sim)
			_add(sim.hands.leaves, plant, harvest_size())
			pots[arg].merge({"plant": "", "growth": 0.0, "water": 0.0, "dry": 0.0, "trim": false}, true)
			stats.picked += 1
			_learn(plant)
			event.emit("harvest", {"grade": got})
		"pack":
			if not arg is String or leaf_total(arg, sim) < 1:
				return "No tienes nada que embolsar"
			if bags_empty < 1:
				return "No te quedan bolsitas"
			if carried(sim) >= carry_max():
				return "Llevas %d bolsas: guárdalas en la estantería" % carry_max()
			_add(sim.hands.leaves if sim.hands.leaves.has(arg) else leaves, arg, -1)
			bags_empty -= 1
			_add(sim.hands.bags, arg, 1)
			stats.packed += 1
			event.emit("packed", {})
		"pack_many":
			return _pack_many(arg, sim)
		"machine":
			if not arg is String or not machines.has(arg) or (not has_arm() if arg == "arm" else up[arg] < 1):
				return "No tienes esa máquina"
			machines[arg] = not machines[arg]
		"take_bag":
			# arg: planta, o [planta, cuántas]
			var want: Array = arg if arg is Array and arg.size() == 2 and arg[1] is int and arg[1] > 0 else [arg, 1]
			if not want[0] is String or bags.get(want[0], 0) < 1:
				return "No quedan bolsas de esa planta"
			if carried(sim) >= carry_max():
				return "No puedes llevar más de %d bolsas" % carry_max()
			var n := mini(want[1], mini(bags[want[0]], carry_max() - carried(sim)))
			_add(bags, want[0], -n)
			_add(sim.hands.bags, want[0], n)
			event.emit("take_bag", {})
		"store_bags":
			if sim.hands.bags.is_empty():
				return "No llevas bolsas"
			for k: String in sim.hands.bags:
				_add(bags, k, sim.hands.bags[k])
			sim.hands.bags = {}
			event.emit("take_bag", {})
		"store_leaves":
			if sim.hands.leaves.is_empty():
				return "No llevas hojas"
			for k: String in sim.hands.leaves:
				_add(leaves, k, sim.hands.leaves[k])
			sim.hands.leaves = {}
			event.emit("take_bag", {})
		"cross":
			return _cross(arg)
		"market_cart":
			return _market_cart(arg, sim)
		"market":
			return _market(arg, sim)
		"accept":
			var o := _order(arg)
			if o.is_empty() or o.accepted:
				return "Ese pedido ya no está"
			o.accepted = true
			o.t = DELIVER_TIME
			event.emit("accepted", {"name": PLACES[o.place].name})
		"reject":
			var o := _order(arg)
			if o.is_empty() or o.accepted:
				return "Ese pedido ya no está"
			orders.erase(o)
		"deliver":
			return _deliver(arg, sim)
		_:
			return "Acción desconocida"
	return ""


static func carried(sim: Sim) -> int:
	return _count(sim.hands.bags)


func carry_max() -> int:
	return CARRY_BIG if up.sack > 0 else CARRY


static func _count(d: Dictionary) -> int:
	var n := 0
	for k: String in d:
		n += d[k]
	return n


## Hojas de una planta entre las que llevas y las de la estantería.
func leaf_total(plant: String, sim: Sim) -> int:
	return leaves.get(plant, 0) + sim.hands.leaves.get(plant, 0)


## Cuántas bolsas de esa planta faltan por coger para los pedidos aceptados.
func bags_needed(plant: String, sim: Sim) -> int:
	var n := 0
	for o in orders:
		if o.accepted and o.plant == plant and not o.has("runner"):
			n += o.qty
	return maxi(0, n - sim.hands.bags.get(plant, 0))


func _pot_ok(i: Variant) -> bool:
	return i is int and i >= 0 and i < pot_count()


func _order(id: Variant) -> Dictionary:
	for o in orders:
		if id is int and o.id == id:
			return o
	return {}


static func _add(d: Dictionary, k: String, n: int) -> void:
	d[k] = d.get(k, 0) + n
	if d[k] <= 0:
		d.erase(k)


func _learn(plant: String) -> void:
	if not known.has(plant):
		known.append(plant)
		event.emit("discovered", {"name": PLANTS[plant].name, "fx": PLANTS[plant].fx})


## Planta que sale al cruzar dos, o "" si no combinan.
static func hybrid(a: String, b: String) -> String:
	for k: String in PLANTS:
		if PLANTS[k].has("from") and PLANTS[k].from.has(a) and PLANTS[k].from.has(b) and a != b:
			return k
	return ""


func _cross(arg: Variant, quiet := false) -> String:
	if not (arg is Array and arg.size() == 2 and arg[0] is String and arg[1] is String):
		return "Elige dos plantas"
	var result := hybrid(arg[0], arg[1])
	if result == "":
		return "Esas dos no combinan"
	if PLANTS[result].has("secret") and not recipe_known(result):
		return "Casi... pero falta algo. Quizá el abuelo lo dejó escrito"
	for k: String in arg:
		if leaves.get(k, 0) < CROSS_LEAVES:
			return "Necesitas %d hojas de cada planta en la estantería" % CROSS_LEAVES
	for k: String in arg:
		_add(leaves, k, -CROSS_LEAVES)
	_add(seeds, result, 2)
	if not quiet:
		event.emit("crossed", {"name": PLANTS[result].name if known.has(result) else "una semilla desconocida"})
	return ""


# Tres cartas: semillas corrientes, una planta que no conoces o una brillante.
func _open_packet() -> String:
	if packets < 1:
		return "No tienes sobres"
	packets -= 1
	packs_dry += 1
	var cards := []
	var all: Array = PLANTS.keys().filter(func(k: String) -> bool: return not PLANTS[k].has("secret"))
	var plain := all.filter(func(k: String) -> bool: return known.has(k) or seed_for_sale(k))
	for i in 3:
		var no_shiny := all.filter(func(k: String) -> bool: return not shiny.has(k))
		var fresh := all.filter(func(k: String) -> bool: return not known.has(k) and not seeds.has(k))
		var card := {"plant": plain[rng.randi() % plain.size()], "n": rng.randi_range(1, 2), "kind": ""}
		if not no_shiny.is_empty() and (rng.randf() < SHINY_CHANCE or (i == 2 and packs_dry >= SHINY_SURE)):
			card = {"plant": no_shiny[rng.randi() % no_shiny.size()], "n": 2, "kind": "shiny"}
			shiny[card.plant] = true
			packs_dry = 0
		elif not fresh.is_empty() and rng.randf() < NEW_CHANCE:
			card = {"plant": fresh[rng.randi() % fresh.size()], "n": 1, "kind": "new"}
		_add(seeds, card.plant, card.n)
		cards.append(card)
	event.emit("packet", {"cards": cards})
	return ""


func seed_for_sale(plant: String) -> bool:
	return PLANTS[plant].has("seed") and delivered >= PLANTS[plant].cred


## Por qué todavía no se vende algo del mercado, o "" si ya se puede.
func locked(item: String) -> String:
	if delivered < MARKET[item].get("cred", 0):
		return "Haz %d entregas" % MARKET[item].cred
	if item == "room" and up.pot < MARKET.pot.cost.size():
		return "Llena antes el sótano de macetas"
	return ""


## Precio de un artículo del mercado o de una semilla ("seed:azul"). -1 si no se vende.
func cost(item: String) -> int:
	if item.begins_with("seed:"):
		var k := item.trim_prefix("seed:")
		return PLANTS[k].seed if PLANTS.has(k) and seed_for_sale(k) else -1
	if not MARKET.has(item):
		return -1
	if MARKET[item].has("stock"):
		return MARKET[item].cost[0]
	if locked(item) != "":
		return -1
	return MARKET[item].cost[up[item]] if up[item] < MARKET[item].cost.size() else -1


# Se paga primero con el dinero sucio y, si no llega, con el limpio.
func _market(item: Variant, sim: Sim, quiet := false) -> String:
	if not item is String:
		return "Ese producto no existe"
	var c := cost(item)
	if c < 0:
		return "Eso no está a la venta"
	if cash + sim.money < c:
		return "Te faltan %s" % Sim.euros(c - cash - sim.money)
	var dirty := mini(cash, c)
	cash -= dirty
	sim.money -= c - dirty
	sim.today.spent += c - dirty
	if item.begins_with("seed:"):
		_add(seeds, item.trim_prefix("seed:"), 1)
	elif item == "bags":
		bags_empty += 10
	elif item == "packet":
		packets += 1
	else:
		up[item] += 1
	if not quiet:
		event.emit("market", {"phone": item == "phone"})
	return ""


## Total de un carrito {artículo: cantidad}, o -1 si pide algo imposible.
func cart_total(cart: Dictionary) -> int:
	var total := 0
	for item: Variant in cart:
		if not item is String or not cart[item] is int or cart[item] < 1 or cart[item] > 99 or cost(item) < 0:
			return -1
		if item.begins_with("seed:") or MARKET[item].has("stock"):
			total += cost(item) * cart[item]
			continue
		if up[item] + cart[item] > MARKET[item].cost.size():
			return -1
		for k in cart[item]:
			total += MARKET[item].cost[up[item] + k]
	return total


# Todo o nada: si no llega el dinero, no se compra nada.
func _market_cart(cart: Variant, sim: Sim) -> String:
	if not cart is Dictionary or cart.is_empty():
		return "No has elegido nada"
	var total := cart_total(cart)
	if total < 0:
		return "Hay algo que no se puede comprar"
	if total > cash + sim.money:
		return "Te faltan %s" % Sim.euros(total - cash - sim.money)
	for item: String in cart:
		for k in cart[item]:
			_market(item, sim, true)
	event.emit("market", {"phone": cart.has("phone")})
	return ""


func _deliver(id: Variant, sim: Sim) -> String:
	var o := _order(id)
	if o.has("runner"):
		return "De este se encarga tu repartidor"
	if o.is_empty() or not o.accepted:
		return "Aquí no hay nadie esperando"
	if o.pos.distance_to(PLACES[o.place].pos) > 0.3:
		return "Todavía está llegando"
	if sim.hands.bags.get(o.plant, 0) < o.qty:
		return "Tienes que llevar encima %d × %s" % [o.qty, PLANTS[o.plant].name]
	_add(sim.hands.bags, o.plant, -o.qty)
	_send_away(o, TAKE_TIME + SHOW_TIME, true)
	orders.erase(o)
	if cop_near(o.pos):
		var fine := cash / (10 if friend("alcaldesa") else 5)
		cash -= fine
		stats.caught += 1
		event.emit("caught", {"fine": fine})
		return ""
	var pay := pay_for(o)
	cash += pay
	delivered += 1
	sim.today.dirty += pay
	if rival and rival.on:
		rival.change(o.place, Rival.DELIVERY)
	event.emit("delivered", {"amount": pay})
	if STORY.has(o.get("who", "")):
		_story_step(o.who, sim)
	return ""


func _story_step(who: String, sim: Sim) -> void:
	story[who] = story.get(who, 0) + 1
	sim.rep = minf(5.0, sim.rep + 0.2)
	event.emit("story", {"who": who, "name": STORY[who].name, "done": friend(who), "gift": STORY[who].gift, "page": STORY[who].page, "pages": pages().size()})


## Cuántas bolsas de esa planta se pueden llenar ahora mismo.
func can_pack(plant: String, sim: Sim) -> int:
	return mini(leaf_total(plant, sim), bags_empty)


# Tanda hecha a mano en la mesa: [planta, cuántas, sin fallos]. Si sale perfecta,
# te ahorras una bolsita de cada cinco.
func _pack_many(arg: Variant, sim: Sim) -> String:
	if not (arg is Array and arg.size() == 3 and arg[0] is String and arg[1] is int and arg[2] is bool) or arg[1] < 1:
		return "Tanda incorrecta"
	var plant: String = arg[0]
	var n: int = arg[1]
	if n > can_pack(plant, sim):
		return "No te quedan bolsitas" if bags_empty < n else "No tienes tantas hojas"
	for i in n:
		_add(sim.hands.leaves if sim.hands.leaves.has(plant) else leaves, plant, -1)
	var saved := n / 5 if arg[2] else 0
	bags_empty -= n - saved
	stats.packed += n
	# Si te caben, te las quedas encima; si no, van a la estantería.
	var held := carried(sim) + n <= carry_max()
	_add(sim.hands.bags if held else bags, plant, n)
	event.emit("packed_many", {"n": n, "name": PLANTS[plant].name, "saved": saved, "held": held})
	return ""


## Al servir una limonada, parte del dinero sucio pasa por la caja del puesto.
func launder(limit := LAUNDER) -> int:
	var n := mini(cash, mini(LAUNDER, limit))
	cash -= n
	stats.laundered += n
	return n


## Qué conviene embolsar: primero lo que falta para los pedidos aceptados.
func pack_choice(held := {}) -> String:
	var all := leaves.duplicate()
	for k: String in held:
		_add(all, k, held[k])
	for o in orders:
		if o.accepted and bags.get(o.plant, 0) < o.qty and all.get(o.plant, 0) > 0:
			return o.plant
	var best := ""
	for k: String in all:
		if best == "" or all[k] > all[best]:
			best = k
	return best


func goal(sim: Sim) -> String:
	if stats.planted == 0: return "Planta una semilla del abuelo en una maceta"
	if stats.picked == 0: return "Riega la planta y espera a que crezca"
	if stats.packed == 0 and not sim.hands.leaves.is_empty(): return "Guarda las hojas en su estantería"
	if stats.packed == 0: return "Mete las hojas en bolsitas en la mesa"
	if delivered == 0:
		if orders.is_empty(): return "Espera un pedido en el ordenador viejo"
		if not orders.any(func(o: Dictionary) -> bool: return o.accepted): return "Acepta el pedido en el ordenador viejo"
		var o: Dictionary = orders.filter(func(x: Dictionary) -> bool: return x.accepted)[0]
		if sim.hands.bags.get(o.plant, 0) < o.qty: return "Coge de la estantería %d × %s" % [o.qty, PLANTS[o.plant].name]
		return "Entrega el pedido: %s" % PLACES[o.place].name
	if stats.laundered == 0: return "Dinero sucio: sirve limonadas para blanquearlo"
	if known.size() < 2: return "Compra semillas de Risa Verde en el ordenador viejo"
	if known.size() < 3: return "Cruza Nube Azul y Risa Verde en la mesa de cruces"
	if delivered >= Sim.SPECIAL_AFTER and sim.stats.get("special", 0) == 0: return "Lleva una bolsa a la jarra especial, junto a la mesa de limonada"
	if delivered >= MARKET.runner.cred and up.runner == 0: return "Contrata un repartidor en el ordenador viejo y olvídate de los pedidos normales"
	if delivered >= MARKET.helper.cred and up.helper == 0: return "Contrata un ayudante para el sótano en el ordenador viejo"
	for o in orders:
		if STORY.has(o.get("who", "")): return "%s quiere %d × %s" % [STORY[o.who].name, o.qty, PLANTS[o.plant].name]
	if pages().size() == 4 and not known.has("sol"): return "El diario está completo: haz el Sol de Limón (Karaoke Salvaje + Siesta Feliz)"
	if known.size() < PLANTS.size() - 1: return "Descubre todas las plantas: %d de %d" % [known.size(), PLANTS.size() - 1]
	if pages().size() < 4: return "Ayuda a los vecinos: páginas del diario del abuelo, %d de 4" % pages().size()
	if not friend("abuelo"): return "Alguien quiere probar el Sol de Limón. Espera su mensaje"
	return ""


# --------------------------------------------------------------- Guardado ---

const SAVED: Array[String] = ["cash", "bags_empty", "seeds", "leaves", "bags", "known", "delivered", "up", "stats", "pots", "story", "machines", "quality", "packets", "packs_dry", "shiny", "wash", "tapes", "safe_open"]


func to_dict() -> Dictionary:
	var d := {}
	for k in SAVED:
		var v: Variant = get(k)
		d[k] = v.duplicate(true) if v is Dictionary or v is Array else v
	return d


func valid(d: Variant) -> bool:
	if not d is Dictionary:
		return false
	for k in SAVED:
		if typeof(d.get(k, get(k))) != typeof(get(k)):  # lo que falta es de una versión anterior
			return false
	for k in ["seeds", "leaves", "bags"]:
		for plant: Variant in d[k]:
			if not PLANTS.has(plant):
				return false
	return d.pots.size() in [8, pots.size()] and d.pots.all(func(p: Variant) -> bool: return p is Dictionary and (p.get("plant") == "" or PLANTS.has(p.get("plant"))))


func from_dict(d: Dictionary) -> void:
	for k in SAVED:
		if not d.has(k):
			continue
		if k == "pots":
			for i in d.pots.size():
				pots[i].merge(d.pots[i], true)
				if not d.pots[i].has("want"):
					pots[i].want = pots[i].plant
		elif k in ["up", "stats", "machines"]:
			get(k).merge(d[k], true)
		else:
			set(k, d[k].duplicate(true) if d[k] is Dictionary or d[k] is Array else d[k])
