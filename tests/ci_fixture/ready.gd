extends Node


func _ready() -> void:
	print("Survive workflow fixture ready")
	var marker := OS.get_environment("SURVIVE_CI_READY_FILE")
	if not marker.is_empty():
		var file := FileAccess.open(marker, FileAccess.WRITE)
		if file:
			file.store_line("ready")
