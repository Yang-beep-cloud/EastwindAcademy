extends Control
## Daily request board. It uses the vendored Dialogue Manager for the board's
## short branching-style announcement while the quest state remains project-owned.
signal closed
signal route_requested(id: String)

const FIELD_THEME = preload("res://scripts/world/campus_pixel_theme.gd")
var campus
var stack: VBoxContainer
var intro: Label
var footer: Label
var progress_label: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = FIELD_THEME.create()
	var dim := ColorRect.new()
	dim.color = Color("08151dcc")
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(dim)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 110)
	margin.add_theme_constant_override("margin_top", 68)
	margin.add_theme_constant_override("margin_bottom", 48)
	add_child(margin)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", FIELD_THEME.panel())
	margin.add_child(card)
	var pad := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 24)
	card.add_child(pad)
	stack = AppUI.column(10)
	pad.add_child(stack)
	var heading := AppUI.row(10)
	stack.add_child(heading)
	heading.add_child(AppUI.expand(AppUI.label("今日校园委托", 25, Color("ffda8f"))))
	var close := AppUI.button("关闭   Esc", func(): closed.emit())
	close.custom_minimum_size = Vector2(120, 36)
	heading.add_child(close)
	intro = AppUI.paragraph("正在整理校务处的公告…", 16, Color("d6eee0"))
	intro.custom_minimum_size.y = 44
	stack.add_child(intro)
	progress_label = AppUI.paragraph("", 14, Color("8fe0c6"))
	progress_label.custom_minimum_size.y = 30
	stack.add_child(progress_label)
	stack.add_child(HSeparator.new())
	_render_contracts()
	footer = AppUI.paragraph("委托每天按北京时间刷新。完成全部三项会触发额外的校园循环奖励。", 13, Color("91b8b1"))
	stack.add_child(footer)
	_render_progress()
	_set_announcement.call_deferred()

func _render_progress() -> void:
	if not is_instance_valid(progress_label): return
	var value := CampusContracts.progress_summary()
	var daily := "今日循环奖励已领取" if bool(value.daily_bonus_claimed) else "完成全部委托可领循环奖励"
	var weekly := "本周奖励已领取" if bool(value.weekly_bonus_claimed) else "本周完成 %d 天可领周奖励" % int(value.weekly_target)
	var clock_text := ""
	if campus != null:
		var timetable = campus.get("timetable")
		if timetable != null:
			var density := float(timetable.period.get("density", 1.0))
			var crowd := "人流高" if density >= .75 else "人流中" if density >= .35 else "人流低"
			clock_text = "当前 %s · %s · %s" % [str(timetable.text), str(timetable.period.get("name", "校园时间")), crowd]
	progress_label.text = "校园成长　%s\n%s　·　%s%s" % [CampusContracts.progress_text(), daily, weekly, ("\n" + clock_text) if not clock_text.is_empty() else ""]

func _set_announcement() -> void:
	# Dialogue Manager is used as a runtime parser here, so the board can later
	# swap this text for a data-authored branching announcement without changing UI.
	var resource = DialogueManager.create_resource_from_text("~ start\n校务处: 今日的校园委托已经贴在公告栏上。\n=> END")
	if resource == null: return
	var line = await resource.get_next_dialogue_line("start")
	if line != null and is_instance_valid(intro):
		intro.text = "%s：%s" % [str(line.character), str(line.text)]

func _destination(row: Dictionary) -> String:
	var places: Array = row.get("places", [])
	for id in places:
		if campus.life.places.has(id) or campus.life.courts.has(id):
			return str(id)
	if str(row.get("kind", "")) == "travels":
		return "__station__"
	return ""

func _render_contracts() -> void:
	for node in stack.get_children():
		if node.name.begins_with("Contract"):
			stack.remove_child(node)
			node.queue_free()
	var rows: Array = CampusContracts.contracts()
	for row in rows:
		var card := PanelContainer.new()
		card.name = "Contract_" + str(row.id)
		card.add_theme_stylebox_override("panel", FIELD_THEME.frame(Color("122d3a"), Color("2a5b62"), 10, 6))
		var pad := MarginContainer.new()
		for side in ["left", "right", "top", "bottom"]:
			pad.add_theme_constant_override("margin_" + side, 12)
		card.add_child(pad)
		var row_box := AppUI.row(12)
		pad.add_child(row_box)
		var body := AppUI.column(3)
		row_box.add_child(AppUI.expand(body))
		var title := AppUI.label(str(row.title), 18, Color("f7d58e"))
		body.add_child(title)
		var when_text := str(row.get("when", ""))
		var reward_bonus := int(CampusContracts.progress_summary().reward_bonus)
		var reward_text := "奖励：星石 %d · 经验 %d（当前等级 +%d%%）" % [int(row.reward), int(row.xp), reward_bonus]
		var progress := AppUI.label("%s    %d / %d\n%s%s" % [str(row.summary), int(row.progress), int(row.target), reward_text, ("\n建议：" + when_text) if not when_text.is_empty() else ""], 14, Color("d3eee0"))
		body.add_child(progress)
		var bar := ProgressBar.new()
		bar.max_value = maxi(1, int(row.target))
		bar.value = int(row.progress)
		bar.show_percentage = false
		bar.custom_minimum_size.y = 9
		bar.add_theme_stylebox_override("background", FIELD_THEME.frame(Color("0b202c"), Color("173944"), 3, 2))
		bar.add_theme_stylebox_override("fill", FIELD_THEME.frame(Color("55b99b"), Color("79dfbd"), 3, 2))
		body.add_child(bar)
		var actions := AppUI.column(5)
		actions.custom_minimum_size.x = 122
		row_box.add_child(actions)
		if bool(row.claimed):
			actions.add_child(AppUI.label("已领取", 14, Color("91b8b1")))
		elif bool(row.completed):
			var claim := AppUI.button("领取奖励", func():
				CampusContracts.claim(str(row.id))
				_render_contracts()
				_render_progress())
			claim.custom_minimum_size.y = 34
			actions.add_child(claim)
		else:
			var destination := _destination(row)
			if not destination.is_empty():
				var guide := AppUI.button("前往目标", func(): route_requested.emit(destination))
				guide.custom_minimum_size.y = 34
				actions.add_child(guide)
			else:
				actions.add_child(AppUI.label("继续探索", 14, Color("91b8b1")))
		stack.add_child(card)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		closed.emit()
		get_viewport().set_input_as_handled()
