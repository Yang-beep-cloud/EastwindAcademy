extends Control
const Travel = preload("res://scripts/world/campus_travel_cinematic.gd")
var failures=0
var checks=0
var capture=false
var layer: CanvasLayer
var background: ColorRect

func check(ok: bool,label: String) -> void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures+=1

func make_cg(kind: String, reduced: bool) -> Array:
	var cg=Travel.new()
	cg.mode=kind
	cg.reduce_motion=reduced
	cg.from_label="东校区"
	cg.to_label="高新校区"
	var record={"covered":0,"finished":0,"order":[],"black":false}
	cg.covered.connect(func():
		record.covered+=1
		record.order.append("covered")
		record.black=is_equal_approx(cg._black.color.a,1.0)
		background.color=Color("49664e")
	)
	cg.finished.connect(func(): record.finished+=1; record.order.append("finished"))
	layer.add_child(cg)
	cg.start()
	cg.set_process(false)
	return [cg,record]

func shot(name: String) -> void:
	if not capture: return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://tools/qa/"+name+".png")

func _ready() -> void:
	capture=OS.get_cmdline_user_args().has("--capture")
	background=ColorRect.new()
	background.color=Color("263d50")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	layer=CanvasLayer.new()
	layer.layer=20
	add_child(layer)
	for mode in ["bus","tunnel","walk"]:
		for reduced in [false,true]:
			var pair=make_cg(mode,reduced)
			var cg=pair[0]
			var record=pair[1]
			cg.start()
			for step in range(100):
				cg._process(0.1)
				if mode=="bus" and not reduced and step==19: await shot("shuttle_cg_arrival")
				if mode=="bus" and not reduced and record.covered==1 and cg._clock==cg._cover_time: await shot("shuttle_cg_blackout")
			check(record.order==["covered","finished"],mode+" reduced="+str(reduced)+" ordered exact-once signals")
			check(record.black,mode+" covered signal sees full black opacity")
			check(not cg.visible,mode+" final frame reveals destination behind overlay")
			cg.queue_free()
			await get_tree().process_frame
			check(record.finished==1,mode+" removal after completion does not double-fire")
	# The tunnel has an evidence-driven five-phase story instead of a generic
	# blackout. Check the phase labels at the same timestamps used by the draw.
	var gallery=Travel.new()
	gallery.mode="tunnel"
	gallery.from_label="东校区"
	gallery.to_label="中校区"
	layer.add_child(gallery)
	gallery.start()
	check(is_equal_approx(gallery._end_time,5.80),"tunnel cutscene uses the full evidence-driven duration")
	for sample in [[.40,"东区金寨路入口"],[1.40,"三段箱涵入口"],[2.70,"历史长廊"],[4.05,"《永恒的东风》"],[4.90,"中区学习中心"]]:
		gallery._clock=float(sample[0])
		gallery._tunnel_subtitle()
		check(gallery._subtitle.text.find(str(sample[1]))>=0,"tunnel story phase "+str(sample[1]))
	gallery.queue_free()
	await get_tree().process_frame
	var pair=make_cg("bus",false)
	var cg=pair[0]
	var record=pair[1]
	cg.skip(); cg.skip()
	check(record.covered==1 and record.finished==0 and record.black,"immediate repeated skip covers once before transfer")
	cg._process(0.20)
	check(record.finished==0 and is_equal_approx(cg._black.color.a,1.0),"skip retains minimum black hold")
	for i in range(10): cg._process(0.1)
	check(record.order==["covered","finished"],"skip finishes after covered exactly once")
	cg.queue_free()
	await get_tree().process_frame
	pair=make_cg("bus",false); cg=pair[0]; record=pair[1]
	cg._process(100.0)
	check(record.covered==1 and record.finished==0,"slow frame cannot bypass fully black handoff")
	cg.skip()
	for i in range(10): cg._process(0.1)
	check(record.covered==1 and record.finished==1,"skip after handoff never duplicates transfer")
	cg.queue_free()
	await get_tree().process_frame
	pair=make_cg("bus",false); cg=pair[0]; record=pair[1]
	cg.set_anchors_preset(Control.PRESET_TOP_LEFT)
	cg.size=Vector2(960,600)
	cg._layout()
	check(Rect2(Vector2.ZERO,cg.size).encloses(cg._skip_button.get_rect()),"skip button stays inside smaller viewport")
	layer.remove_child(cg)
	check(record.covered==0 and record.finished==1,"forced exit unlocks without fabricating a transfer")
	cg.free()
	print("CINEMATIC SUMMARY checks=",checks," failures=",failures)
	get_tree().quit(1 if failures else 0)
