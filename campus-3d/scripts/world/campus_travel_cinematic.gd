extends Control
## Native transition overlay. The caller changes campuses ONLY on `covered`.
## Add to a CanvasLayer above the game HUD, connect both signals, then call start().
## On forced removal, finished still fires (without a fake covered event).
signal covered
signal finished

var mode = "bus"
var timetable
var from_label = "东校区"
var to_label = "高新校区"
var reduce_motion = false
var _started = false
var _covered_sent = false
var _finished_sent = false
var _clock = 0.0
var _skip_requested = false
var _fade_start = 3.5
var _cover_time = 3.85
var _reveal_time = 4.10
var _end_time = 4.60
const TUNNEL_DURATION := 5.80
var _bus: Texture2D
var _black: ColorRect
var _title: Label
var _subtitle: Label
var _skip_button: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	theme = AppUI.theme()
	# Loaded in _ready instead of preload so the caller can import the new asset first.
	_bus = load("res://assets/reconstruction/shuttle_pixel_v1.png")
	_title = AppUI.label("",32,AppUI.INK)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_title)
	_subtitle = AppUI.label("",16,AppUI.MUTED)
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_subtitle)
	_skip_button = AppUI.button("跳过动画  Esc",skip)
	add_child(_skip_button)
	_black = ColorRect.new()
	_black.color = Color(0,0,0,0)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_black)
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_layout)
	_layout()
	set_process(false)

func start() -> void:
	if _started or _finished_sent or not is_inside_tree(): return
	_started = true
	_clock = 0.0
	if mode not in ["bus","tunnel","walk"]: mode="bus"
	# Reduced motion retains a readable route card and an ordered blackout transition.
	if reduce_motion:
		_fade_start=0.55; _cover_time=0.85; _reveal_time=1.10; _end_time=1.50
	elif mode=="bus":
		_fade_start=3.50; _cover_time=3.85; _reveal_time=4.10; _end_time=4.60
	else:
		# The East–Middle route gets a complete descent, gallery and emergence
		# sequence. The destination switches only after the tunnel has reached
		# black, so the cut remains physically ordered.
		if mode=="tunnel":
			_fade_start=4.65; _cover_time=4.95; _reveal_time=5.25; _end_time=TUNNEL_DURATION
		else:
			_fade_start=1.05; _cover_time=1.40; _reveal_time=1.65; _end_time=2.10
	_title.text = from_label+"  →  "+to_label
	_subtitle.text = "校车即将到站" if mode=="bus" else ("穿过东中区连接隧道" if mode=="tunnel" else "步行穿过肥西路")
	visible=true
	set_process(true)
	queue_redraw()

func skip() -> void:
	if _finished_sent or not is_inside_tree(): return
	if not _started: start()
	if _skip_requested: return
	_skip_requested=true
	# Even a skip must cover the OLD map before emitting the transfer signal.
	_clock=_cover_time
	_reveal_time=_cover_time+0.25
	_end_time=_reveal_time+0.25
	_reach_black()
	queue_redraw()

func _process(delta: float) -> void:
	if not _started or _finished_sent: return
	_clock+=maxf(delta,0.0)
	if not _covered_sent and _clock>=_cover_time:
		# Clamp the first fully black frame: a slow frame cannot skip the 0.25s hold.
		_clock=_cover_time
		_reach_black()
		if _finished_sent or not is_inside_tree(): return
	if _clock<_fade_start:
		_black.color.a=0.0
	elif _clock<_cover_time:
		_black.color.a=clampf((_clock-_fade_start)/(_cover_time-_fade_start),0.0,1.0)
	elif _clock<_reveal_time:
		_black.color.a=1.0
	else:
		# Hide the CG itself under black, then reveal the destination campus beneath us.
		_title.visible=false
		_subtitle.visible=false
		_skip_button.visible=false
		_black.color.a=1.0-clampf((_clock-_reveal_time)/maxf(0.01,_end_time-_reveal_time),0.0,1.0)
	if not _covered_sent:
		if mode=="bus" and _clock>2.35: _subtitle.text="已上车 · 正在前往"+to_label
		elif mode=="tunnel": _tunnel_subtitle()
	elif _clock<_reveal_time:
		_subtitle.text="抵达 "+to_label
	queue_redraw()
	if _clock>=_end_time: _finish()

