extends Control
var failures=0
func verify(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ")+message)
	if not ok:failures+=1

func _ready() -> void:
	Game.profile_path=""
	Game.state={"name":"地图集成测试","stars":0,"roster":{"lin":{"level":1,"xp":0,"star":0,"shards":0},"chen":{"level":1,"xp":0,"star":0,"shards":0},"xu":{"level":1,"xp":0,"star":0,"shards":0}},"team":["lin","chen","xu"],"position":[0,0],"events":{},"experiment":{"completed":false,"step":0,"records":[],"answers":[]},"notes":[],"guided":true,"settings":{"reduce_motion":true},"assets":{},"daily":{}}
	var main=preload("res://main.tscn").instantiate()
	add_child(main)
	main._enter_campus()
	await get_tree().physics_frame
	var first: Dictionary={}
	var youth: Dictionary={}
	for p in main.campus.layout.buildings:
		if p.id=="p10620":first=p
		if p.id=="p10631":youth=p
	main._on_visit(first)
	verify(main._overlay_valid() and main.campus.paused,"first teaching building opens experiment introduction and locks movement")
	# Replace the intro with the physics screen exactly as the Start button does.
	main._dismiss_panel(main.overlay)
	main._open_experiment()
	await get_tree().process_frame
	verify(main._overlay_valid() and main.campus.player.input_locked,"panel replacement cannot prematurely unlock map")
	main._close_overlay()
	await get_tree().process_frame
	verify(not main.campus.player.input_locked,"experiment exit restores map")
	main._on_visit(youth)
	verify(main._overlay_valid() and main.campus.paused,"youth story is tracked as an overlay")
	main._dismiss_panel(main.overlay)
	await get_tree().process_frame
	verify(not main.campus.paused,"youth story close restores map")
	verify(Game.state.events.youth,"youth story persists visit flag")
	main._open_menu()
	verify(main.campus.player.input_locked,"menu locks map")
	main._dismiss_panel(main.overlay)
	await get_tree().process_frame
	verify(not main.campus.player.input_locked,"menu close restores map")
	# Walk naturally to physics entrance, ensuring route completion invokes routing.
	main.campus.return_home()
	var route_started: bool = main.campus.route_to(first)
	verify(route_started and main.campus.guide.points.size() > 1,"walking route to the teaching building is validated against native geometry")
	# The full campus route is hundreds of metres in the real scale. Place the
	# test avatar at the route's verified entrance so the next frame exercises
	# the same automatic first-lesson trigger without turning QA into a minute-
	# long timed walk.
	if route_started:
		main.campus.player.position = main.campus.guide.points[-1]
		main.campus.preview.previous_position = main.campus.player.position
		await get_tree().physics_frame
	verify(main._overlay_valid(),"arriving at the teaching entrance triggers its gameplay")
	main._close_overlay()
	main.campus.return_home()
	if OS.get_cmdline_user_args().has("--capture"):
		await get_tree().create_timer(0.4).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://tools/qa/campus_integrated.png")
	print("MAP_INTEGRATION_FAILURES=",failures)
	get_tree().quit(failures)
