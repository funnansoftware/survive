extends RefCounted
## Two alternating, checksummed checkpoints. A torn write can only damage the
## older slot. The payload contains values, never serialized Objects or Nodes.
const VERSION := 6
const MAX_BYTES := 1024 * 1024
const HASH_SIZE := 32
const INTERVAL := 2.0

var _field: Node2D
var _path: String
var _serial := 0
var _last := PackedByteArray()
var _elapsed := 0.0
var _pending := false
var _moving := false
var _failed := false
var _read_only := false


func _init(field: Node2D, path: String) -> void:
	_field = field
	_path = path


func _slot(index: int) -> String:
	return _path if index % 2 == 1 else _path + ".bak"


static func _digest(buffer: PackedByteArray) -> PackedByteArray:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(buffer)
	return hash.finish()


static func _read(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() <= HASH_SIZE or file.get_length() > MAX_BYTES:
		return {}
	var checksum := file.get_buffer(HASH_SIZE)
	var body := file.get_buffer(file.get_length() - HASH_SIZE)
	if _digest(body) != checksum:
		return {}
	var record = bytes_to_var(body)
	if not record is Dictionary or not record.get("serial") is int or not record.get("version") is int:
		return {}
	return record


func _valid(record: Dictionary) -> bool:
	if record.get("version") not in [1, 2, 3, 4, 5, VERSION]:
		return false
	if record.version >= 2 and (not record.get("hours") is float or not is_finite(record.hours)
			or record.hours < 0 or record.hours > 24.0 * 1000000):
		return false
	if record.version >= 5 and (not record.get("trail") is int or record.trail not in _field.trail.Stage.values()):
		return false
	if record.version >= 6 and (not record.get("home") is Dictionary or not _field.home.valid_snapshot(record.home)):
		return false
	return record.get("gathering") is Dictionary \
		and record.get("encounter") is Dictionary and record.get("fires") is Array \
		and _field.gathering.valid_snapshot(record.gathering) \
		and (record.version < 3 or record.encounter.has("wildlife")) \
		and (record.version < 4 or (record.encounter.has("survival") and record.gathering.pack.has("cloak_equipped"))) \
		and _field.encounter.valid_snapshot(record.encounter) \
		and _field.camp.valid_sites(record.fires)


func load_latest() -> void:
	if _path.is_empty():
		return
	var best := {}
	var damaged := false
	for index in [1, 2]:
		var path := _slot(index)
		if not FileAccess.file_exists(path):
			continue
		var record := _read(path)
		if record.get("version", 0) > VERSION:
			_read_only = true
			_field.encounter._notify("Newer save found. Saving paused.")
			return
		if not _valid(record) or record.serial <= 0 or _slot(record.serial) != path:
			damaged = true
		elif record.serial > _serial:
			best = record
			_serial = record.serial
	if best.is_empty():
		if damaged:
			_read_only = true
			_field.encounter._notify("Save unreadable. Saving paused.")
		return
	# Seeded generation must finish at the original spawn before applying changes.
	_field.gathering.restore(best.gathering)
	_field.camp.restore_sites(best.fires, best.encounter.player)
	_field.daylight.set_time(best.hours if best.version >= 2 else _field.daylight.START_HOUR)
	_field.trail.restore(best.trail if best.version >= 5 else 0)
	if best.version >= 6:
		_field.home.restore(best.home)
	_field.encounter.restore(best.encounter)
	if not _field.encounter.active:
		_field.gathering._find_target()
	if damaged:
		_field.encounter._notify("Recovered the previous save")
	else:
		best.erase("serial")
		_last = var_to_bytes(best)


func request() -> void:
	# A pack signal can arrive before the matching pickup or drop is removed.
	# Commit the completed transaction at the end of the physics tick.
	_pending = true


func advance(delta: float, moved: bool) -> void:
	if _path.is_empty() or _read_only:
		return
	_elapsed += delta
	if _field.gathering.busy or _field.encounter.locked:
		_pending = true
		return
	if _pending or (_moving and not moved) or _elapsed >= INTERVAL:
		flush()
	_moving = moved


func flush() -> bool:
	if _path.is_empty() or _read_only or _field.gathering._falling or not _field.encounter.can_snapshot():
		return false
	_elapsed = 0.0
	_pending = false
	var record := {
		home=_field.home.snapshot(),
		version=VERSION, trail=_field.trail.stage, hours=_field.daylight.total_hours, gathering=_field.gathering.snapshot(),
		encounter=_field.encounter.snapshot(), fires=_field.gathering.camp_sites.duplicate(),
	}
	var state := var_to_bytes(record)
	if state == _last:
		return true
	record.serial = _serial + 1
	var body := var_to_bytes(record)
	var file := FileAccess.open(_slot(record.serial), FileAccess.WRITE)
	var ok := file != null and file.store_buffer(_digest(body)) and file.store_buffer(body)
	if file:
		file.flush()
		ok = ok and file.get_error() == OK
		file.close()
	if not ok:
		if not _failed:
			_field.encounter._notify("Could not save. Check free space.")
		_failed = true
		return false
	_failed = false
	_serial += 1
	_last = state
	return true


# Only called on explicit confirmation in Settings. Keep palette and audio.
func clear_progress() -> bool:
	if _path.is_empty():
		return false
	for serial in [_serial + 1, _serial]:
		var path := _slot(serial)
		if FileAccess.file_exists(path) and DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) != OK:
			return false
	_path = ""
	return true
