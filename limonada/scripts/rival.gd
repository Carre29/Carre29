class_name Rival
extends RefCounted
## Los Agrios: la otra familia de la limonada. Reglas del reparto del barrio y de los duelos.
## Cada zona es un sitio de entrega (Cellar.PLACES). hold = cuánta gente de allí te compra a ti (0 a 1).

signal event(kind: String, data: Dictionary)

const ZONES: Array[String] = ["Las Casitas", "La Verja", "El Callejón", "Tu acera", "La acera de enfrente", "La Farola"]
const START: Array[float] = [0.65, 0.55, 0.45, 0.60, 0.25, 0.30]
# pace: segundos que tarda en llenar un vaso. size: ingredientes por vaso.
const BOSSES := [
	{"name": "Nico Agrio", "look": "kenji", "wear": {"head": "gorra"}, "pace": 5.0, "size": [3, 4], "hide": 0.0, "say": "Mi padre dice que esta calle es nuestra.", "trick": "Es el pequeño. Va con calma."},
	{"name": "Doña Vinagreta", "look": "raro2", "wear": {"face": "gafas"}, "pace": 5.6, "size": [4, 5], "hide": 0.0, "say": "Has vencido a mi sobrino. Qué mono.", "trick": "Pide vasos más largos."},
	{"name": "Don Agrio", "look": "omar", "wear": {"head": "paja", "face": "gafas"}, "pace": 5.2, "size": [4, 5], "hide": 2.6, "say": "Yo ya vendía limonada cuando tu abuelo gateaba.", "trick": "Te tapa la receta a los pocos segundos: memorízala."},
]
const INGREDIENTS: Array[String] = ["limon", "azucar", "hielo", "menta", "fresa", "frambuesa"]
# time: duración. pace: segundos que tarda el rival en cada punto.
const GAMES := {
	"recetas": {"name": "Recetas", "time": 60.0, "pace": 0.0, "help": "Repite la receta de abajo arriba"},
	"cortar": {"name": "Cortar limones", "time": 45.0, "pace": 0.92, "help": "Corta cuando el limón pase bajo el cuchillo. Las piedras, no"},
	"exprimir": {"name": "Exprimir", "time": 30.0, "pace": 2.7, "help": "Alterna A y D lo más rápido que puedas, sin repetir"},
}
const KNIFE := 0.5  # sitio del cuchillo en la tabla, de 0 a 1
const NEAR := 0.075
const CLEAN := 0.028
const SQUEEZES := 14  # apretones por vaso
const SPILL := 0.7  # segundos perdidos al equivocarse
const STREAK := 5  # vasos seguidos sin fallar que dan uno de regalo
const HOURS: Array[float] = [11.0, 16.0]  # a qué hora atacan
const CHALLENGES := 2  # veces al día que puedes retarles
const WIN := {"defensa": 0.12, "reto": 0.18, "final": 0.0}
const LOSE := {"defensa": -0.15, "reto": -0.08, "final": -0.08}
const IGNORED := -0.18
const DELIVERY := 0.06
const NIGHT := 0.03  # lo que se come cada noche en cada zona, más 0,01 por jefe
const ATTACK_TIME := 150.0
const GIFT := 0.12
const GIFT_COST := 5000
const READY := 0.7  # con todas las zonas así, el jefe acepta el duelo final
const TRUCE := 2  # días de calma tras echar a un jefe
const PRIZE := 60000

var on := false
var level := 0  # jefes vencidos
var hold: Array[float] = []
var targets: Array = []  # zonas a las que irán hoy, por orden
var attack := {}  # {place, t}
var challenges := 0  # retos de hoy
var gifts := 0
var truce := 0
var won := 0
var last_game := "cortar"  # para no repetir dos seguidos
var duel := {}  # duelo en marcha
var rng: RandomNumberGenerator


func _init(random: RandomNumberGenerator) -> void:
	rng = random
	hold.assign(START)


func boss() -> Dictionary:
	return BOSSES[level % BOSSES.size()]


