extends "res://tools/test_campus_days.gd"

var retained:=0
var pedestrian_steps:=0
var trips:={}
var pop_out:=0
var pop_in:=0
var reversed:=0
var jumps:=0
var escaped:=0

func expected(m:int) -> String:
	if m>=1380 or m<420: return "夜间"
	if (m>=470 and m<565) or (m>=585 and m<680) or (m>=840 and m<935) or (m>=955 and m<1050):
		return "上课"
	if m>=750 and m<810: return "午休"
	return "课外"

func set_time(minute:int) -> void:
	c.timetable.minute_override=minute
	c.timetable.update()

func advance_traffic(seconds:float) -> void:
	var crowd=c.crowd
	var cam:Camera3D=c.preview.camera
	for step in roundi(seconds*10):
		var positions:={}
		var instances:={}
		var progress:={}
		for id in crowd.active:
			var actor=crowd.active[id]
			positions[id]=actor.position
			instances[id]=actor.get_instance_id()
			progress[id]=crowd.walkers[id].progress
		crowd.tick(.1,c.player,false)
		for id in positions:
			var pt:Vector3=positions[id]
			var seen:=cam.is_position_in_frustum(pt+Vector3.UP) or cam.is_position_in_frustum(pt+Vector3.UP*1.65)
			if seen:
				if not crowd.active.has(id) or not crowd.active[id].visible or instances[id]!=crowd.active[id].get_instance_id(): pop_out+=1
				else: retained+=1
			if not crowd.active.has(id): continue
			var row:Dictionary=crowd.walkers[id]
			var current:Vector3=crowd.active[id].position
			if current.distance_to(pt)>.31: jumps+=1
			if (row.progress-progress[id])*row.heading<-.001: reversed+=1
			if row.door!="": trips[id]=row.door
			if step%10==0 and not crowd.router.contains(current):
				if escaped<11: print("CHECK_POINT ",id," at ",current," door ",row.door," step ",row.turn," detour ",row.detour, " path ",row.path.slice(maxi(0,row.turn-1),row.turn+1))
				escaped+=1
			pedestrian_steps+=1
		for id in crowd.active:
			if not positions.has(id) and cam.is_position_in_frustum(crowd.active[id].position+Vector3.UP): pop_in+=1

func run() -> void:
	capture=OS.get_cmdline_user_args().has("--capture")
	video=OS.get_cmdline_user_args().has("--video")
	Game.profile_path=""
	Game.state={"name":"校园漫步","guided":true,"experiment":{"completed":true},"events":{},"settings":{"reduce_motion":false}}
	main=preload("res://main.tscn").instantiate()
	add_child(main)
	main._enter_campus()
	c=main.campus
	var utc:=floori(Time.get_unix_time_from_system()/60.)
	check(c.timetable.minute==posmod(utc+480,1440),"Beijing time")
	for minute in 1440:
		check(c.timetable.period_at(minute).name==expected(minute),"minute "+str(minute))
	check(c.timetable.period_at(1440).name=="夜间","cross midnight")
	if video:
		DirAccess.make_dir_recursive_absolute("res://tools/qa/days_movie")
		set_time(584)
		c.set_atlas(false)
		c._choose_perspective(true)
		await frames(22)
		await frames(180,true)
		print("BELL before ",c.crowd.active.size())
		set_time(585)
		await frames(1020,true)
		print("BELL after ",c.crowd.active.size()," frames=",frame_no)
	var densities:=[]
	for minute in [575,600,765,1410]:
		set_time(minute)
		check(c.switch_region("east",false),"load")
		c.set_atlas(false)
		c._choose_perspective(true)
		await frames(70)
		var n:int=c.crowd.active.size()
		densities.append(n)
		check(c.time_label.text==c.timetable.text,"HUD "+str(minute))
		print("PERIOD ",c.timetable.text," walkers=",n," limit=",c.crowd.limit)
		await shot("hour_"+str(minute))
	check(densities==[52,18,13,7],"peak / classes / lunch / night "+str(densities))
	# Stay at the same intersection while two bells ring, without a map reset.
	for minute in [469,470,565,585,750,810,1379,1380,0,420]:
		set_time(minute)
		advance_traffic(14.)
		print("TRANSITION ",c.timetable.text," active=",c.crowd.active.size()," limit=",c.crowd.limit)
	# Walk the camera around the same intersection and check the other lens.
	for rotation in 8:
		c.preview.follow.orbit(114.,0.)
		await frames(3)
		advance_traffic(2.)
	c._choose_perspective(false)
	await frames(4)
	set_time(1425)
	advance_traffic(24.)
	check(trips.size()>5,"walkers continue to buildings")
	check(retained>1000,"measured in-frame positions")
	check(pop_out==0 and pop_in==0,"on-camera discharge or spawn")
	check(reversed==0 and jumps==0,"continuous one-way movement")
	check(escaped==0,"routes stay on walk mesh")
	check(Game.profile_path=="","isolated save")
	print("CONTINUITY steps=",pedestrian_steps," retained=",retained," journeys=",trips.size()," despawns=",pop_out," spawns=",pop_in," reversed=",reversed," jumps=",jumps," outside=",escaped)
	main.queue_free()
	await frames(3)
	print("CAMPUS_CLOCK checks=",checks," failures=",failures)
	get_tree().quit(1 if failures else 0)
