extends Node
## 诊断建筑渲染

func _ready() -> void:
	var args: Array = OS.get_cmdline_args() + OS.get_cmdline_user_args()
	if not args.has("--shots"):
		return
	_run()

func _run() -> void:
	var main := get_tree().current_scene
	await get_tree().create_timer(0.8).timeout
	var edits: Array = _find_all(main, "LineEdit")
	if edits.size() > 0:
		edits[0].text = "诊断"
	for b in _find_all(main, "Button"):
		if str(b.text).contains("进入校园"):
			b.emit_signal("pressed")
			break
	await get_tree().create_timer(2.0).timeout
	main._close_overlay()
	await get_tree().create_timer(0.6).timeout

	var campus = main.get("campus")
	var player = campus.get("player")
	print("[diag] player pos=", player.global_position if player else "null")

	var list: Array = campus.get("buildings")
	print("[diag] buildings=", list.size())
	if list.size() > 0:
		for i in range(mini(3, list.size())):
			var b = list[i]
			var sp = b.get_node_or_null("Sprite")
			print("[diag] b", i, " pos=", b.position, " visible=", b.visible,
				" sprite_visible=", sp.visible if sp else "?",
				" tex=", (sp.texture != null) if sp else "?")
	var cam = player.get_node_or_null("Camera")
	print("[diag] cam zoom=", cam.zoom if cam else "?", " pos=", cam.global_position if cam else "?")

	if list.size() > 0:
		player.global_position = Vector2(list[0].position.x, list[0].position.y + 120)
	await get_tree().create_timer(1.0).timeout
	print("[diag] after move player=", player.global_position)
	_shot("70_diag")
	get_tree().quit()

func _shot(n: String) -> void:
	get_viewport().get_texture().get_image().save_png("user://shot_%s.png" % n)
	print("[shots] ", n)

func _find_all(node: Node, cls: String) -> Array:
	var out: Array = []
	if node.get_class() == cls:
		out.append(node)
	for c in node.get_children():
		out.append_array(_find_all(c, cls))
	return out
