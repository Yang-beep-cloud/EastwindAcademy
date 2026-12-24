extends Node
## Optional packaged-game smoke test. Never call login or use a real profile.
func _ready() -> void:
	get_viewport().gui_disable_input = true
	_run.call_deferred()

func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame

func _fail(message: String) -> void:
	push_error("CAMPUS_CHECK " + message)
	get_tree().quit(1)

func _run() -> void:
	var main = get_parent()
	await _frames(12)
	if not Game.profile_path.is_empty() or Game.config.is_empty() or not main.login_layer.has_node("LiveCourtyard"):
		_fail("title or game data")
		return
	print("CAMPUS_CHECK title OK, data directory ", OS.get_user_data_dir())
	Game.state = {"name":"校园漫步", "stars":810, "guided":true, "experiment":{"completed":true}, "events":{}, "settings":{"reduce_motion":false}, "assets":{}}
	main._enter_campus()
	await _frames(12)
	var campus = main.campus
	if campus.regions.size() != 6:
		_fail("missing regions")
		return
	for region in campus.regions:
		if not campus.switch_region(region, false):
			_fail("scene " + str(region))
			return
		campus.set_atlas(false)
		campus._choose_perspective(true)
		for minute in [740, 1220]:
			campus.timetable.minute_override = minute
			campus.timetable.update()
			await _frames(12)
			var sky = campus.preview.follow.atmosphere.sky.sky_material
			var day = sky.get_shader_parameter("daylight")
			if day != (1.0 if minute == 740 else 0.0) or campus.daylight.lights_on != (minute == 1220):
				_fail("lighting " + str(region))
				return
			print("CAMPUS_CHECK ", region, " ", campus.timetable.text, " sky=", day, " lamps=", campus.daylight.lights_on, " walkers=", campus.crowd.active.size())
			if region == "east" and OS.get_cmdline_user_args().has("--capture-check"):
				var path := OS.get_executable_path().get_base_dir().path_join("campus_%s.png" % minute)
				if DisplayServer.get_name().to_lower().contains("headless"):
					print("CAMPUS_CHECK capture skipped, headless display server")
					continue
				var viewport_texture := get_viewport().get_texture()
				if viewport_texture == null:
					print("CAMPUS_CHECK capture skipped, headless viewport has no texture")
					continue
				var capture := viewport_texture.get_image()
				if capture == null or capture.save_png(path) != OK:
					_fail("capture")
					return
	if not Game.profile_path.is_empty():
		_fail("profile isolation")
		return
	print("CAMPUS_CHECK PASS")
	get_tree().quit()