## Cada vuelta completa a los tres jefes, van más rápidos.
func pace(kind := "", game := "recetas") -> float:
	return (boss().pace if game == "recetas" else GAMES[game].pace * [1.0, 0.94, 0.88][level % 3]) * pow(0.9, level / BOSSES.size()) * (0.88 if kind == "final" else 1.0)


func challenged() -> bool:
	return challenges >= CHALLENGES


func share() -> float:
	return hold.reduce(func(a: float, b: float) -> float: return a + b, 0.0) / hold.size()


## Clientes del puesto: con el barrio en contra viene menos gente.
func crowd() -> float:
	return lerpf(0.65, 1.25, share()) if on else 1.0


## Lo que pagan los pedidos de cada zona.
func pay(place: int) -> float:
	return lerpf(0.7, 1.35, hold[place]) if on else 1.0


func closed(place: int) -> bool:
	return on and hold[place] <= 0.0


func final_ready() -> bool:
	return on and truce == 0 and hold.all(func(h: float) -> bool: return h >= READY - 0.001)


func gift_cost() -> int:
	return GIFT_COST * (level + 1) * int(pow(2, gifts))


func change(place: int, by: float) -> void:
	var was := hold[place]
	hold[place] = clampf(was + by, 0.0, 1.0)
	if was > 0.0 and hold[place] <= 0.0:
		event.emit("zone_lost", {"name": ZONES[place]})


## Empieza la guerra del barrio.
func begin() -> void:
	on = true
	event.emit("rival", boss())


# Cada mañana: han avanzado por la noche y eligen a dónde ir hoy.
func morning() -> void:
	challenges = 0
	gifts = 0
	if not on:
		return
	if not attack.is_empty():  # te fuiste a dormir sin defender
		_ignored()
	if truce > 0:
		truce -= 1
		targets = []
		return
	for i in hold.size():
		change(i, -NIGHT - 0.01 * minf(level, 5))
	# Van a por algo que merezca la pena: donde más te compran, casi siempre.
	var list := range(hold.size())
	list.sort_custom(func(a: int, b: int) -> bool: return hold[a] > hold[b])
	var some := list.slice(0, 4)
	targets = []
	for h in HOURS.size():
		targets.append(some.pop_at(rng.randi() % some.size()))
	event.emit("rival_plan", {"name": "%s y %s" % [ZONES[targets[0]], ZONES[targets[1]]]})


func tick(dt: float, sim: Sim) -> void:
	if not duel.is_empty():
		_tick_duel(dt)
	if not on:
		return
	if not targets.is_empty() and attack.is_empty() and sim.hour() >= HOURS[HOURS.size() - targets.size()] and not sim.is_night() and sim.party == null and duel.is_empty() and not sim.cellar._busy(targets[0]):
		attack = {"place": targets.pop_front(), "t": ATTACK_TIME}
		event.emit("rival_attack", {"name": ZONES[attack.place], "place": Cellar.PLACES[attack.place].name})
	if not attack.is_empty() and duel.is_empty():
		attack.t -= dt
		if attack.t <= 0.0:
			_ignored()


func _ignored() -> void:
	var p: int = attack.place
	attack = {}
	change(p, IGNORED)
	event.emit("rival_took", {"name": ZONES[p]})


func act(action: String, arg: Variant, sim: Sim) -> String:
	match action:
		"duel_start":
			if not on or not duel.is_empty() or sim.party:
				return "Ahora no puede ser"
			match arg:
				"defensa":
					if attack.is_empty():
						return "Aquí ya no hay nadie"
					_start("defensa", attack.place)
				"reto":
					if truce > 0 or challenged():
						return "Por hoy ya ha tenido bastante"
					challenges += 1
					_start("reto", hold.find(hold.min()))
				"final":
					if not final_ready() or challenged():
						return "Todavía no acepta"
					challenges += 1
					_start("final", -1)
				_:
					return "Ese duelo no existe"
		"duel_add":
			return _add(arg)
		"duel_cut":
			return _cut()
		"duel_press":
			return _press(arg)
		"duel_quit":
			if duel.is_empty():
				return "No hay duelo"
			_finish(true)
		"zone_gift":
			if not on or not arg is int or arg < 0 or arg >= hold.size():
				return "Esa zona no existe"
			if hold[arg] >= 1.0:
				return "Esa zona ya es toda tuya"
			var price := gift_cost()
			if sim.money < price:
				return "Te faltan %s" % Sim.euros(price - sim.money)
			sim.money -= price
			sim.today.spent += price
			gifts += 1
			change(arg, GIFT)
			event.emit("zone_gift", {"name": ZONES[arg]})
	return ""


