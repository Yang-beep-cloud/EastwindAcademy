extends Control
## Classroom, gym and outdoor hoop activities are entered from the playable map.
## The outdoor game borrows the real student and camera; interiors own a viewport.
signal closed
const Basket=preload("res://scripts/world/campus_basket.gd")
const SkinUI=preload("res://scripts/world/campus_pixel_theme.gd")
const Crowd=preload("res://scripts/world/campus_crowd.gd")
var campus
var request:Dictionary
var place:Dictionary
var indoor:=false
var classroom:=false
var world:Node3D
var camera:Camera3D
var room_sun:DirectionalLight3D
var glazing:StandardMaterial3D
var light_time:=-1
var original_camera:Dictionary={}
var hero
var basket
var far_end
var title:Label
var hint:Label
var score:Label
var primary:Button
var extra:Button
var bar:ProgressBar
var panel:PanelContainer
var ready_to_play:=false
var last_text:=""
var elapsed:=0.
var made:=0
var tries:=0
var streak:=0
var best:=0
var pupils:Array=[]
var teacher
var chalk:Label3D
var closeup:=false
var lesson:Array
var study_time:=0.
var in_study:=false
var fans:Array=[]
var cheer:=0.
var scoreboard:Label3D
var sounds
var processed:=false

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme=SkinUI.create()
	indoor=request.kind!="shoot"
	classroom=request.kind=="classroom"
	if indoor:
		place=campus.life.nearest(campus.region.id,campus.player.position,request.id,campus.neighbors.actors)
		if place.get("id")!=request.id or (classroom and not campus.life.rooms.classes.has(request.id)) or (not classroom and request.id not in campus.life.rooms.gyms):
			_reject()
			return
		_room()
	else:
		var row:Dictionary=campus.crowd.court_at(campus.player.position)
		if row.is_empty() or row.id!=request.id:
			_reject()
			return
		place=campus.life.places.get(row.credit,{})
		basket=campus.crowd.courts[row.id]
		camera=campus.preview.camera
		original_camera={"transform":camera.transform,"fov":camera.fov,"near":camera.near,"projection":camera.projection,"size":camera.size,"environment":camera.environment}
		if not camera.environment: campus.preview.follow.enter(camera)
		hero=campus.preview.student_body
		campus.route_ribbon.hide()
	_hud()
	if classroom: _class()
	else:
		best=int(campus.life.journal().records.get("hoop/"+request.id,0))
		if indoor: _gym()
		else: _prepare()
		basket.resolved.connect(_result)
		sounds=preload("res://scripts/world/campus_ball_audio.gd").new()
		add_child(sounds)
		basket.impact.connect(sounds.play)
	processed=true

func _reject() -> void:
	Game.notice("请先走到对应楼前或球场的投篮区。")
	closed.emit.call_deferred()

func _room() -> void:
	var display:=TextureRect.new()
	display.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	display.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	display.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	display.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(display)
	var view:=SubViewport.new()
	view.own_world_3d=true
	view.size=Vector2i(640,400)
	view.msaa_3d=Viewport.MSAA_4X
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	display.add_child(view)
	display.texture=view.get_texture()
	world=Node3D.new()
	view.add_child(world)
	camera=Camera3D.new()
	world.add_child(camera)
	camera.near=.055
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("ffe5ad")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("e1f1ff")
	env.ambient_light_energy=.67
	camera.environment=env
	var sun:=DirectionalLight3D.new()
	room_sun=sun
	sun.light_color=Color("ffedc4")
	sun.light_energy=.67 if classroom else .48
	sun.rotation_degrees=Vector3(-49,-48,0)
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=45.
	sun.shadow_bias=.036
	world.add_child(sun)

func _room_windows(building:MeshInstance3D) -> void:
	# Change only this room's window glass. Books, court markings and
	# ceiling panels use other materials on the very same Blender mesh.
	for i in building.mesh.get_surface_count():
		var mat:=building.get_active_material(i) as StandardMaterial3D
		if mat and mat.resource_name.get_slice(".",0)=="Sky":
			glazing=mat.duplicate()
			glazing.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
			building.set_surface_override_material(i,glazing)
			break
	_indoor_light()

