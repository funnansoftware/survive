extends Node

const RAIN := preload("res://audio/rain.ogg")
const CAMPFIRE := preload("res://audio/campfire.ogg")
const FIRE_NEAR := 28.0
const FIRE_RANGE := 156.0
const MUD := [
	preload("res://audio/mud1.wav"),
	preload("res://audio/mud2.wav"),
	preload("res://audio/mud3.wav"),
]
const SPLASH := [
	preload("res://audio/splash1.wav"),
	preload("res://audio/splash2.wav"),
	preload("res://audio/splash3.wav"),
]
const PICKUPS := [
	preload("res://audio/stick.wav"),
	preload("res://audio/stone.wav"),
	preload("res://audio/mushroom.wav"),
	preload("res://audio/berries.wav"),
	preload("res://audio/cattail.wav"),
	preload("res://audio/stone.wav"), # Stone axe
	preload("res://audio/stick.wav"), # Timber
	preload("res://audio/mushroom.wav"), # Raw meat
	preload("res://audio/cattail.wav"), # Hide
	preload("res://audio/stick.wav"), # Bone
	preload("res://audio/mushroom.wav"), # Roast
	preload("res://audio/stone.wav"), # Stew bowl
	preload("res://audio/cattail.wav"), # Hide cloak
]
const REPAIR := preload("res://audio/repair.wav")
const CUES := {
	"tracks": preload("res://audio/tracks.wav"),
	"roll": preload("res://audio/roll.wav"),
	"swing": preload("res://audio/swing.wav"),
	"gore": preload("res://audio/gore.wav"),
	"howl": preload("res://audio/howl.wav"),
	"bite": preload("res://audio/bite.wav"),
	"hit": preload("res://audio/hit.wav"),
	"miss": preload("res://audio/miss.wav"),
	"heal": preload("res://audio/heal.wav"),
	"victory": preload("res://audio/victory.wav"),
	"defeat": preload("res://audio/defeat.wav"),
	"chop": preload("res://audio/chop.wav"),
	"fell": preload("res://audio/fell.wav"),
	"craft": preload("res://audio/craft.wav"),
	"cook": preload("res://audio/cook.wav"),
	"eat": preload("res://audio/eat.wav"),
	"harvest": preload("res://audio/harvest.wav"),
}
const DEFAULT_LEVEL := preload("res://world/settings.gd").DEFAULT_LEVEL

var _rain: AudioStreamPlayer
var _campfire: AudioStreamPlayer
var _fire_gain := 0.0
var _action: AudioStreamPlayer
var _steps: Array[AudioStreamPlayer] = []
var _cues: Array[AudioStreamPlayer] = []
var _next_cue := 0
var _muted := false
var _master := DEFAULT_LEVEL
var _rain_level := DEFAULT_LEVEL
var _effects_level := DEFAULT_LEVEL
var _effects_gain := 0.0
var _next_voice := 0
var _variation := 0
var _random := RandomNumberGenerator.new()


func _ready() -> void:
	# No playback on headless CI or a dedicated server.
	if DisplayServer.get_name() == "headless" or OS.has_feature("dedicated_server"):
		return
	_rain = AudioStreamPlayer.new()
	add_child(_rain)
	_rain.stream = RAIN
	_campfire = AudioStreamPlayer.new()
	add_child(_campfire)
	_campfire.stream = CAMPFIRE
	# A lingering splash can overlap a pickup without cutting it off.
	_action = AudioStreamPlayer.new()
	add_child(_action)
	# Separate voices let a roll, a swing and an impact overlap footsteps.
	for i in 3:
		for pool in [_steps, _cues]:
			var voice := AudioStreamPlayer.new()
			add_child(voice)
			pool.append(voice)
	# Let the field load its saved levels before starting the rain loop.
	_apply_levels.call_deferred()


func set_levels(master: int, rain: int, effects: int) -> void:
	_master = clampi(master, 0, 100)
	_rain_level = clampi(rain, 0, 100)
	_effects_level = clampi(effects, 0, 100)
	_apply_levels()


func set_muted(value: bool) -> void:
	if _muted != value:
		_muted = value
		_apply_levels()


func _apply_levels() -> void:
	if not _rain:
		return
	var master := 0.0 if _muted else _master / 100.0
	_rain.volume_linear = master * _rain_level / 100.0
	if master == 0.0 or _rain_level == 0:
		_rain.stop()
	elif not _rain.playing:
		_rain.play()
	_effects_gain = master * _effects_level / 100.0
	_mix_campfire()
	for voice: AudioStreamPlayer in _steps + _cues + [_action]:
		voice.volume_linear = _effects_gain
		if _effects_gain == 0.0:
			voice.stop()


func update_campfire(listener: Vector2, fires: Array[Vector2]) -> void:
	if not _campfire:
		return
	# Use one decoder even in a cluster. Crossing between fires keeps the
	# crackle continuous without stacking multiple copies of the same sound.
	var nearest := FIRE_RANGE * FIRE_RANGE
	for fire in fires:
		nearest = minf(nearest, listener.distance_squared_to(fire))
	var gain := 1.0 - smoothstep(FIRE_NEAR, FIRE_RANGE, sqrt(nearest))
	if gain != _fire_gain:
		_fire_gain = gain
		_mix_campfire()


func _mix_campfire() -> void:
	var volume := _effects_gain * _fire_gain
	if volume <= 0.0:
		_campfire.stop()
		return
	_campfire.volume_linear = volume
	if not _campfire.playing:
		_campfire.play()


func cue(event: String) -> void:
	if _effects_gain == 0.0 or not CUES.has(event):
		return
	# An alert can reach both wolves in one frame. Let a single call ring out.
	if event == "howl":
		for channel in _cues:
			if channel.playing and channel.stream == CUES.howl:
				return
	var voice := _cues[_next_cue]
	_next_cue = (_next_cue + 1) % _cues.size()
	voice.stream = CUES[event]
	voice.pitch_scale = _random.randf_range(0.94, 1.06) if event in ["chop", "bite", "eat"] else 1.0
	voice.play()


func step(wet: bool, soft := false) -> void:
	if _effects_gain == 0.0:
		return
	var clips := SPLASH if wet else MUD
	_variation = (_variation + _random.randi_range(1, clips.size() - 1)) % clips.size()
	var voice := _steps[_next_voice]
	_next_voice = (_next_voice + 1) % _steps.size()
	voice.stream = clips[_variation]
	voice.pitch_scale = _random.randf_range(0.93, 1.07) * (0.74 if soft else 1.0)
	voice.play()


func collect(item: int) -> void:
	if _effects_gain == 0.0 or item < 0 or item >= PICKUPS.size():
		return
	_action.stream = PICKUPS[item]
	_action.play()


func repair() -> void:
	if _effects_gain == 0.0:
		return
	_action.stream = REPAIR
	_action.play()