# ------------------------------------------------------------------ Duelo ---

func _start(kind: String, place: int) -> void:
	var list := GAMES.keys().filter(func(g: String) -> bool: return g != last_game)
	last_game = "recetas" if kind == "final" else list[rng.randi() % list.size()]
	duel = {"game": last_game, "lemons": [], "next": 0.6, "side": "", "press": 0, "cut": "", "kind": kind, "place": place, "t": GAMES[last_game].time, "wait": 3.0, "mine": 0, "theirs": 0, "fill": 0.0, "order": [], "glass": [], "seen": 0.0, "stuck": 0.0, "streak": 0}
	_order()
	event.emit("duel", {"kind": kind})


func _order() -> void:
	var size: Array = boss().size
	var out: Array[String] = ["limon"]
	while out.size() < rng.randi_range(size[0], size[1]) + (1 if duel.kind == "final" else 0):
		var k: String = INGREDIENTS[rng.randi() % INGREDIENTS.size()]
		if k != out[-1]:
			out.append(k)
	duel.order = out
	duel.glass = []
	duel.seen = 0.0


func _tick_duel(dt: float) -> void:
	if duel.wait > 0.0:
		duel.wait -= dt
		return
	duel.t -= dt
	duel.seen += dt
	duel.stuck = maxf(0.0, duel.stuck - dt)
	duel.fill += dt / pace(duel.kind, duel.game)
	if duel.fill >= 1.0:
		duel.fill -= 1.0
		duel.theirs += 1
		event.emit("duel_theirs", {})
	if duel.game == "cortar":
		_tick_lemons(dt)
	if duel.t <= 0.0:
		_finish(false)


## ¿Se ve la receta? Don Agrio la tapa.
func recipe_shown() -> bool:
	return boss().hide <= 0.0 or duel.seen < boss().hide or duel.wait > 0.0


# Los limones cruzan la tabla cada vez más deprisa. Uno de cada seis es una piedra.
func _tick_lemons(dt: float) -> void:
	var fast: float = 1.0 - duel.t / GAMES.cortar.time
	duel.next -= dt
	if duel.next <= 0.0:
		duel.next = lerpf(0.85, 0.52, fast) * rng.randf_range(0.8, 1.25)
		duel.lemons.append({"x": 1.05, "bad": rng.randf() < 0.17, "cut": 0.0})
	for l: Dictionary in duel.lemons:
		if l.cut > 0.0:
			l.cut += dt
		else:
			l.x -= lerpf(0.42, 0.62, fast) * dt
	duel.lemons = duel.lemons.filter(func(l: Dictionary) -> bool: return l.x > -0.08 and l.cut < 0.5)


func _cut() -> String:
	if duel.is_empty() or duel.game != "cortar" or duel.wait > 0.0 or duel.stuck > 0.0:
		return "Espera"
	var best := {}
	for l: Dictionary in duel.lemons:
		if l.cut <= 0.0 and absf(l.x - KNIFE) < NEAR and (best.is_empty() or absf(l.x - KNIFE) < absf(best.x - KNIFE)):
			best = l
	if best.is_empty() or best.bad:
		duel.stuck = 0.35 if best.is_empty() else 1.1
		duel.streak = 0
		duel.cut = "Al aire" if best.is_empty() else "¡Piedra!"
		if not best.is_empty():
			best.cut = 0.01
			duel.mine = maxi(0, duel.mine - 2)
		event.emit("duel_spill", {})
		return ""
	var clean := absf(best.x - KNIFE) < CLEAN
	best.cut = 0.01
	duel.mine += 2 if clean else 1
	duel.streak += 1
	duel.cut = "¡Por la mitad!" if clean else "Bien"
	event.emit("duel_mine", {"extra": clean})
	return ""


