extends Control
## Synthetic old profile, real main/Blender campus, no access to the user's save.
var main
var c
var life
var book:Dictionary
var checks:=0
var failures:=0
var capture:=false
var visited:={}
var paths:=0
var walked:=0
var names:={}

func check(ok:bool, what:String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error("CAMPUS_LIFE "+what)

func shot(label:String,frames:int=3) -> void:
	if not capture: return
	for i in frames: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var snap:=get_viewport().get_texture().get_image()
	check(snap.save_png("res://tools/qa/npc_"+label+".png")==OK,label)

func click(id:String) -> void:
	var node:Button=main.overlay.find_child(id,true,false) if main._overlay_valid() else null
	check(is_instance_valid(node),"button "+id)
	if is_instance_valid(node): node.pressed.emit()

func _ready() -> void:
	call_deferred("run")

func keypress(code:Key) -> void:
	for down in [true,false]:
		var event:=InputEventKey.new()
		event.physical_keycode=code
		event.keycode=code
		event.pressed=down
		Input.parse_input_event(event)
		await get_tree().process_frame

func move_to(p:Dictionary,offset:float=0.0) -> void:
	c.player.position=p.stop+p.normal*offset+Vector3.UP*.022
	c.preview.previous_position=c.player.position
	c.player.velocity=Vector3.ZERO
	c.preview.student_body.face(-p.normal)
	c.neighbors.tick(.28,c.player,life,p.region,"",true)

func open(id:String) -> void:
	var p:Dictionary=life.places[id]
	move_to(p)
	c._speak()
	check(c.paused and main._overlay_valid() and main.overlay.place.id==id,"open "+id)

func frame_place(p:Dictionary) -> void:
	c.set_atlas(false)
	c._choose_perspective(true)
	c.preview.follow.entry_choices.clear()
	c.preview.follow.yaw=atan2(-p.normal.x,-p.normal.z)
	c.preview.follow.pitch=.07
	move_to(p,1.18)

func clear_foot(at:Vector3) -> bool:
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=c.player.get_child(0).shape
	query.transform=Transform3D(Basis.IDENTITY,at+Vector3.UP*.85)
	query.exclude=[c.player.get_rid(),c.preview.world.get_node("GroundCollision").get_rid()]
	return c.preview.world.get_world_3d().direct_space_state.intersect_shape(query).is_empty()

func trace_body(path:PackedVector3Array, id:String) -> void:
	# Set up at spawn, then sweep the player's actual capsule through every
	# segment. Verify the service prompt before any staged close-up.
	c.player.position=Vector3(path[0].x,.035,path[0].z)
	for target in path:
		var delta:Vector3=Vector3(target.x,.035,target.z)-c.player.position
		while delta.length()>.005:
			var hit=c.player.move_and_collide(delta.limit_length(.32),false,.001)
			if hit:
				check(false,"route "+id+" blocked by "+str(hit.get_collider().name)+" at "+str(c.player.position))
				return
			delta=Vector3(target.x,.035,target.z)-c.player.position
	check(life.nearest(c.region.id,c.player.position,"",c.neighbors.actors).get("id")==id,"on-foot prompt "+id)
	walked+=1

func initial() -> void:
	c.people_tab.pressed.emit()
	check(c.results.size()==13,"east NPC list")
	c.atlas_search.text="陈若禾"
	c.atlas_search.text_changed.emit("陈若禾")
	check(c.results.size()==1,"find a person by name")
	c.atlas_list.get_child(0).pressed.emit()
	check(c.guide.leg.id=="p10665" and c.guide.points.size()>1,"route to first host")
	await shot("map")
	await keypress(KEY_M)
	check(not c.map_open and not c.preview.third_person,"M starts overhead walking")
	move_to(life.places.p10665)
	await shot("overhead",12)
	await keypress(KEY_F)
	check(main._overlay_valid() and main.overlay.place.id=="p10665","physical F opens selected NPC")
	await shot("conversation_overhead")
	await keypress(KEY_ESCAPE)
	check(not main._overlay_valid() and not c.paused,"Esc restores play")
	c.guide.clear()
	c._sync_guidance()
	frame_place(life.places.p10665)
	await get_tree().process_frame
	await get_tree().process_frame
	await shot("residence",35)
	check(c.talk_button.visible,"prompt at first residence")
	await keypress(KEY_E)
	check(main._overlay_valid() and c.paused and not c.preview.input_enabled,"E opens conversation")
	check(main.overlay.message.text==life.people.hosts.p10665.returning,"repeat visit has a separate greeting")
	await shot("conversation")
	click("Ask")
	click("Reply")
	check(main.overlay.message.text==life.places.p10665.host.reply,"branch reply")
	click("Back")
	click("Errand")
	click("Accept")
	check(book.deliveries.p10665=="carrying","accept")
	await shot("errand")
	click("Route_p10633")
	check(not c.paused and c.guide.leg.id=="p10633","route out of dialog")
	c.set_atlas(true)
	c.journal_button.pressed.emit()
	check(main.overlay.message.text.contains("保温桶"),"journal keeps delivery")
	click("Route_p10633")
	c.guide.clear()
	frame_place(life.places.p10633)
	await shot("canteen",35)
	c._speak()
	click("Deliver")
	check(book.deliveries.p10665=="done" and life.arriving("p10633").is_empty(),"deliver once")
	click("Back")
	click("Activity")
	await shot("menu")
	click("Dish0")
	click("Leave")
	open("p10665")
	click("Share")
	check(book.box=="" and book.events.has("shared/p10665"),"can give a meal")
	click("Leave")
	open("p10633")
	click("Activity")
	click("Dish1")
	click("Leave")
	open("p10665")
	click("Activity")
	click("Eat")
	check(book.box=="","can eat at home")
	click("Again")
	click("Note2")
	click("Leave")
	open("p10665")
	click("Activity")
	check(main.overlay.message.text.contains("给我留盏灯"),"230 keeps its own note across visits")
	click("Leave")
	open("p10666")
	click("Activity")
	check(not main.overlay.message.text.contains("给我留盏灯"),"other residences have separate boards")
	click("Write")
	var note:LineEdit=main.overlay.find_child("NoteText",true,false)
	note.text="   "
	click("Post")
	check(not book.notes.has("p10666"),"no empty custom notes")
	note.text="五点在宿舍楼下见。"
	click("Post")
	check(book.notes.get("p10666")=="五点在宿舍楼下见。","custom note stored at the correct dorm")
	click("Leave")
	open("p10620")
	click("Feature")
	check(main._overlay_valid() and c.paused and c.experiment_approached,"indoor feature button")
	main._close_overlay()
	open("p10631")
	click("Feature")
	check(Game.state.events.youth,"original youth story")
	main._close_overlay()
	open("p10662")
	click("Activity")
	click("Book0")
	check(not book.loan.is_empty(),"borrow")
	click("Leave")
	await get_tree().process_frame

func run() -> void:
	capture=OS.get_cmdline_user_args().has("--capture")
	Game.profile_path=""
	Game.state={"name":"校园生活检查","stars":890,"experiment":{"completed":false,"records":[]},"guided":true,"events":{},"settings":{"reduce_motion":true}}
	main=preload("res://main.tscn").instantiate()
	add_child(main)
	main._enter_campus()
	c=main.campus
	life=c.life
	book=life.journal()
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(life.places.size()==218 and life.people.hosts.size()==36,"content counts")
	await initial()
	var router=preload("res://scripts/world/campus_walk_routes.gd").new()
	for region in c.regions:
		c.guide.clear()
		if region!=c.region.id: check(c.switch_region(region,false),region)
		c.set_atlas(false)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var spawn:Vector3=c.preview.design_position(c.preview.data.spawn)
		var platform:Vector3=c._entry_platform(c.marker_position(c._station()))
		check(router.configure(region),"walk data "+region)
		for p in life.regions[region]:
			check(c.is_walkable(p.stop) and clear_foot(p.stop),"clear building approach "+p.id)
			var path:PackedVector3Array=router.route(spawn,p.stop)
			var routed:bool=path.size()>=2 and Vector2(path[-1].x,path[-1].z).distance_to(Vector2(p.stop.x,p.stop.z))<.02
			check(routed,"exact route "+p.id)
			if routed:
				paths+=1
				trace_body(path,p.id)
			var arrival:PackedVector3Array=router.route(platform,p.stop)
			check(arrival.size()>=2,"route from station to "+p.id)
			if arrival.size()>=2: trace_body(arrival,p.id)
			check(c.neighbors.buildings.has(p.id),"facade "+p.id)
			check(life.nearest(region,p.stop,"",c.neighbors.actors).get("id")==p.id,"unambiguous "+p.id)
			if not p.host.is_empty():
				check(clear_foot(life.vec(p.geo.host)) and clear_foot(life.vec(p.geo.patrol)),"actor "+p.id)
				check(not names.has(p.host.name),"distinct host "+p.id)
				names[p.host.name]=true
			if capture and p.id in ["p10777","p10624","p10746","p17991","p10717"]:
				frame_place(p)
				Game.state.settings.reduce_motion=false
				await shot(p.id,26)
				Game.state.settings.reduce_motion=true
			open(p.id)
			if not p.host.is_empty():
				click("Ask")
				click("Reply")
				check(main.overlay.message.text==p.host.reply,p.id+" conversation")
				click("Back")
			await try_activity(p)
			visited[p.category.id]=true
			if main._overlay_valid(): main._close_overlay()
			check(not c.paused,"release walking "+p.id)
			if checks%11<5: await get_tree().process_frame
		for task in life.people.errands:
			if life.places[task.from].region!=region or book.deliveries.get(task.from)=="done": continue
			open(task.from)
			click("Errand")
			click("Accept")
			click("Route_"+task.to)
			check(not c.guide.points.is_empty(),"delivery route "+region)
			open(task.to)
			click("Deliver")
			check(book.deliveries[task.from]=="done","delivered "+region)
			click("Leave")
		print("LIFE region=",region," routes=",paths," people=",names.size()," checks=",checks," failures=",failures)
	c.set_atlas(true)
	c.journal_button.pressed.emit()
	await shot("journal")
	click("History")
	await shot("history")
	click("Next")
	click("Previous")
	click("Journal")
	click("Leave")
	check(visited.size()==life.categories.size(),"all activity types exercised")
	check(book.stamps.size()==life.places.size(),"every building can award a stamp")
	c.journal_button.pressed.emit()
	click("Friends")
	click("Person_p10665")
	check(main.overlay.footer.text.contains("红烧豆腐饭"),"friend remembers gift")
	await shot("friend")
	click("Route_p10665")
	check(c.guide.leg.kind=="bus" and not c.map_open,"friends route uses a bus to return to East")
	check(book.deliveries.size()==6 and book.chats.size()==36,"complete all quests and meet all hosts")
	check(int(Game.state.stars)==890 and Game.profile_path=="","isolated save and economy")
	var encoded:=JSON.stringify(Game.state)
	Game.state=JSON.parse_string(encoded)
	check(life.journal().deliveries.size()==6 and life.journal().notes.get("p10665")=="我去跑步，给我留盏灯。","survive a profile JSON round trip")
	main.queue_free()
	await get_tree().process_frame
	print("CAMPUS_LIFE_TEST checks=",checks," failures=",failures," routes=",paths," walked=",walked," people=",names.size()," activities=",visited.size()," stamps=",book.stamps.size())
	get_tree().quit(1 if failures else 0)

func try_activity(p:Dictionary) -> void:
	click("Activity")
	match p.category.id:
		"dorm":
			click("Note2" if p.id=="p10665" else "Note1")
			check(book.notes.has(p.id),"leave note")
		"food":
			click("Dish2")
			click("Again")
			click("Eat")
		"library":
			if p.id=="p10746":
				click("Return")
				check(book.loan.is_empty() and not book.returned.is_empty(),"cross-campus return")
			elif p.id=="p10662":
				check(not book.loan.is_empty(),"continues carrying")
			elif str(book.get("loan","")).is_empty(): click("Book1")
			else: click("Return")
		"stage": click("Act1")
		"sports","youth":
			if life.rules.training.get(p.id)=="投篮":
				if p.category.id=="youth":
					click("Outdoor")
					check(c.guide.leg.kind=="court" and not c.guide.points.is_empty(),"the story routes to a real court")
					c.player.position=c.guide.leg.stop
					c.preview.previous_position=c.player.position
					c.crowd.tick(.3,c.player,false)
					c._speak()
					c.guide.clear()
				else:
					check(main.overlay.indoor and not main.overlay.on_court(),"must walk in from gym entrance")
					main.overlay.hero.position=Vector3(0,.04,4.45)
					main.overlay._prepare()
				if p.id=="p10777": await shot("court",12)
				var basket=main.overlay.basket
				for trial in 3:
					basket.press()
					basket.advance(1.32*basket.target_power())
					basket.release()
					for frame in 241: basket.advance(1./60.)
				check(main.overlay.made==3,"scored three actual shots "+p.id)
			else:
				main.overlay.clock=0
				click("Hit")
				check(main.overlay.streak==0,"timing miss")
				for i in 3:
					main.overlay.clock=main.overlay.zone
					click("Hit")
				check(book.records[p.id]==3,"timing hits")
		"office":
			main.overlay.choices.get_child(0).pressed.emit()
			check(not c.guide.destination.is_empty(),"route from office")
			c.guide.clear()
		_:
			var q:Dictionary=life.practice(p)
			click("Choice"+str((q.answer+1)%q.options.size()))
			click("Retry")
			if p.category.id=="software": await shot("quiz")
			click("Choice"+str(q.answer))
			check(book.practice[p.id]>0,"practice "+p.id)
	check(book.stamps.has(p.id),"stamp "+p.id)
