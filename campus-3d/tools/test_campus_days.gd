extends "res://tools/test_campus_life.gd"
## Real player input, rendering and Godot body/mesh checks on an in-memory profile.
var frame_no:=0
var video:=false
var count:=0
var outside:=0
var track:=PackedByteArray()
var recording:=false

func record_hit(clip:AudioStreamWAV,gain:float) -> void:
	if not recording: return
	var pcm:=clip.data
	var base:=frame_no*1600
	if track.size()<base+pcm.size(): track.resize(base+pcm.size())
	for i in range(0,pcm.size(),2):
		var sample:=track.decode_s16(base+i)+roundi(gain*pcm.decode_s16(i))
		track.encode_s16(base+i,clampi(sample,-32768,32767))

func frames(n:int,record:=false) -> void:
	recording=video and record
	for j in n:
		await get_tree().process_frame
		if video and record and j%2==0:
			await RenderingServer.frame_post_draw
			var pixels:=get_viewport().get_texture().get_image()
			pixels.save_png("res://tools/qa/days_movie/%05d.png"%frame_no)
			frame_no+=1
	recording=false

func key(code:Key,down:bool) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.keycode=code
	e.pressed=down
	Input.parse_input_event(e)

func stand(pos:Vector3) -> void:
	c.player.position=pos+Vector3.UP*.035
	c.player.velocity=Vector3.ZERO
	c.preview.previous_position=c.player.position
	c.crowd.tick(.31,c.player,false)

func simulate(b,charge:float,angle:float=0.) -> bool:
	b.aim=angle
	b.press()
	b.advance(charge*1.32)
	b.release()
	for j in 241: b.advance(1./60.)
	return b.made