func _press(side: Variant) -> String:
	if duel.is_empty() or duel.game != "exprimir" or duel.wait > 0.0 or duel.stuck > 0.0 or not side in ["a", "d"]:
		return "Espera"
	if side == duel.side:  # dos veces al mismo lado: se resbala
		duel.press = maxi(0, duel.press - 2)
		duel.stuck = 0.18
		event.emit("duel_spill", {})
		return ""
	duel.side = side
	duel.press += 1
	if duel.press < SQUEEZES:
		event.emit("duel_add", {"k": side})
		return ""
	duel.press = 0
	duel.mine += 1
	event.emit("duel_mine", {"extra": false})
	return ""


func _add(k: Variant) -> String:
	if duel.is_empty() or duel.game != "recetas" or duel.wait > 0.0 or duel.stuck > 0.0:
		return "Espera"
	if not INGREDIENTS.has(k):
		return "Eso no se le echa a la limonada"
	if duel.order[duel.glass.size()] != k:
		duel.glass = []
		duel.seen = 0.0  # al empezar de nuevo, vuelve a enseñarla
		duel.stuck = SPILL
		duel.streak = 0
		event.emit("duel_spill", {})
		return ""
	duel.glass.append(k)
	if duel.glass.size() < duel.order.size():
		event.emit("duel_add", {"k": k})
		return ""
	duel.mine += 1
	duel.streak += 1
	var extra: bool = duel.streak % STREAK == 0
	if extra:
		duel.mine += 1
	event.emit("duel_mine", {"extra": extra})
	_order()
	return ""


func _finish(gave_up: bool) -> void:
	var d := duel
	duel = {}
	var win: bool = not gave_up and d.mine > d.theirs
	var out := {"win": win, "mine": d.mine, "theirs": d.theirs, "kind": d.kind, "game": d.game, "zone": ZONES[d.place] if d.place >= 0 else "", "boss": boss().name}
	if d.kind == "defensa":
		attack = {}
	if d.kind == "final":
		if win:
			level += 1
			truce = TRUCE
			out.prize = PRIZE * level
			out.ending = level == BOSSES.size()
			out.next = boss().name
		else:
			for i in hold.size():
				change(i, LOSE.final)
	else:
		change(d.place, WIN[d.kind] if win else LOSE[d.kind])
		out.hold = hold[d.place]
	if win:
		won += 1
	event.emit("duel_end", out)


# --------------------------------------------------------------- Guardado ---

func to_dict() -> Dictionary:
	return {"on": on, "level": level, "hold": hold.duplicate(), "targets": targets.duplicate(), "attack": attack.duplicate(), "challenges": challenges, "gifts": gifts, "truce": truce, "won": won}


func from_dict(d: Variant) -> void:
	if not d is Dictionary:
		return
	for k: String in ["on", "level", "challenges", "gifts", "truce", "won"]:
		if typeof(d.get(k)) == typeof(get(k)):
			set(k, d[k])
	level = clampi(level, 0, 99)
	gifts = clampi(gifts, 0, 20)
	if d.get("targets") is Array:
		targets = d.targets.filter(func(v: Variant) -> bool: return v is int and v >= 0 and v < hold.size()).slice(0, HOURS.size())
	if d.get("hold") is Array and d.hold.size() == hold.size() and d.hold.all(func(v: Variant) -> bool: return v is float and is_finite(v)):
		for i in hold.size():
			hold[i] = clampf(d.hold[i], 0.0, 1.0)
	var a: Variant = d.get("attack")
	if a is Dictionary and a.get("place") is int and a.place >= 0 and a.place < hold.size() and a.get("t") is float:
		attack = {"place": a.place, "t": a.t}
