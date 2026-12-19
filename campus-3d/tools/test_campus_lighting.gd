extends "res://tools/test_campus_days.gd"
## Native frame captures only. No submission of the login form or profile writes.
func set_time(minute:int) -> void:
	c.timetable.minute_override=minute
	c.timetable.update()
	await frames(4)

func run() -> void:
	capture=OS.get_cmdline_user_args().has("--capture")
	Game.profile_path=""
	Game.state={"name":"校园漫步","stars":810,"guided":true,"experiment":{"completed":true},"events":{},"settings":{"reduce_motion":false}}
	main=preload("res://main.tscn").instantiate()
	add_child(main)
	await frames(5)
	var courtyard=main.login_layer.get_node("LiveCourtyard")
	courtyard.clock.minute_override=1230
	await frames(6)
	await shot("light_title")
	check(courtyard.daylight.lights_on,"evening on title")
	main._enter_campus()
	c=main.campus
	life=c.life
	book=life.journal()
	await set_time(740)
	c.set_atlas(false)
	c._choose_perspective(true)
	await frames(32)
	for minute in [375,740,1095,1220,1439,0]:
		await set_time(minute)
		await shot("light_"+str(minute))
		var sun=c.preview.world.get_node("WarmAfternoonSun")
		print("LIGHT ",minute," daylight=",c.timetable.daylight," energy=",sun.light_energy," lamps=",c.daylight.fixtures.size())
		check(is_equal_approx(c.timetable.daylight,c.preview.camera.environment.sky.sky_material.get_shader_parameter("daylight")),"sky "+str(minute))
		check(c.daylight.lights_on==(minute!=740),"switch "+str(minute))
	await set_time(1200)
	c.set_atlas(true)
	await frames(4)
	await shot("light_map")
	c.set_atlas(false)
	c._choose_perspective(false)
	await frames(4)
	await shot("light_overhead")
	open("p10620")
	click("Classroom")
	await frames(4)
	var study=main.overlay
	check(study.glazing and study.glazing.albedo_color.b<.5,"class windows at night")
	await shot("light_class")
	await set_time(720)
	check(study.glazing and study.glazing.albedo_color.b>.8,"class windows by day")
	await keypress(KEY_ESCAPE)
	await set_time(1250)
	var court=life.courts.values()[0]
	stand(court.stop)
	await frames(5)
	await keypress(KEY_F)
	await frames(7)
	check(main.overlay.ready_to_play and c.preview.camera.environment!=null,"outdoor training sky")
	await shot("light_court")
	await keypress(KEY_ESCAPE)
	await frames(4)
	check(c.preview.camera.environment==null,"restore overhead camera")
	for region in c.regions:
		check(c.switch_region(region,false),region)
		c.set_atlas(false)
		c._choose_perspective(true)
		await frames(24)
		check(c.timetable.daylight==0. and c.daylight.lights_on,"night "+region)
		check(c.preview.follow.atmosphere.sky.sky_material.get_shader_parameter("daylight")==0.,"after transfer "+region)
		await shot("light_"+region)
		if region=="middle":
			open("p10777")
			click("Activity")
			await frames(4)
			check(main.overlay.glazing and main.overlay.glazing.albedo_color.b<.5,"gym windows")
			await shot("light_gym")
			await keypress(KEY_ESCAPE)
	check(Game.profile_path=="","isolated save")
	main.queue_free()
	await frames(12)
	print("LIGHTING checks=",checks," failures=",failures)
	get_tree().quit(1 if failures else 0)