func _reach_black() -> void:
	if _covered_sent or _finished_sent: return
	_black.color.a=1.0
	_covered_sent=true
	covered.emit()

func _finish() -> void:
	if _finished_sent: return
	_finished_sent=true
	set_process(false)
	visible=false
	finished.emit()

func _exit_tree() -> void:
	# A caller may remove its overlay during scene teardown. Unlock without issuing a
	# transfer that was never visually covered. The normal path already emitted once.
	if _started and not _finished_sent:
		_finished_sent=true
		finished.emit()

func _layout() -> void:
	if not is_instance_valid(_title): return
	_title.position=Vector2(24,size.y*0.13)
	_title.size=Vector2(maxf(0,size.x-48),52)
	_subtitle.position=Vector2(24,size.y*0.13+64)
	_subtitle.size=Vector2(maxf(0,size.x-48),36)
	_skip_button.position=Vector2(maxf(16,size.x-196),maxf(16,size.y-72))
	_skip_button.size=Vector2(172,44)

func _input(event: InputEvent) -> void:
	if not _started or _finished_sent: return
	if event is InputEventKey:
		if event.pressed and not event.echo and event.keycode in [KEY_ESCAPE,KEY_SPACE]: skip()
		# Includes M/E so the game cannot open its atlas or re-enter the station mid-CG.
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton or event is InputEventMouseMotion or event is InputEventScreenTouch:
		# Let this overlay's own GUI button receive clicks; its full rect stops the world.
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			if _skip_button.get_global_rect().has_point(event.position): skip()
		get_viewport().set_input_as_handled()

func _draw() -> void:
	if not _started or (_covered_sent and _clock>=_reveal_time): return
	var w=size.x
	var h=size.y
	draw_rect(Rect2(Vector2.ZERO,size),Color("112a37"))
	if mode=="tunnel":
		_draw_tunnel(w,h)
	else:
		_draw_street(w,h)
		if mode=="bus": _draw_bus(w,h)
		else: _draw_walk(w,h)
	# Letterbox bars keep the cutscene visually distinct from playable character scale.
	draw_rect(Rect2(0,0,w,h*0.075),Color("07141b"))
	draw_rect(Rect2(0,h*0.89,w,h*0.11),Color("07141b"))

func _draw_street(w: float,h: float) -> void:
	var horizon=h*0.58
	var day:float=timetable.daylight if timetable else 1.
	var glow:float=timetable.twilight if timetable else 0.
	draw_rect(Rect2(0,h*0.34,w,h*0.24),Color("182649").lerp(Color("294b52"),day).lerp(Color("be7365"),glow))
	# Stylised scenery, not a reconstruction of a real campus bus route.
	for i in range(12):
		var bw=w/12.0
		var bh=h*(0.10+float((i*7)%5)*0.018)
		var x=float(i)*bw
		draw_rect(Rect2(x,horizon-bh,bw-8,bh),Color("202943").lerp(Color("536568"),day))
		for row in range(3):
			for col in range(4):
				var window:=Color("ffc676") if (i+row*3+col)%5<3 else Color("465175")
				draw_rect(Rect2(x+10+col*bw*0.19,horizon-bh+12+row*bh*0.23,bw*0.08,bh*0.10),window.lerp(Color("b9bb9f"),day))
	for i in range(18):
		var x=float(i)*w/17.0
		draw_rect(Rect2(x-3,horizon-25,6,28),Color("634e37"))
		draw_rect(Rect2(x-18,horizon-42,36,26),Color("355b3e"))
		draw_rect(Rect2(x-12,horizon-52,24,18),Color("67834b"))
	draw_rect(Rect2(0,horizon,w,h*0.04),Color("b1b19b"))
	draw_rect(Rect2(0,horizon+h*0.04,w,h*0.27),Color("354651"))
	draw_line(Vector2(0,h*0.63),Vector2(w,h*0.63),Color("d1c8a9"),3)
	var offset=0.0 if reduce_motion else fmod(_clock*90.0,100.0)
	for x in range(-100,int(w)+100,100):
		draw_rect(Rect2(float(x)-offset,h*0.78,52,5),Color("d1c8a9"))

