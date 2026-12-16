extends RefCounted
## The same profile keeps the original pack palette and the field controls.
signal levels_changed(master: int, rain: int, effects: int)

const PATH := "user://palette.cfg"
const CHANNELS := ["master", "rain", "effects"]
const DEFAULT_LEVEL := 50

var palette := ""
var left_handed := false
var levels: Array[int] = [DEFAULT_LEVEL, DEFAULT_LEVEL, DEFAULT_LEVEL]
var _restore_master := DEFAULT_LEVEL


func load_preferences() -> void:
	var prefs := ConfigFile.new()
	if DisplayServer.get_name() != "headless" and prefs.load(PATH) == OK:
		palette = prefs.get_value("ui", "palette", "")
		left_handed = prefs.get_value("ui", "left_handed", false)
		for i in CHANNELS.size():
			levels[i] = clampi(prefs.get_value("audio", CHANNELS[i], DEFAULT_LEVEL), 0, 100)
	levels_changed.emit(levels[0], levels[1], levels[2])


func set_level(index: int, value: int) -> void:
	value = clampi(value, 0, 100)
	if levels[index] == value:
		return
	if index == 0 and levels[0] > 0:
		_restore_master = levels[0]
	levels[index] = value
	levels_changed.emit(levels[0], levels[1], levels[2])


func toggle_mute() -> void:
	set_level(0, _restore_master if levels[0] == 0 else 0)
	save()


func save() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var prefs := ConfigFile.new()
	prefs.set_value("ui", "palette", palette)
	prefs.set_value("ui", "left_handed", left_handed)
	for i in CHANNELS.size():
		prefs.set_value("audio", CHANNELS[i], levels[i])
	if prefs.save(PATH) != OK:
		push_warning("Could not save the field settings.")
