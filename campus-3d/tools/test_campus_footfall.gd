extends "res://tools/test_campus_days.gd"
## Compare a street and six entry points in the live game. Count only moving
## students in the camera frustum, excluding the separate building hosts.
var baseline:=false
var sample_frames:=90

func measure(label:String) -> void:
	await frames(34)
	var counts:=[0,0,0]
	var start:=Time.get_ticks_usec()
	var times:Array[int]=[]
	var last:=start
	for i in sample_frames:
		await get_tree().process_frame
		var now:=Time.get_ticks_usec()
		times.append(now-last)
		last=now
		if i%10!=0: continue
		var crowd=c.crowd
		check(crowd.active.size()<=crowd.MAX_WALKERS,label+" visible limit")
		for person in crowd.active.values():
			if not person.visible: continue
			var point:Vector3=person.global_position+Vector3.UP
			counts[0]+=1
			if c.preview.camera.is_position_in_frustum(point):
				counts[1]+=1
				if person.position.distance_to(c.player.position)<25.: counts[2]+=1
	times.sort()
	var samples:=float(sample_frames)/10.
	print("TRAFFIC ",label," active=%.1f in_camera=%.1f near_camera=%.1f mean_ms=%.1f p95_ms=%.1f"%[counts[0]/samples,counts[1]/samples,counts[2]/samples,(last-start)/float(sample_frames)/1000.,times[int(sample_frames*.95)]/1000.])
	if not baseline:
		check(counts[0]/samples>=20.,"busy "+label)
		check(counts[1]/samples>=5.,"visible "+label)
	await shot(("before_" if baseline else "crowd_")+label)

func run() -> void:
	baseline=OS.get_cmdline_user_args().has("--baseline")
	capture=OS.get_cmdline_user_args().has("--capture")
	Game.profile_path=""
	Game.state={"name":"校园漫步","stars":810,"guided":true,"experiment":{"completed":true},"events":{},"settings":{"reduce_motion":false}}
	main=preload("res://main.tscn").instantiate()
	add_child(main)
	main._enter_campus()
	c=main.campus
	c.timetable.minute_override=9*60+35
	c.timetable.update()
	await frames(3)
	for region in c.regions:
		if region!=c.region.id: check(c.switch_region(region,false),region)
		c.set_atlas(false)
		c._choose_perspective(true)
		await measure(region)
		if region in ["east","north","hightech"]:
			var route=c.crowd.walkers[0].curve
			var here:Vector3=route.sample_baked(23.)
			var ahead:Vector3=route.sample_baked(34.)-here
			c.preview.follow.entry_choices.clear()
			c.preview.follow.yaw=atan2(ahead.x,ahead.z)
			c.preview.follow.pitch=.098
			stand(here)
			c.preview.student_body.face(ahead)
			await measure("street" if region=="east" else region+"_road")
	check(Game.profile_path=="","isolated save")
	main.queue_free()
	await frames(2)
	print("FOOTFALL checks=",checks," failures=",failures)
	get_tree().quit(1 if failures else 0)
