class_name Party
extends RefCounted
## Reglas de una fiesta en el jardín trasero: los invitados piden cosas y tú corres a dárselas.

const TIME := 150.0
const COST := 5000
const FROM_HOUR := 17.0
const GUESTS := 12
const WANT_TIME := 26.0  # lo que esperan antes de desistir
const NOISE_TIME := 14.0  # para bajar la música cuando viene la policía
const NOISE_FINE := 6000
const TIP := {"limonada": 700, "hamburguesa": 900}
const GATE := Vector3(-13.0, 0, -14.3)
# Dos se meten en la piscina.
const SPOTS: Array[Vector3] = [Vector3(-4.6, 0, -16.2), Vector3(-1.2, 0, -20.4), Vector3(-2.4, 0, -16.0), Vector3(0.4, 0, -16.2), Vector3(3.0, 0, -16.0), Vector3(5.1, 0, -20.6),
	Vector3(1.7, 0, -20.9), Vector3(4.3, 0, -24.3), Vector3(1.6, 0, -24.6), Vector3(-1.2, 0, -24.3), Vector3(-4.0, 0, -24.5), Vector3(-5.2, 0, -20.6)]

var t := TIME
var guests: Array[Dictionary] = []
var hold := ""  # lo que llevas en la mano: limonada, hamburguesa o una planta
var given := 0
var missed := 0
var tips := 0
var loud := true
var noise := 0.0  # segundos que quedan para bajar la música; 0 si no viene nadie
var fined := false
var over := false
var _cop_at := 0.0
var rng: RandomNumberGenerator


func _init(random: RandomNumberGenerator) -> void:
	rng = random
	_cop_at = rng.randf_range(60.0, 100.0)
	for i in GUESTS:
		var spot := SPOTS[i]
		var path: Array[Vector3] = [Vector3(-6.4, 0, -14.4)]
		# Se rodea la piscina por la orilla.
		if spot.z < -23.5 or spot.x > 4.5:
			var side := -5.0 if spot.x < 0.0 else 4.9
			path.append(Vector3(side, 0, -16.9))
			if spot.z < -23.5:
				path.append(Vector3(side, 0, -23.8))
		path.append(spot)
		guests.append({"id": i, "look": rng.randi(), "pos": GATE - Vector3(i * 1.3, 0, 0), "path": path, "want": "", "t": rng.randf_range(3, 12), "mood": "", "fx": "", "fx_t": 0.0, "say": "", "say_t": 0.0})


func tick(dt: float, sim: Sim) -> void:
	t -= dt
	for g in guests:
		g.say_t = maxf(0.0, g.say_t - dt)
		if g.fx != "":
			g.fx_t += dt
			if g.fx_t > 14.0:
				g.fx = ""
		if not g.path.is_empty():
			Sim._follow_path(g, 2.2 * dt)
			continue
		g.t -= dt
		if g.t > 0.0:
			continue
		if g.want == "":
			g.want = _wish(sim)
			g.t = WANT_TIME if g.want != "" else 4.0
		else:
			g.want = ""
			g.mood = "angry"
			g.t = rng.randf_range(6, 12)
			missed += 1
			_say(g, "Pues nada...")
	if _cop_at > 0.0 and TIME - t > _cop_at:
		_cop_at = 0.0
		if loud:
			noise = NOISE_TIME
			sim.event.emit("party_noise", {})
	if noise > 0.0:
		noise -= dt
		if noise <= 0.0:
			noise = 0.0
			if loud:
				fined = true
				var fine := mini(sim.money, NOISE_FINE)
				sim.money -= fine
				sim.today.spent += fine
				loud = false
				sim.event.emit("party_fined", {"fine": fine})
	if t <= 0.0:
		over = true


# Solo piden lo que puede haber.
func _wish(sim: Sim) -> String:
	var list: Array[String] = []
	if sim.glasses > 0:
		list.append_array(["limonada", "limonada"])
	if sim.home.has("bbq"):
		list.append("hamburguesa")
	if not sim.cellar.bags.is_empty():
		list.append_array(["flor", "flor"])
	if not loud:
		list.append("musica")
	return list[rng.randi() % list.size()] if not list.is_empty() else ""


func _say(g: Dictionary, text: String) -> void:
	g.say = text
	g.say_t = 2.5


func act(action: String, arg: Variant, sim: Sim) -> String:
	match action:
		"party_take":
			match arg:
				"limonada":
					if sim.glasses < 1:
						return "No queda limonada en el puesto"
					_put_back(sim)
					sim.glasses -= 1
				"hamburguesa":
					if not sim.home.has("bbq"):
						return "Te falta la barbacoa"
					_put_back(sim)
				"flor":
					# La que más tengas en la estantería.
					var best := ""
					_put_back(sim)
					for k: String in sim.cellar.bags:
						if best == "" or sim.cellar.bags[k] > sim.cellar.bags[best]:
							best = k
					if best == "":
						return "No quedan bolsas en el sótano"
					Cellar._add(sim.cellar.bags, best, -1)
					arg = best
				_: return "De eso no hay"
			hold = arg
		"party_music":
			loud = not loud
			if loud:
				for g in guests:
					if g.want == "musica":
						_please(g, 300)
			elif noise > 0.0:
				noise = 0.0
				sim.event.emit("party_safe", {})
		"party_give":
			if not arg is int or arg < 0 or arg >= guests.size():
				return "Ya no está"
			var g := guests[arg]
			if g.want == "" or hold == "":
				return "Ahora no quiere nada" if g.want == "" else "No llevas nada"
			var flower := Cellar.PLANTS.has(hold)
			if (g.want == "flor") != flower or (not flower and g.want != hold):
				return "Eso no es lo que quiere"
			if flower:
				g.fx = hold
				g.fx_t = 0.0
				_please(g, int(sim.cellar.worth(hold) * Cellar.PLANTS[hold].price * 1.3))
			else:
				_please(g, TIP[hold])
			hold = ""
	return ""


# Lo que llevas y no usas vuelve a su sitio.
func _put_back(sim: Sim) -> void:
	if hold == "limonada":
		sim.glasses += 1
	elif Cellar.PLANTS.has(hold):
		Cellar._add(sim.cellar.bags, hold, 1)
	hold = ""


func _please(g: Dictionary, tip: int) -> void:
	# Cuanto antes, mejor propina.
	tips += int(tip * lerpf(0.6, 1.2, clampf(g.t / WANT_TIME, 0.0, 1.0)) / 10.0) * 10
	given += 1
	g.want = ""
	g.mood = "happy"
	g.t = rng.randf_range(5, 11)
	_say(g, ["¡Fiestón!", "¡Gracias!", "¡El mejor!", "¡Qué bueno!"][rng.randi() % 4])


## De 0 a 1: qué tal ha ido.
func fun() -> float:
	return clampf(float(given) / maxf(1.0, given + missed) - (0.2 if fined else 0.0), 0.0, 1.0) if given > 0 else 0.0
