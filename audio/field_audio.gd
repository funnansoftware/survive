extends Node

const RAIN := preload("res://audio/rain.ogg")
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
]
const REPAIR := preload("res://audio/repair.wav")

var _rain: AudioStreamPlayer
var _action: AudioStreamPlayer
var _steps: Array[AudioStreamPlayer] = []
var _muted := false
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
	if not _muted:
		_rain.play()
	# A lingering splash can overlap a pickup without cutting it off.
	_action = AudioStreamPlayer.new()
	add_child(_action)
	# Overlap consecutive steps so the previous splash can finish.
	for i in 3:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_steps.append(voice)


func step(wet: bool, soft := false) -> void:
	if _muted or _steps.is_empty():
		return
	var clips := SPLASH if wet else MUD
	_variation = (_variation + _random.randi_range(1, clips.size() - 1)) % clips.size()
	var voice := _steps[_next_voice]
	_next_voice = (_next_voice + 1) % _steps.size()
	voice.stream = clips[_variation]
	voice.pitch_scale = _random.randf_range(0.93, 1.07) * (0.74 if soft else 1.0)
	voice.play()


func collect(item: int) -> void:
	if _muted or not _action or item < 0 or item >= PICKUPS.size():
		return
	_action.stream = PICKUPS[item]
	_action.play()


func repair() -> void:
	if _muted or not _action:
		return
	_action.stream = REPAIR
	_action.play()


func set_muted(value: bool) -> void:
	if _muted == value:
		return
	_muted = value
	if not _rain:
		return
	if value:
		_rain.stop()
		_action.stop()
		for voice in _steps:
			voice.stop()
	else:
		_rain.play()
