extends SceneTree

func _initialize() -> void:
	await _run()

func _run() -> void:
	var game = get_root().get_node("Game")
	var contracts = get_root().get_node("CampusContracts")
	await process_frame
	var profile := "campus_progress_ci_20261227"
	game.profile_path = "user://" + profile + ".json"
	game.state = {
		"name": profile,
		"stars": 0,
		"team": [],
		"roster": {},
		"campus_journal": {"stamps": {}, "chats": {}, "practice": {}, "events": {}},
		"experiment": {"completed": false}
	}
	contracts.ensure_day()
	var rows: Array = contracts.contracts()
	assert(rows.size() == 3, "expected three contracts")
	for row in rows:
		var kind := str(row.kind)
		for i in int(row.target):
			match kind:
				"stamps": game.state.campus_journal.stamps["p_%s_%d" % [row.id, i]] = 1
				"chats": game.state.campus_journal.chats["p_%s_%d" % [row.id, i]] = 1
				"practice": game.state.campus_journal.practice["p_%s_%d" % [row.id, i]] = 1
				"shots": contracts.on_shot_made()
				"travels": contracts.on_travel("ci")
				"experiment": game.state.experiment.completed = true
	for row in contracts.contracts():
		assert(contracts.claim(str(row.id)), "claim should succeed")
	var summary: Dictionary = contracts.progress_summary()
	assert(bool(summary.daily_bonus_claimed), "daily bonus should be claimed")
	assert(int(summary.points) >= 4, "reputation should increase")
	assert(int(game.state.stars) >= 180, "daily bonus stars missing")
	assert(int(summary.reward_bonus) >= 5, "rank reward bonus missing")
	var after := int(game.state.stars)
	assert(not contracts.claim(str(rows[0].id)), "duplicate claim should be rejected")
	assert(int(game.state.stars) == after, "duplicate claim changed stars")
	print("CAMPUS_PROGRESS_TEST rank=%d points=%d streak=%d daily_bonus=ok" % [int(summary.rank), int(summary.points), int(summary.streak)])
	quit(0)
