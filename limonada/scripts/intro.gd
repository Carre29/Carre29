class_name Intro
extends Node3D
## Historia del principio: planos con diálogo. Avanza con E o clic; Esc la salta.

signal finished

const ROOM := Vector3(300, 0, 0)
const BEACH := Vector3(600, 0, 0)

# [quién, texto, plano]
const SCRIPT := [
	["", "Tienes 29 años. Y sigues viviendo en casa de tus padres.", "house"],
	["Tú", "Papá, mamá... Me voy a ir a vivir por mi cuenta.", "both"],
	["Mamá", "Ay, cariño. ¿Y adónde te vas a ir?", "mum"],
	["Tú", "A la playa. Una casa mía, con terraza, a dos pasos del mar.", "beach"],
	["Papá", "¿A la playa? Eso cuesta 250.000 €. Ayer me pediste dinero para un café.", "dad"],
	["Tú", "Por eso voy a montar un negocio. De limonada.", "both"],
	["Papá", "¿Limonada? Venga, hombre...", "dad"],
	["Mamá", "Cariño, nadie se compra una casa vendiendo limonada.", "mum"],
	["Tú", "Dejadme el jardín y la mesa vieja. No os pido nada más.", "both"],
	["Papá", "El jardín, la mesa y 15 €. Y cuando te canses, lo recoges todo.", "dad"],
	["Tú", "Bueno. Pues vamos a ver.", "house2"],
]
const SHOTS := {  # posición, objetivo, campo de visión
	"house": [Vector3(5.6, 2.0, 11.5), Vector3(-0.3, 1.9, -6), 56.0],
	"house2": [Vector3(3.2, 1.6, 9.9), Vector3(-1.2, 1.0, 3.6), 58.0],
	"both": [ROOM + Vector3(0.1, 1.45, 2.3), ROOM + Vector3(0, 0.95, -1.3), 52.0],
	"mum": [ROOM + Vector3(0.9, 1.25, 0.75), ROOM + Vector3(0.48, 1.05, -1.3), 34.0],
	"dad": [ROOM + Vector3(-0.95, 1.25, 0.75), ROOM + Vector3(-0.48, 1.12, -1.3), 34.0],
	"beach": [BEACH + Vector3(-13, 2.9, 10), BEACH + Vector3(1, 1.7, -3), 50.0],
}

var camera := Camera3D.new()
var _ui: CanvasLayer
var _who: Label
var _text: Label
var _line := -1
var _t := 0.0
var _dad: Person
var _mum: Person


func _ready() -> void:
	_room()
	_beach()
	add_child(camera)
	camera.make_current()
	_captions()
	_next()


func _room() -> void:
	var r := Node3D.new()
	r.position = ROOM
	add_child(r)
	Props.box(r, Vector3(7, 0.1, 6), Vector3(0, -0.05, 0.4), Props.mat("parquet"))
	Props.box(r, Vector3(7, 0.1, 6), Vector3(0, 2.75, 0.4), Props.color(Color(0.86, 0.84, 0.78)))
	var w := Props.mat("wallroom")
	Props.box(r, Vector3(7, 2.8, 0.1), Vector3(0, 1.35, -2.3), w)
	Props.box(r, Vector3(7, 2.8, 0.1), Vector3(0, 1.35, 3.4), w)
	for x in [-3.5, 3.5]:
		Props.box(r, Vector3(0.1, 2.8, 6), Vector3(x, 1.35, 0.4), w)
	Props.box(r, Vector3(7, 0.12, 0.03), Vector3(0, 0.06, -2.235), Props.color(Color(0.9, 0.88, 0.83)))
	Props.box(r, Vector3(3.2, 0.02, 2.2), Vector3(0, 0.01, -0.1), Props.mat("carpet"))
	Props.make("room/sofa_three_seat", r, Vector3(0, 0, -1.6), PI)
	Props.make("room/table_coffee_rect", r, Vector3(0, 0, -0.1))
	Props.make("room/plant_table", r, Vector3(0.25, 0.45, -0.1), 0.0, 0.7)
	Props.make("room/chair_arm_modern", r, Vector3(-2.5, 0, -0.5), 0.9 + PI)
	Props.make("room/plant_floor_tall", r, Vector3(2.75, 0, -1.7))
	Props.make("room/cabinet_wood_modern", r, Vector3(-2.6, 0, -1.95))
	_picture(r, "room/art_frame_landscape", Vector3(-0.5, 1.55, -2.2), "cuadro_playa")
	_picture(r, "room/art_frame_portrait", Vector3(1.1, 1.45, -2.2), "cuadro_calle")
	_dad = Person.create("padre")
	_mum = Person.create("madre")
	for p: Person in [_dad, _mum]:
		r.add_child(p)
		p.play("sit")
	_dad.position = Vector3(-0.5, 0, -1.35)
	_mum.position = Vector3(0.5, 0, -1.35)
	for d in [[Vector3(1.6, 2.2, 1.6), 2.2, Color(1.0, 0.86, 0.68)], [Vector3(-2.2, 2.0, 0.6), 1.3, Color(0.85, 0.92, 1.0)]]:
		var o := OmniLight3D.new()
		o.position = d[0]
		o.light_energy = d[1]
		o.light_color = d[2]
		o.omni_range = 7.0
		o.light_size = 0.3
		o.shadow_enabled = true
		r.add_child(o)