func _indoor_light() -> void:
	var clock=campus.timetable
	if light_time==clock.seconds: return
	light_time=clock.seconds
	if glazing:
		glazing.albedo_color=Color("202d57").lerp(Color("a2e1f2"),clock.daylight).lerp(Color("f8ac87"),clock.twilight)
	room_sun.light_energy=lerpf(.24,.67 if classroom else .48,clock.daylight)
	room_sun.light_color=Color("ffedc4").lerp(Color("ffb07a"),clock.twilight)
	camera.environment.ambient_light_color=Color("fff0da").lerp(Color("e1f1ff"),clock.daylight)
	camera.environment.ambient_light_energy=lerpf(.62,.67,clock.daylight)

func _hud() -> void:
	var top:=PanelContainer.new()
	top.position=Vector2(28,70 if not indoor else 22)
	add_child(top)
	var col:=AppUI.column(3)
	top.add_child(col)
	title=AppUI.label("",20,AppUI.GOLD)
	col.add_child(title)
	score=AppUI.label("",16,AppUI.MINT)
	col.add_child(score)
	var leave:=AppUI.button("离开   Esc",func():closed.emit())
	leave.name="Leave"
	leave.position=Vector2(1127,top.position.y)
	leave.custom_minimum_size.x=122
	leave.focus_mode=Control.FOCUS_NONE
	add_child(leave)
	panel=PanelContainer.new()
	panel.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	panel.offset_left=60
	panel.offset_right=-60
	panel.offset_bottom=-22
	panel.offset_top=-119
	add_child(panel)
	var row:=AppUI.row(17)
	panel.add_child(row)
	var stack:=AppUI.column(6)
	stack.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	row.add_child(AppUI.expand(stack))
	hint=AppUI.paragraph("",17,Color("fff4d8"))
	stack.add_child(hint)
	bar=ProgressBar.new()
	bar.max_value=1.
	bar.step=.001
	bar.show_percentage=false
	bar.custom_minimum_size.y=13
	bar.add_theme_stylebox_override("background",SkinUI.frame(Color("0b2231"),Color("254653"),0,0))
	bar.add_theme_stylebox_override("fill",SkinUI.frame(Color("61cbbb"),Color("83ead6"),0,0))
	stack.add_child(bar)
	bar.hide()
	extra=AppUI.button("",_secondary)
	extra.focus_mode=Control.FOCUS_NONE
	extra.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	row.add_child(extra)
	primary=AppUI.button("")
	primary.name="Action"
	primary.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	primary.focus_mode=Control.FOCUS_NONE
	primary.add_theme_stylebox_override("normal",SkinUI.frame(Color("19635d"),Color("6fcaaa"),15,8))
	primary.button_down.connect(_down)
	primary.button_up.connect(_up)
	row.add_child(primary)

func _label(parent:Node3D,value:String,pos:Vector3,px:float) -> Label3D:
	var node:=Label3D.new()
	parent.add_child(node)
	node.text=value
	node.position=pos
	node.pixel_size=px
	node.font_size=54
	node.outline_size=0
	node.modulate=Color("fff6cf")
	node.double_sided=false
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

func _student(at:Vector3,i:int,face:Vector3,player:=false):
	var student=Basket.BODY.new()
	world.add_child(student)
	student.position=at
	student.face(face)
	if player:
		student.dress(campus.preview.student_body.active_color)
		return student
	student.dress(Crowd.COLORS[posmod(i,Crowd.COLORS.size())])
	student.model.find_child("CampusSatchel",true,false).hide()
	student.idle_clock=float(i)*1.34
	if i%4==0: campus.neighbors._piece(student.joints.Neck,"BookSpecs")
	if i%4==1: campus.neighbors._piece(student.joints.Neck,"RibbonHair")
	if i%5==2: campus.neighbors._piece(student.joints.Neck,"TopKnot")
	if i%4==3: campus.neighbors._piece(student.joints.Neck,"SidePart")
	var hair:=Color(["423048","7b4147","874e3a","3e323a"][i%4])
	for mesh in student.joints.Neck.find_children("*","MeshInstance3D",true,false):
		if mesh.name in ["PixelHair","RibbonHair","TopKnot","SidePart"]: campus.neighbors._style_hair(mesh,hair)
	return student