func _draw_bus(w: float,h: float) -> void:
	if _bus==null: return
	var width=minf(w*0.60,h*1.15)
	var height=width*_bus.get_height()/float(_bus.get_width())
	var parked=(w-width)*0.5
	var x=parked
	if not reduce_motion:
		if _clock<1.80:
			var t=clampf((_clock-0.15)/1.65,0.0,1.0)
			x=lerpf(-width-30,parked,1.0-pow(1.0-t,2.0))
		elif _clock>2.35:
			var t=clampf((_clock-2.35)/1.15,0.0,1.0)
			x=lerpf(parked,w+width,t*t)
	draw_texture_rect(_bus,Rect2(floorf(x),floorf(h*0.75-height),width,height),false)

func _draw_walk(w: float,h: float) -> void:
	# Footstep motif, not a giant playable avatar; the world avatar is never rescaled.
	var travel=0.5 if reduce_motion else clampf(_clock/1.05,0.0,1.0)
	for i in range(7):
		var x=w*(0.28+0.065*i)
		var alpha=1.0 if float(i)/7.0<travel else 0.12
		draw_rect(Rect2(x,h*0.70+(i%2)*12,15,7),Color(0.85,0.80,0.60,alpha))

func _draw_tunnel(w: float,h: float) -> void:
	# This cutscene follows the mapped East–Middle underpass as a sequence of
	# approach, descent, three box-culvert gallery segments and emergence.
	var t: float = _clock
	var daylight: float = float(timetable.daylight) if timetable else 1.0
	var warm:=Color("ffe2a1")
	var wall:=Color("3b4c50")
	var wall_dark:=Color("202e34")
	var floor:=Color("5b625c")
	if t<1.05:
		# East-side approach and the real underpass entrance sign.
		draw_rect(Rect2(0,0,w,h),Color("1d2b3c").lerp(Color("5b6e6e"),daylight))
		draw_rect(Rect2(0,h*.60,w,h*.30),Color("4a5655"))
		draw_line(Vector2(0,h*.72),Vector2(w,h*.72),Color("ead8a3"),4)
		var entrance:=Rect2(w*.34,h*.30,w*.32,h*.34)
		draw_rect(entrance,wall_dark)
		draw_rect(Rect2(entrance.position+Vector2(12,10),entrance.size-Vector2(24,16)),wall)
		draw_rect(Rect2(w*.39,h*.25,w*.22,22),Color("b89563"))
		draw_rect(Rect2(w*.405,h*.258,w*.19,6),Color("e9d7a2"))
		draw_circle(Vector2(w*.16,h*.54),17,Color("315d43"))
		draw_circle(Vector2(w*.84,h*.54),22,Color("3b6646"))
	else:
		# Tunnel camera. The aperture expands while the player descends.
		var phase:=clampf((t-1.05)/3.60,0.0,1.0)
		var exit_glow:=clampf((t-3.75)/1.20,0.0,1.0)
		draw_rect(Rect2(0,0,w,h),wall_dark)
		var centre:=Vector2(w*.5,h*.56)
		var aperture:=lerpf(.22,.86,phase)
		var half:=Vector2(w*.46*aperture,h*.34*aperture)
		# Actual road and pedestrian surface remain visible as one continuous floor.
		draw_colored_polygon(PackedVector2Array([
			Vector2(0,h*.90),Vector2(w,h*.90),centre+Vector2(half.x,half.y),centre+Vector2(-half.x,half.y)
		]),floor)
		# Three transverse seams represent the documented three box-culvert units.
		for i in range(3):
			var seam_t:=clampf((float(i)+.5)/3.0,0.0,1.0)
			var seam_y:=lerpf(h*.86,centre.y-half.y*.82,seam_t*phase)
			var seam_half:=lerpf(w*.45,w*.15,seam_t*phase)
			draw_line(Vector2(w*.5-seam_half,seam_y),Vector2(w*.5+seam_half,seam_y),Color("86908b"),5)
		# Side walls and ceiling ribs make the corridor read as native geometry.
		for i in range(7):
			var rib_t:=float(i)/6.0
			var rib_y:=lerpf(h*.88,centre.y-half.y*.76,rib_t*phase)
			var rib_half:=lerpf(w*.47,w*.18,rib_t*phase)
			draw_line(Vector2(w*.5-rib_half,rib_y-half.y*.08),Vector2(w*.5+rib_half,rib_y-half.y*.08),Color("a29f8a"),3)
		# Two sculpture niches are placed on alternating sides of the gallery.
		for i in range(2):
			var niche_t:=.30+float(i)*.38
			var nx:=lerpf(w*.12,w*.36,niche_t*phase)
			var ny:=lerpf(h*.70,centre.y+half.y*.14,niche_t*phase)
			var side:=1.0 if i%2==0 else -1.0
			draw_rect(Rect2(nx+(0 if side>0 else -46),ny-30,46,60),Color("26363a"))
			draw_rect(Rect2(nx+(0 if side>0 else -34),ny+18,34,7),Color("d7c8a4"))
			draw_rect(Rect2(nx+(10 if side>0 else -24),ny-5,14,24),Color("c39a72"))
			draw_circle(Vector2(nx+(17 if side>0 else -17),ny-12),7,Color("c39a72"))
			draw_circle(Vector2(w*.5,centre.y-half.y*.30),10,warm.lerp(Color("8f9a85"),exit_glow))
		# The middle-campus opening grows at the end of the corridor.
		if exit_glow>0.0:
			var exit_rect:=Rect2(centre-Vector2(half.x*.22,half.y*.30),Vector2(half.x*.44,half.y*.60))
			draw_rect(exit_rect,Color("c7d6bf",exit_glow))
			draw_line(exit_rect.position+Vector2(0,exit_rect.size.y),exit_rect.position+Vector2(exit_rect.size.x,exit_rect.size.y),Color("e6d8a4",exit_glow),4)
		# Gallery caption panel keeps the actual story legible during the motion.
		if t>=2.0 and t<4.35:
			draw_rect(Rect2(w*.07,h*.78,w*.28,30),Color(0.05,0.10,0.12,.85))
			draw_rect(Rect2(w*.085,h*.795,w*.12,4),warm)
	# Route strip is consistent with the real order East → tunnel → Middle.
	var route_y:=h*.84
	var east_x:=w*.18
	var tunnel_x:=w*.50
	var middle_x:=w*.82
	draw_line(Vector2(east_x,route_y),Vector2(middle_x,route_y),Color("8fa49a"),3)
	for x in [east_x,tunnel_x,middle_x]: draw_circle(Vector2(x,route_y),6,Color("e6d8a4"))
	draw_line(Vector2(east_x,route_y),Vector2(lerpf(east_x,tunnel_x,clampf(t/1.2,0.0,1.0)),route_y),Color("f4c976"),5)
	draw_line(Vector2(tunnel_x,route_y),Vector2(lerpf(tunnel_x,middle_x,clampf((t-3.8)/1.1,0.0,1.0)),route_y),Color("f4c976"),5)

func _tunnel_subtitle() -> void:
	if _clock<1.05:
		_subtitle.text="东区金寨路入口 · 进入东中区地下通道"
	elif _clock<2.0:
		_subtitle.text="下降坡道 · 三段箱涵入口"
	elif _clock<3.65:
		_subtitle.text="历史长廊 · 雕塑展陈"
	elif _clock<4.55:
		_subtitle.text="《永恒的东风》"
	else:
		_subtitle.text="中区学习中心与校园地面"
