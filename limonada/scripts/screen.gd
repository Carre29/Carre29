class_name Screen
extends Node
## Ventana, resolución y nitidez. Se adapta al monitor; lo que elige el jugador se guarda en ajustes.

const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]
const SHARP: Array[int] = [0, 100, 85, 70, 55]  # % de la resolución al dibujar el 3D; 0 = automática
const LIMITS: Array[int] = [0, 60, 90, 120, 144]  # 0 = sin límite
const LEAST := 0.6

var full := true
var size_i := 1
var sharp := 0
var vsync := true
var limit := 0
var fov := 72.0
var bob := true
var high := true
var _scale := 1.0
var _gpu := 0.0
var _t := 0.0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	RenderingServer.viewport_set_measure_render_time(get_tree().root.get_viewport_rid(), true)


static func can_window() -> bool:
	return DisplayServer.get_name() != "headless"


## Tamaños de ventana que caben en este monitor.
static func sizes() -> Array[Vector2i]:
	var room := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen()).size if can_window() else Vector2i(1920, 1080)
	var out := SIZES.filter(func(v: Vector2i) -> bool: return v.x <= room.x and v.y <= room.y)
	return out if not out.is_empty() else SIZES.slice(0, 1)


func apply() -> void:
	_scale = 1.0 if sharp == 0 else sharp / 100.0
	Scenery.set_quality(get_tree(), high)
	_apply_scale()
	Engine.max_fps = LIMITS[limit]
	if not can_window():
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_set_min_size(Vector2i(960, 540))
	var now := DisplayServer.window_get_mode()
	if full:
		# Siempre a la resolución del propio monitor, que es la única que se ve limpia.
		if now != DisplayServer.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	var list := sizes()
	size_i = clampi(size_i, 0, list.size() - 1)
	if now != DisplayServer.WINDOW_MODE_WINDOWED:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	if DisplayServer.window_get_size() != list[size_i]:
		DisplayServer.window_set_size(list[size_i])
		var room := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
		DisplayServer.window_set_position(room.position + (room.size - list[size_i]) / 2)


func _apply_scale() -> void:
	var root := get_tree().root
	# FSR 1 reconstruye los bordes sin mezclar fotogramas, así que no deja estela al moverse.
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if _scale < 1.0 and RenderingServer.get_current_rendering_method() == "forward_plus" else Viewport.SCALING_3D_MODE_BILINEAR
	root.fsr_sharpness = 0.2
	root.scaling_3d_scale = _scale


## Escala que aguantaría la gráfica: gpu = milisegundos por fotograma a la escala de ahora.
static func fit(scale: float, gpu: float, rate: float) -> float:
	var room := 1000.0 / clampf(rate, 60.0, 120.0) * 0.85
	return clampf(snappedf(scale * sqrt(room / maxf(gpu, 0.01)), 0.05), LEAST, 1.0)


func _process(dt: float) -> void:
	if sharp != 0 or not can_window():
		return
	var ms := RenderingServer.viewport_get_measured_render_time_gpu(get_tree().root.get_viewport_rid())
	if ms <= 0.0:
		return
	_gpu = ms if _gpu == 0.0 else lerpf(_gpu, ms, minf(1.0, dt * 2.0))
	_t += dt
	if _t < 2.0:
		return
	_t = 0.0
	# Baja enseguida; para subir hace falta margen de sobra, y así no va y viene.
	var to := fit(_scale, _gpu, minf(60.0, DisplayServer.screen_get_refresh_rate()))
	if to <= _scale - 0.05 or to >= _scale + 0.15:
		_scale = to if to < _scale else minf(1.0, _scale + 0.1)
		_gpu = 0.0
		_apply_scale()


func next_size() -> void:
	size_i = (size_i + 1) % sizes().size()


func label(what: String) -> String:
	match what:
		"full": return "Pantalla: completa" if full else "Pantalla: ventana"
		"size": return "Tamaño de la ventana: %d × %d" % [sizes()[mini(size_i, sizes().size() - 1)].x, sizes()[mini(size_i, sizes().size() - 1)].y] if not full else "Resolución: la de tu monitor (%d × %d)" % [get_window().size.x, get_window().size.y]
		"sharp": return "Nitidez: %s" % ("automática" if sharp == 0 else "%d %%" % sharp)
		"vsync": return "Sincronización vertical: %s" % ("sí" if vsync else "no")
		"limit": return "Límite de imágenes: %s" % ("ninguno" if LIMITS[limit] == 0 else "%d por segundo" % LIMITS[limit])
		"bob": return "Balanceo al andar: %s" % ("sí" if bob else "no")
		"high": return "Calidad gráfica: %s" % ("alta" if high else "baja")
	return ""


func toggle(what: String) -> void:
	match what:
		"full": full = not full
		"size":
			if not full:
				next_size()
		"sharp": sharp = SHARP[(SHARP.find(sharp) + 1) % SHARP.size()]
		"vsync": vsync = not vsync
		"limit": limit = (limit + 1) % LIMITS.size()
		"bob": bob = not bob
		"high": high = not high


func read(c: ConfigFile) -> void:
	full = bool(c.get_value("imagen", "completa", true))
	size_i = maxi(0, int(c.get_value("imagen", "ventana", 1)))
	sharp = int(c.get_value("imagen", "nitidez", 0))
	if not SHARP.has(sharp):
		sharp = 0
	vsync = bool(c.get_value("imagen", "vsync", true))
	limit = clampi(int(c.get_value("imagen", "limite", 0)), 0, LIMITS.size() - 1)
	fov = clampf(float(c.get_value("imagen", "campo", 72.0)), 55.0, 95.0)
	bob = bool(c.get_value("imagen", "balanceo", true))
	high = bool(c.get_value("juego", "calidad", true))


func write(c: ConfigFile) -> void:
	for p: Array in [["completa", full], ["ventana", size_i], ["nitidez", sharp], ["vsync", vsync], ["limite", limit], ["campo", fov], ["balanceo", bob]]:
		c.set_value("imagen", p[0], p[1])
	c.set_value("juego", "calidad", high)