func _class() -> void:
	lesson=campus.life.rooms.classes[place.id]
	_room_windows(Basket.piece(world,"Classroom"))
	_label(world,lesson[1],Vector3(-1.62,2.48,-4.745),.0064)
	chalk=_label(world,lesson[2],Vector3(.44,1.86,-4.744),.0055)
	teacher=_student(Vector3(-1.8,0,-3.94),8,Vector3.BACK)
	var i:=0
	for z in [-1.8,-.22,1.36,2.94]:
		for x in [-3.47,-2.05,-.63,1.42,2.84]:
			i+=1
			var at:=Vector3(x,0,z)
			Basket.piece(world,"Desk",at)
			# Leave a sight line from the third row to the teacher and board.
			if i in [2,8,11,17,19]: continue
			var pupil=_student(at,i,Vector3.FORWARD,i==13)
			if i==13: hero=pupil
			var pencil:=Basket.piece(world,"Pencil",at+Vector3(-.21,.84,-.38))
			pupils.append({"actor":pupil,"index":i,"pencil":pencil,"base":at})
	title.text=str(campus.region.label)+"  /  "+str(lesson[0])
	score.text="课堂笔记    ·    "+str(lesson[1])
	hint.text="你在第三排。按 F 和同学一起记笔记，按 C 切换座位与全景。"
	primary.text="一起自习  F"
	extra.text="座位视角  C"
	_frame_class()

func _frame_class() -> void:
	camera.fov=61. if not closeup else 58.
	camera.position=Vector3(3.99,2.62,4.63) if not closeup else Vector3(-.52,1.39,.99)
	camera.look_at(Vector3(-.75,.92,-1.39) if not closeup else Vector3(-.8,1.58,-4.8))
	hero.visible=not closeup

func _study(delta:float) -> void:
	for row in pupils:
		var actor=row.actor
		var t:float=elapsed+row.index*1.87
		var jot:bool=(actor==hero and in_study) or fposmod(t,7.3)<4.68
		var hand:bool=actor!=hero and row.index%4==0 and fposmod(t,14.)>12.25
		actor.step(Vector3.ZERO,delta,false)
		var j:Dictionary=actor.joints
		j.Pelvis.position.y=actor.home.Pelvis.y-.335
		j.Spine.rotation.x=.177 if jot else .04
		j.Neck.rotation.x=.29+.035*sin(t*2.8) if jot else -.085
		j.Neck.rotation.y=sin(t*.86)*.13
		for side in ["L","R"]:
			j["Hip"+side].rotation.x=-1.55
			j["Knee"+side].rotation.x=1.55
			j["Ankle"+side].rotation.x=0.
			j["Shoulder"+side].rotation=Vector3(-.68,-.29 if side=="R" else .24,0.)
			j["Elbow"+side].rotation.x=-1.14
		if hand:
			j.ShoulderL.rotation=Vector3(-2.62,.06,-.29)
			j.ElbowL.rotation.x=-.43
		if jot:
			j.ShoulderR.rotation.y+=sin(t*6.)*.12
			j.ElbowR.rotation.x+=cos(t*9.)*.04
		row.pencil.position=Vector3(row.base.x-.178+sin(t*6.)*.049,.842,row.base.z-.364+cos(t*9.)*.015)
		row.pencil.visible=jot
	teacher.step(Vector3.ZERO,delta,false)
	teacher.joints.ShoulderL.rotation.x=-1.49+sin(elapsed*1.65)*.44
	teacher.joints.ShoulderL.rotation.z=-.76
	teacher.joints.Neck.rotation.y=.44*sin(elapsed*.62)
	if in_study:
		study_time+=delta
		bar.value=study_time/5.
		if study_time>=5.:
			in_study=false
			primary.disabled=false
			var note:="课堂笔记 · "+str(lesson[1])
			campus.life.journal().events["study/"+place.id]=note
			if campus.life.rules.training.get(place.id)=="投篮":
				Game.save()
				hint.text="已记下"+str(lesson[1])+"笔记。去篮球场投进三球，领取楼栋印章。"
			else: hint.text=campus.life.save_action(place,note)+"    /    "+str(lesson[2])
			primary.text="再读一遍  F"