func run() -> void:
	capture=OS.get_cmdline_user_args().has("--capture")
	video=OS.get_cmdline_user_args().has("--video")
	if video: DirAccess.make_dir_recursive_absolute("res://tools/qa/days_movie")
	Game.profile_path=""
	Game.state={"name":"校园漫步","stars":810,"guided":true,"experiment":{"completed":true},"events":{},"settings":{"reduce_motion":false}}
	main=preload("res://main.tscn").instantiate()
	add_child(main)
	main._enter_campus()
	c=main.campus
	c.timetable.minute_override=9*60+35
	c.timetable.update()
	life=c.life
	book=life.journal()
	check(c.directory.find_entries("east","篮球场","marker").size()==21,"search indoor and outdoor courts")
	check(c.directory.find_entries("east","教室","marker").size()>=16,"search classrooms")
	await frames(3)
	c.set_atlas(false)
	c._choose_perspective(true)
	await frames(34)
	await shot("daily_spawn")
	check(not c.crowd.active.is_empty(),"street visible by East spawn")
	await frames(124 if video else 1,true)
	var line:Dictionary=c.crowd.lanes[0]
	var route=c.crowd.walkers[line.ids[0]].curve
	var here:Vector3=route.sample_baked(23.)
	var ahead:Vector3=route.sample_baked(34.)-here
	c.preview.follow.entry_choices.clear()
	c.preview.follow.yaw=atan2(ahead.x,ahead.z)
	c.preview.follow.pitch=.098
	stand(here)
	c.preview.student_body.face(ahead)
	await frames(14)
	await shot("daily_street")
	await frames(78 if video else 5,true)
	open("p10620")
	click("Classroom")
	await frames(3)
	var study=main.overlay
	check(study.classroom and study.pupils.size()>10,"classmates")
	await shot("daily_class")
	key(KEY_F,true)
	await frames(2)
	key(KEY_F,false)
	await frames(96 if video else 5,true)
	await keypress(KEY_C)
	await shot("daily_desk")
	await frames(46 if video else 5,true)
	study._study(5.2)
	check(book.stamps.has("p10620"),"take notes")
	await keypress(KEY_ESCAPE)
	check(not c.paused,"return from classroom")
	open("p10631")
	click("Classroom")
	main.overlay._study(5.2)
	check(not book.stamps.has("p10631"),"notes cannot bypass basketball")
	await keypress(KEY_ESCAPE)
	open("p10631")
	click("Activity")
	check(main.overlay.find_child("Hit",true,false)==null,"no remote gold meter")
	click("Outdoor")
	check(c.guide.leg.kind=="court","basketball navigation")
	var spot:Vector3=c.guide.leg.stop
	check(spot.distance_to(c.player.position)>3. and c.guide.points.size()>1,"route without teleport")
	main._on_visit({"kind":"shoot","id":c.guide.leg.id})
	await frames(2)
	check(not c.paused and not main._overlay_valid(),"remote shot denied")
	c.set_atlas(true)
	await shot("daily_route")
	c.set_atlas(false)
	stand(spot)
	await frames(2)
	await keypress(KEY_F)
	var session=main.overlay
	if video: session.sounds.played.connect(record_hit)
	check(session.on_court() and session.ready_to_play,"actually at the outdoor hoop")
	await shot("daily_outdoor")
	key(KEY_SPACE,true)
	await frames(49,true)
	key(KEY_SPACE,false)
	await frames(17,true)
	await shot("daily_release",1)
	await frames(32,true)
	await shot("daily_arc",1)
	await frames(150,true)
	check(session.made==1,"keyboard shot scores")
	await keypress(KEY_ESCAPE)
	check(not c.paused and c.player.position.distance_to(spot)<.25,"outdoor exit restores original player")
	c.guide.clear()
	check(c.switch_region("middle",false),"load middle")
	await frames(3)
	open("p10777")
	click("Activity")
	await frames(6)
	var gym=main.overlay
	if video: gym.sounds.played.connect(record_hit)
	check(gym.indoor and not gym.ready_to_play and not gym.on_court(),"gym entrance")
	gym._down()
	check(not gym.ready_to_play,"must reach the court")
	await shot("daily_gym")
	await frames(234 if video else 14,true)
	key(KEY_W,true)
	await frames(75,true)
	key(KEY_W,false)
	await frames(3)
	check(gym.on_court(),"walk into shooting lane")
	check(gym.basket.waiting and gym.basket.cpu.visible and gym.basket.partner.visible,"teammates yield")
	await keypress(KEY_F)
	check(gym.ready_to_play,"start real shot")
	var ball=gym.basket
	await shot("daily_aim")
	for n in 2:
		key(KEY_SPACE,true)
		await frames(roundi(1.32*60.*(ball.target_power() if n==1 else .25)),true)
		key(KEY_SPACE,false)
		await frames(18,true)
		if n==1: await shot("daily_jump",1)
		await frames(32,true)
		if n==1: await shot("daily_gym_arc",1)
		await frames(40,true)
		if n==1: await shot("daily_net",1)
		await frames(118,true)
		print("SHOT ",ball.outcome," makes=",gym.made," tries=",gym.tries)
	check(gym.made==1 and gym.tries==2,"miss then make in gym")
	if video:
		var audio:=AudioStreamWAV.new()
		audio.mix_rate=24000
		audio.format=AudioStreamWAV.FORMAT_16_BITS
		track.resize(frame_no*1600)
		audio.data=track
		check(audio.save_to_wav("res://tools/qa/days_movie/court.wav")==OK,"audio track")
	check(not simulate(ball,ball.target_power(),.148),"off-axis shot misses")
	check(simulate(ball,ball.target_power()),"indoor make")
	check(simulate(ball,ball.target_power()) and book.stamps.has("p10777"),"indoor credit")
	for loc in [Vector3(2.23,.04,2.67),Vector3(-2.2,.04,6.12),Vector3(0,.04,5.57)]:
		gym.hero.position=loc
		check(simulate(ball,ball.target_power()),"aim at different distances "+str(loc))
	await keypress(KEY_R)
	check(not gym.ready_to_play,"change station")
	await keypress(KEY_ESCAPE)
	check(not c.paused and c.region.id=="middle","restore gym exit")
	await frames(3)
	for region in c.regions:
		if region!=c.region.id: check(c.switch_region(region,false),region)
		c.set_atlas(false)
		await frames(3)
		var traffic=c.crowd
		var index=preload("res://scripts/world/campus_walk_routes.gd").new()
		index.configure(region)
		var spawn=c.preview.design_position(c.preview.data.spawn)
		stand(spawn)
		check(traffic.active.size()>=4,"pedestrians by "+region+" spawn")
		print("SPAWN ",region," walkers within ",traffic.RANGE,"m=",traffic.active.size())
		for id in life.rooms.classes:
			if life.places[id].region!=region: continue
			open(id)
			click("Classroom")
			var room=main.overlay
			check(room.classroom and room.pupils.size()==15 and room.lesson==life.rooms.classes[id],"classroom "+id)
			await keypress(KEY_ESCAPE)
		count+=traffic.walkers.size()
		var id:int=traffic.lanes[0].ids[0]
		var pos:Vector3=traffic._position(traffic.walkers[id],traffic.clock)
		stand(pos+Vector3(.6,0,0))
		check(traffic.active.has(id),"rig near path "+region)
		traffic.tick(.34,c.player,false)
		check(traffic.active.size()<=traffic.MAX_WALKERS,"bounded actor pool")
		for row in life.routines[region].hoops:
			var target:Vector3=life.vec(row.mark)
			check(c.is_walkable(target) and clear_foot(target),"physical court "+row.id)
			check(not index.route(spawn,target).is_empty(),"can reach "+row.id)
			stand(target)
			check(traffic.court_at(target).get("id")==row.id,"correct basket "+row.id)
			c._speak()
			var practice=main.overlay
			var hoop=practice.basket
			check(simulate(hoop,hoop.target_power()),"valid make "+row.id)
			check(not simulate(hoop,.04),"short shot "+row.id)
			outside+=1
			main._close_overlay()
			await frames(1)
		print("DAILY ",region," paths=",traffic.lanes.size()," walkers=",traffic.walkers.size()," active=",traffic.active.size()," hoops=",traffic.courts.size())
	check(outside==36 and life.courts.size()==18,"all outdoor hoops")
	check(Game.profile_path=="" and Game.state.stars==810,"isolated save")
	main.queue_free()
	# The last two simulated shots run in one frame. Allow the asynchronous
	# audio mixer to retire playback instances before shutting down the engine.
	await frames(40)
	print("CAMPUS_DAYS checks=",checks," failures=",failures," walkers=",count," hoops=",outside," movie_frames=",frame_no)
	get_tree().quit(1 if failures else 0)
