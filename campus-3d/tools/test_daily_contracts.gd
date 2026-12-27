extends SceneTree

func _initialize() -> void:
	await _run()

func _run() -> void:
	var game = get_root().get_node("Game")
	var contracts = get_root().get_node("CampusContracts")
	var dialogue = get_root().get_node("DialogueManager")
	await process_frame
	var profile := "daily_contracts_ci_20261227"
	game.profile_path = "user://" + profile + ".json"
	game.state = {"name": profile, "stars": 0, "team": [], "roster": {}, "campus_journal": {"stamps": {}, "chats": {}, "practice": {}, "events": {}}, "experiment": {"completed": false}}
	contracts.ensure_day()
	var rows: Array = contracts.contracts()
	assert(rows.size() == 3, "expected three daily contracts")
	var slots := {}
	for row in rows:
		assert(int(row.target) > 0, "contract target must be positive")
		assert(int(row.progress) == 0, "fresh contract must start at zero")
		slots[str(row.get("slot", ""))] = true
	assert(slots.size() == 3, "daily contracts should cover movement, learning and activity")
	var resource = dialogue.create_resource_from_text("~ start\n校务处: 测试公告。\n=> END")
	assert(resource != null, "Dialogue Manager failed to compile runtime text")
	var line = await resource.get_next_dialogue_line("start")
	assert(line != null and line.text == "测试公告。", "Dialogue Manager returned unexpected line")
	var before_stars := int(game.state.stars)
	for row in rows:
		match str(row.kind):
			"stamps":
				for i in int(row.target): game.state.campus_journal.stamps["ci_stamp_%s_%d" % [row.id, i]] = "CI"
			"chats":
				for i in int(row.target): game.state.campus_journal.chats["ci_chat_%s_%d" % [row.id, i]] = 1
			"practice":
				for i in int(row.target): game.state.campus_journal.practice["ci_practice_%s_%d" % [row.id, i]] = 1
			"shots":
				for i in int(row.target): contracts.on_shot_made()
			"travels":
				for i in int(row.target): contracts.on_travel("ci")
			"experiment":
				game.state.experiment.completed = true
	var completed: Array = contracts.contracts()
	for row in completed:
		assert(bool(row.completed), "contract did not observe its metric")
		assert(contracts.claim(str(row.id)), "contract claim failed")
	assert(int(game.state.stars) > before_stars, "contract rewards were not applied")
	var claimed: Array = contracts.contracts()
	for row in claimed: assert(bool(row.claimed), "claimed state was not persisted")
	print("DAILY_CONTRACTS_TEST contracts=%d claimed=%d dialogue=ok" % [rows.size(), claimed.size()])
	quit(0)