func _gym() -> void:
	# The roof and floor are one mesh. Let sunlight reach the players.
	var hall:=Basket.piece(world,"Gym")
	hall.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_room_windows(hall)
	scoreboard=_label(world,"中 国 科 大    /    篮 球 训 练",Vector3(0,4.54,-4.25),.0046)
	for i in 9:
		var tier:float=[0,0,2,2,0,1,0,1,1][i]
		var side:float=-1. if i<6 else 1.
		var z:float=[-.64,.41,2.5,3.38,4.7,6.9,1.04,4.55,5.67][i]
		fans.append(_student(Vector3(side*(8.49+tier*.53),.095+tier*.45,z),i+6,Vector3(-side,0,0)))
	basket=Basket.new()
	world.add_child(basket)
	basket.setup({},true)
	basket.enable_scrimmage(1)
	basket.mark.show()
	far_end=Basket.new()
	world.add_child(far_end)
	far_end.position.z=25.
	far_end.rotation.y=PI
	far_end.setup({},true)
	far_end.enable_scrimmage(2)
	hero=_student(Vector3(0,.04,8.85),5,Vector3.FORWARD,true)
	title.text=campus.life.short_label(place)+"  /  场内"
	score.text="半场训练    ·    走到白色脚印附近"
	extra.hide()
	_walk_gym(0.)
	_spectators(0.)

func _spectators(delta:float) -> void:
	cheer=maxf(0.,cheer-delta)
	var focus:Vector3=basket.ball.position if basket.ball.visible else hero.position
	for i in fans.size():
		var fan=fans[i]
		fan.step(Vector3.ZERO,delta,false)
		var j:Dictionary=fan.joints
		var t:float=elapsed+i*1.74
		var celebrate:=cheer>float(i%3)*.125
		j.Pelvis.position.y=fan.home.Pelvis.y-.335
		j.Spine.rotation.x=.12+.08*sin(t*1.1)
		j.Neck.rotation.y=clampf(fan.to_local(focus).x*.11,-.75,.75)
		j.Neck.rotation.x=clampf((fan.position.y+1.26-focus.y)*.09,-.34,.32)
		for side in ["L","R"]:
			j["Hip"+side].rotation.x=-1.55
			j["Knee"+side].rotation.x=1.52+sin(t*2.)*.11
			j["Shoulder"+side].rotation.x=-2.48+.34*sin(t*13.) if celebrate else -.52
			j["Elbow"+side].rotation.x=-.48 if celebrate else -.82

func on_court() -> bool:
	if not indoor:
		return campus.crowd.court_at(campus.player.position).get("id")==request.id
	return absf(hero.position.x)<2.32 and hero.position.z>2.55 and hero.position.z<6.24

func _walk_gym(delta:float) -> void:
	var dir:=Vector3(float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))-float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),0.,
		float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))-float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))).limit_length()
	var old:Vector3=hero.position
	hero.position=(old+dir*3.55*delta).clamp(Vector3(-7.42,.04,1.),Vector3(7.42,.04,13.45))
	hero.step(hero.position-old,delta,false)
	var reached:=on_court()
	basket.share_court(delta,hero.position)
	primary.disabled=not reached
	primary.text="准备投篮  F" if reached else "走进投篮区"
	hint.text="按 F 站稳，按住空格蓄力再松开。" if reached else "WASD / 方向键移动    ·    走近篮筐前的白色脚印，再按 F。"
	camera.fov=60.
	camera.position=hero.position+Vector3(1.47,2.74,4.36)
	camera.look_at(hero.position+Vector3(-.38,1.24,-3.28))

func _prepare() -> void:
	if ready_to_play or not on_court(): return
	ready_to_play=true
	basket.hand_over()
	basket.ready_player(hero)
	extra.text="换站位  R"
	extra.show()
	primary.disabled=false
	primary.text="按住蓄力  空格"
	title.text=campus.life.short_label(place)+"  /  馆内投篮" if indoor else campus.crowd.nearby.get("label","室外篮球场")+"  /  投篮训练"
	var foot:Vector3=basket.local_foot()
	var dist:=Vector2(foot.x,foot.z).length()
	var forward:Vector3=basket.global_basis*basket.aim_point()
	var side:=forward.cross(Vector3.UP)
	var center:Vector3=basket.global_position-forward*dist*.5+Vector3.UP*2.04
	camera.projection=Camera3D.PROJECTION_PERSPECTIVE
	camera.near=.06
	camera.fov=53.
	camera.global_position=center+side*(4.85+.27*dist)-forward*2.64+Vector3.UP*.54
	camera.look_at(center)
	bar.show()
	_update_hint()

