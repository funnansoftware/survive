extends RefCounted
## The clock shown during a rest can trail the already committed wake-up time.
const CampTests := preload("res://tests/camp.gd")
const FieldSave := preload("res://world/field_save.gd")


static func run(tree, check: Callable) -> void:
	var path := "user://daylight-test-%d-%d.sav" % [OS.get_process_id(), Time.get_ticks_usec()]
	var field = CampTests._open(tree, path)
	var clock = field.daylight
	var camp = field.camp
	check.call(clock.day == 1 and clock.hour == 14.0, "A fresh field starts at 14:00 on Day 1.")
	for boundary in [[5.0, "Dim"], [7.0, "Bright"], [18.0, "Dim"], [20.0, "Dark"]]:
		clock.set_time(boundary[0])
		check.call(clock.exposure_name() == boundary[1], "Change visibility at %s." % boundary[0])
	clock.set_time(14.0)
	check.call(field.hud.TimeHUD.time_text(29.5) == "05:30", "Preview next-day wake times.")
	field.hud.toggle()
	camp.advance(60.0)
	check.call(field.hud.open and clock.total_hours == 14.0, "Opening the pack pauses world time.")
	field.hud.toggle()
	camp.advance(60.0)
	check.call(clock.hour == 15.0, "One minute exploring advances the field by one hour.")

	camp.spawn(camp.suggested_site())
	camp.update_nearest()
	check.call(camp.rest(false, false), "Start a Short Rest without spending a Hit Die.")
	camp.advance(camp.REST_DURATION * 0.5)
	check.call(clock.hour > 15.0 and clock.hour < 16.0, "Show time passing during the Short Rest.")
	camp.advance(camp.REST_DURATION * 0.5)
	check.call(clock.hour == 16.0 and clock.total_hours == 16.0, "A Short Rest advances one hour.")

	clock.set_time(21.5)
	check.call(camp.rest(true, false), "Start a Long Rest late in the evening.")
	camp.advance(camp.REST_DURATION * 0.5)
	var shown: float = (clock.day - 1) * 24.0 + clock.hour
	check.call(shown > 21.5 and shown < 29.5 and clock.total_hours == 29.5,
		"Advance across midnight while committing all eight hours with the rest benefits.")
	field.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	var paused := FieldSave._read(path)
	check.call(paused.get("hours") == 29.5, "Pausing mid-rest checkpoints the wake-up time immediately.")
	paused.hours = NAN
	check.call(not field.save._valid(paused), "Reject invalid world time in a checkpoint.")
	field.queue_free()
	await tree.process_frame

	field = CampTests._open(tree, path)
	clock = field.daylight
	check.call(clock.day == 2 and clock.hour == 5.5 and field.camp.resting == 0.0
		and field.encounter.rules.hours_until_long_rest == 16.0,
		"Reopening during the animation resumes at 05:30 on Day 2 with the full cooldown.")
	check.call(not field.camp.rest(true, false) and clock.total_hours == 29.5,
		"A refused rest cannot advance time.")
	check.call(field.save.clear_progress(), "Remove the disposable clock checkpoints.")
	field.queue_free()
	await tree.process_frame
