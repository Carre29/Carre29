class_name Keys
## Controles: valores de fábrica, cambios del jugador y nombre de cada tecla.

const DEFAULTS := {"fwd": KEY_W, "back": KEY_S, "left": KEY_A, "right": KEY_D, "jump": KEY_SPACE, "run": KEY_SHIFT,
	"use": KEY_E, "kick": KEY_F, "alt": KEY_Q, "bag": KEY_TAB, "phone": KEY_M, "book": KEY_B, "view": KEY_V}
const NAMES := {"fwd": "Adelante", "back": "Atrás", "left": "Izquierda", "right": "Derecha", "jump": "Saltar", "run": "Correr",
	"use": "Usar", "kick": "Patada o juguete", "alt": "Soltar caja / elegir planta", "bag": "Lo que llevas", "phone": "Móvil", "book": "Libro del abuelo", "view": "Verte por fuera"}

static var bound := {}


static func setup(saved := {}) -> void:
	for a: String in DEFAULTS:
		bind(a, saved.get(a, DEFAULTS[a]))
	if not InputMap.has_action("menu"):
		InputMap.add_action("menu")
		var e := InputEventKey.new()
		e.physical_keycode = KEY_ESCAPE
		InputMap.action_add_event("menu", e)


static func bind(action: String, key: int) -> void:
	bound[action] = key
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	InputMap.action_erase_events(action)
	var e := InputEventKey.new()
	e.physical_keycode = key as Key
	InputMap.action_add_event(action, e)
	if action == "use":  # el clic izquierdo siempre sirve para usar
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event(action, click)


## Asigna una tecla; si ya la usaba otra acción, se intercambian.
static func rebind(action: String, key: int) -> void:
	for other: String in bound:
		if other != action and bound[other] == key:
			bind(other, bound[action])
	bind(action, key)


static func label(action: String) -> String:
	var k: int = bound.get(action, 0)
	match k:
		KEY_SPACE: return "Espacio"
		KEY_SHIFT: return "Mayús"
		KEY_TAB: return "Tab"
		KEY_CTRL: return "Ctrl"
	return OS.get_keycode_string(k)