func _update_hint() -> void:
	score.text="命中 %d / %d    ·    连中 %d    ·    最佳 %d"%[made,tries,streak,best]
	var foot:Vector3=basket.local_foot()
	var dist:=Vector2(foot.x,foot.z).length()
	if basket.state in ["ready","charge"]:
		hint.text="%.1f 米   ·   A / D 微调 %.1f°   ·   参考力度 %d%%   ·   当前 %d%%"%[dist,rad_to_deg(basket.aim),roundi(basket.target_power()*100),roundi(basket.power*100)]
		if last_text.is_empty(): hint.text+="\n按住空格蓄力，松开出手。本轮投进三球完成训练。"
		if not last_text.is_empty(): hint.text+="\n"+last_text
		primary.text="松开出手" if basket.state=="charge" else "按住蓄力  空格"
	else:
		hint.text=last_text if not last_text.is_empty() else "看球的落点，下一球可以调整力度。"
		primary.text="回球中" if basket.state=="return" else "出手"
	bar.value=basket.power
	extra.disabled=basket.state!="ready"

func _result(success:bool, reason:String) -> void:
	if not ready_to_play: return
	tries+=1
	streak=streak+1 if success else 0
	best=maxi(best,streak)
	last_text=reason
	if not success: return
	made+=1
	CampusContracts.on_shot_made()
	cheer=1.12
	if indoor: scoreboard.text="命 中    %02d      /      连 中    %02d"%[made,streak]
	var book:Dictionary=campus.life.journal()
	var id:String="hoop/"+request.id
	book.records[id]=maxi(int(book.records.get(id,0)),best)
	if not place.is_empty():
		book.records[place.id]=maxi(int(book.records.get(place.id,0)),best)
		if made==3:
			last_text+="   ·   "+campus.life.save_action(place,"球场实训 · 命中三球")
			return
	Game.save()
	last_text+="   ·   本轮目标 %d / 3"%made if made<=3 else "   ·   继续挑战连中纪录"

func _secondary() -> void:
	if classroom:
		closeup=not closeup
		extra.text="全景视角  C" if closeup else "座位视角  C"
		_frame_class()
	elif ready_to_play and basket.state=="ready":
		if indoor:
			ready_to_play=false
			basket.reset_player()
			score.text="半场训练    ·    走到白色脚印附近"
			bar.hide()
			extra.hide()
			_walk_gym(0.)
		else: closed.emit()

func _down() -> void:
	if classroom:
		if not in_study:
			in_study=true
			study_time=0.
			primary.disabled=true
			bar.show()
			hint.text="正在记笔记    ·    "+str(lesson[2])
	elif not ready_to_play: _prepare()
	elif basket.state=="ready":
		last_text=""
		basket.press()

func _up() -> void:
	if ready_to_play: basket.release()

func _process(delta:float) -> void:
	if not processed or is_queued_for_deletion(): return
	if indoor: _indoor_light()
	elapsed+=delta
	if classroom:
		_study(delta)
		return
	if indoor:
		far_end.practice(delta)
		_spectators(delta)
	if not ready_to_play:
		_walk_gym(delta)
		return
	if indoor: basket.share_court(delta,hero.position)
	else: campus.crowd.tick(delta,campus.player,false)
	if basket.state in ["ready","charge"]:
		var steer:=float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A))
		basket.aim=clampf(basket.aim+steer*delta*.115,-.16,.16)
	basket.advance(delta)
	_update_hint()

func _input(event:InputEvent) -> void:
	if not processed or is_queued_for_deletion() or not event is InputEventKey or event.echo: return
	var key=event.physical_keycode
	if key==KEY_SPACE and ready_to_play:
		if event.pressed: _down()
		else: _up()
	elif key==KEY_F and event.pressed and not ready_to_play: _down()
	elif event.pressed and ((key==KEY_C and classroom) or (key==KEY_R and ready_to_play)): _secondary()
	else: return
	get_viewport().set_input_as_handled()

func _exit_tree() -> void:
	if indoor or original_camera.is_empty() or not is_instance_valid(camera): return
	if is_instance_valid(basket):
		basket.resolved.disconnect(_result)
		if is_instance_valid(sounds): basket.impact.disconnect(sounds.play)
		basket.reset_player()
	camera.transform=original_camera.transform
	camera.fov=original_camera.fov
	camera.near=original_camera.near
	camera.size=original_camera.size
	camera.projection=original_camera.projection
	camera.environment=original_camera.environment
