class_name Sounds
extends Node
## Efectos y música. Todo el audio está hecho para el juego con tools/audio.py.

# suceso del juego -> archivo. Lo que no está aquí no suena.
const FILES := {"plant": "soltar", "squash": "patada", "harvest": "recoger", "drop_lemons": "soltar",
	"sold": "dinero", "delivered": "dinero", "family": "dinero", "bought": "dinero", "market": "dinero", "hired": "logro", "story": "logro", "party": "logro", "party_end": "logro", "party_noise": "silbato", "party_fined": "silbato", "rival_attack": "silbato", "rival_took": "no", "zone_gift": "servir", "dig": "abrir_caja", "undig": "soltar", "tool": "recoger", "move_done": "logro", "record": "logro", "store_open": "logro", "store_recipe": "logro", "store_up": "caja", "store_take": "recoger", "store_put": "soltar", "harvest_field": "recoger", "drop_field": "soltar", "surplus": "dinero", "trained": "logro", "letter": "mensaje", "job_yes": "soltar", "job_done": "logro", "job_late": "no", "wash": "regar", "washed": "logro", "tape": "mensaje", "safe": "logro", "packet": "abrir_caja", "trim": "cortar", "style": "caja", "wear": "soltar", "packed_many": "logro", "special": "servir", "busted": "silbato", "flat": "logro", "furnish": "dinero",
	"start": "dinero", "error": "no", "order": "mensaje", "accepted": "mensaje", "order_failed": "no", "caught": "silbato", "cop": "silbato",
	"discovered": "logro", "crossed": "servir", "key": "logro", "door": "puerta", "hatch": "puerta", "box_down": "caja", "take_box": "caja",
	"kicked": "patada", "rescue": "logro", "day_end": "logro", "arrived": "mensaje"}

var volume := 0.7:
	set(v):
		volume = v
		_apply()
var music := 0.5:
	set(v):
		music = v
		_apply()
var _bank := {}
var _players: Array[AudioStreamPlayer] = []
var _tunes := {}
var _dark := false
var _mix := 0.0
var _truck: AudioStreamPlayer
var _truck_level := 0.0


func _ready() -> void:
	for i in 12:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	for t: String in ["musica_dia", "musica_noche", "camion"]:
		var p := AudioStreamPlayer.new()
		var s: AudioStreamOggVorbis = load("res://assets/audio/%s.ogg" % t)
		s.loop = true
		p.stream = s
		p.volume_db = -80
		add_child(p)
		_tunes[t] = p
	_truck = _tunes.camion
	_tunes.musica_dia.play()
	_tunes.musica_noche.play()


func play(file: String, pitch := 1.0) -> void:
	if volume <= 0.0:
		return
	if not _bank.has(file):
		_bank[file] = load("res://assets/audio/%s.ogg" % file)
	for p in _players:
		if not p.playing:
			p.stream = _bank[file]
			p.volume_db = linear_to_db(volume)
			p.pitch_scale = pitch * randf_range(0.95, 1.05)
			p.play()
			return


func play_event(kind: String) -> void:
	if FILES.has(kind):
		play(FILES[kind])


## Música tranquila de día; la otra, de noche y en el sótano.
func update(dt: float, dark: bool, truck_near: float) -> void:
	_mix = move_toward(_mix, 1.0 if dark else 0.0, dt / 2.5)
	_truck_level = lerpf(_truck_level, truck_near, minf(1.0, dt * 4))
	if _truck_level > 0.01 and not _truck.playing:
		_truck.play()
	elif _truck_level <= 0.01 and _truck.playing:
		_truck.stop()
	_apply()


func _apply() -> void:
	if _tunes.is_empty():
		return
	_tunes.musica_dia.volume_db = linear_to_db(maxf(0.0001, music * (1.0 - _mix) * 0.6))
	_tunes.musica_noche.volume_db = linear_to_db(maxf(0.0001, music * _mix * 0.6))
	_truck.volume_db = linear_to_db(maxf(0.0001, volume * _truck_level * 0.7))