func _picture(r: Node3D, frame: String, pos: Vector3, tex: String) -> void:
	var f := Props.make(frame, r, pos, PI)
	var bb := AABB()
	for mi: MeshInstance3D in f.find_children("*", "MeshInstance3D", true, false):
		var b := r.global_transform.affine_inverse() * mi.global_transform * mi.get_aabb()
		bb = b if bb.size == Vector3.ZERO else bb.merge(b)
	var quad := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(bb.size.x, bb.size.y) * 0.84
	quad.mesh = q
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/tex/%s.png" % tex)
	m.roughness = 0.95
	quad.material_override = m
	r.add_child(quad)
	quad.position = Vector3(bb.get_center().x, bb.get_center().y, bb.end.z + 0.004)


func _beach() -> void:
	var b := Node3D.new()
	b.position = BEACH
	add_child(b)
	Props.box(b, Vector3(120, 1, 50), Vector3(0, -0.5, 8), Props.mat("sand"))
	var sea := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(500, 400)
	sea.mesh = pl
	var sm := ShaderMaterial.new()
	sm.shader = load("res://assets/sea.gdshader")
	sea.material_override = sm
	sea.position = Vector3(0, 0.02, -209)
	b.add_child(sea)
	var h := Props.make("props/casa4", b, Vector3(3.5, 0.0, -3), 0.12)
	h.scale = Vector3.ONE * 0.9
	Props.box(b, Vector3(7, 0.2, 4), Vector3(1.5, 0.1, 2.0), Props.mat("T_oak")).rotation.y = 0.12
	Props.make("room/outdoor_table_set", b, Vector3(-0.4, 0.2, 1.9), 0.5)
	for i in 5:
		Props.make("props/seto", b, Vector3(6.5 + i * 2.0, 0, 1.5 - i * 0.25), 0.12, 0.8)


func _captions() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 5
	add_child(_ui)
	var full := Control.new()
	full.set_anchors_preset(Control.PRESET_FULL_RECT)
	full.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(full)
	for top in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.set_anchors_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		bar.offset_bottom = 70.0 if top else 0.0
		bar.offset_top = 0.0 if top else -150.0
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		full.add_child(bar)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	box.offset_top = -138
	box.offset_bottom = -10
	full.add_child(box)
	_who = Label.new()
	_text = Label.new()
	var hint := Label.new()
	hint.text = "E o clic: seguir   ·   Esc: saltar"
	for l: Label in [_who, _text, hint]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(l)
	_who.add_theme_font_size_override("font_size", 20)
	_who.add_theme_color_override("font_color", Color("f2c230"))
	_text.add_theme_font_size_override("font_size", 27)
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.45))


func _next() -> void:
	_line += 1
	if _line >= SCRIPT.size():
		finished.emit()
		return
	_t = 0.0
	var l: Array = SCRIPT[_line]
	_who.text = l[0]
	_text.text = l[1]
	var s: Array = SHOTS[l[2]]
	camera.position = s[0]
	camera.look_at_from_position(s[0], s[1])
	camera.fov = s[2]
	_dad.play("sit_talk" if l[0] == "Papá" else "sit")
	_mum.play("sit_talk" if l[0] == "Mamá" else "sit")


func _process(dt: float) -> void:
	if _line >= SCRIPT.size():
		return
	_t += dt
	var text: String = SCRIPT[_line][1]
	_text.visible_ratio = clampf(_t * 38.0 / text.length(), 0.0, 1.0)
	camera.translate_object_local(Vector3(0.03, 0.0, -0.05) * dt)
	if _t > 2.6 + text.length() * 0.065:
		_next()


func _input(e: InputEvent) -> void:
	if e.is_action_pressed("menu"):
		get_viewport().set_input_as_handled()
		_line = SCRIPT.size()
		finished.emit()
	elif e.is_action_pressed("use") and _t > 0.25:
		get_viewport().set_input_as_handled()
		_next()
