extends SceneTree
## 玩法单元测试：抽卡保底/重复碎片/每日奖励/成长/存档。
## 对应规划书第 13 章「自动化测试最小集」。

var checks := 0
var failures := 0
var game


func verify(ok: bool, message: String) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ") + message)
	if not ok:
		failures += 1


func _initialize() -> void:
	game = get_root().get_node("Game")
	call_deferred("_run")

func _run() -> void:
	await process_frame
	game.profile_path = ""
	var name := "gc_test_%d" % int(Time.get_unix_time_from_system())
	verify(game.login(name), "login creates local profile")
	game.state.stars = 500
	game.state.pity_gold = 0
	game.state.pity_purple = 0

	# --- 金色保底：第 50 抽强制金 ---
	game.state.stars = 500
	game.state.pity_gold = 49
	game.state.pity_purple = 9
	var r1: Array = game.recruit(1)
	verify(r1.size() == 1 and str(r1[0].rarity) == "gold", "gold pity forces gold on 50th pull")
	verify(int(game.state.pity_gold) == 0 and int(game.state.pity_purple) == 0, "gold resets both pity counters")
	verify(int(game.state.stars) == 400, "single pull costs exactly 100")

	# --- 紫色保底：第 10 抽必定紫或金 ---
	game.state.pity_gold = 0
	game.state.pity_purple = 9
	var r2: Array = game.recruit(1)
	verify(str(r2[0].rarity) in ["purple", "gold"], "purple pity guarantees purple or gold on 10th pull")
	verify(int(game.state.pity_purple) == 0, "purple pity resets after non-blue")

	# --- 十连：第 10 抽必出紫/金，扣费 1000，历史一条 ---
	game.state.stars = 1000
	game.state.pity_gold = 0
	game.state.pity_purple = 0
	game.state.history.clear()
	game.rng.seed = 20261029
	var ten: Array = game.recruit(10)
	verify(ten.size() == 10, "ten-pull returns ten results")
	var non_blue := 0
	for result in ten:
		if str(result.rarity) != "blue":
			non_blue += 1
	verify(non_blue >= 1, "ten-pull contains at least one purple or gold")
	var first_nine_blue := true
	for i in range(9):
		if str(ten[i].rarity) != "blue":
			first_nine_blue = false
	verify(not first_nine_blue or str(ten[9].rarity) in ["purple", "gold"],
		"if the first nine are blue, the 10th is guaranteed purple or gold")
	verify(int(game.state.stars) == 0, "ten-pull costs exactly 1000")
	verify(game.state.history.size() == 1 and game.state.history[0].results.size() == 10, "ten-pull writes one history record")

	# --- 余额不足：整体拒绝、不扣费、不写历史 ---
	game.state.stars = 50
	var before := int(game.state.stars)
	var none: Array = game.recruit(10)
	verify(none.is_empty(), "ten-pull with insufficient stars is rejected")
	verify(int(game.state.stars) == before and game.state.history.size() == 1, "rejected pull does not charge or log")

	# --- 重复角色转碎片 ---
	game.state.stars = 5000
	var dup_seen := false
	var shard_ok := true
	for i in range(30):
		for result in game.recruit(1):
			if bool(result.duplicate):
				dup_seen = true
				var rec: Dictionary = game.state.roster[result.id]
				shard_ok = shard_ok and int(rec.shards) >= 1
	verify(dup_seen and shard_ok, "duplicate characters convert to shards")

	# --- 升星属性：基础值×1.15（3 星） ---
	var lin: Dictionary = game.state.roster["lin"]
	lin.star = 3
	lin.level = 1
	var st: Dictionary = game.stats("lin")
	verify(int(st.hp) == roundi(120.0 * 1.15) and int(st.atk) == roundi(24.0 * 1.15),
		"3-star stats apply +15% to base hp/atk")

	# --- 经验升级：40 经验从 1 级升到 2 级 ---
	game.state.team = ["lin", "chen", "xu"]
	for id in game.state.team:
		game.state.roster[id] = {"level": 1, "xp": 0, "star": 0, "shards": 0}
	game.add_xp(40)
	verify(int(game.state.roster["lin"].level) == 2 and int(game.state.roster["lin"].xp) == 0,
		"40 xp levels a character from 1 to 2")

	# --- 每日课程：同日只发一次，低分不重复发 ---
	game.state.stars = 0
	game.state.daily = {}
	game.state.guided = false
	game.state.onboarding = true
	var first: Dictionary = game.complete_quiz("physics", 80)
	var second: Dictionary = game.complete_quiz("physics", 100)
	verify(int(first.stars) == 50, "first passing quiz awards course stars")
	verify(int(second.stars) == 0, "same-day retry awards nothing even with higher score")

	# --- 每日恶龙：同日只记一次首胜 ---
	game.state.daily = {}
	var b1: Dictionary = game.finish_battle(true, false)
	var b2: Dictionary = game.finish_battle(true, false)
	verify(b1.first and int(b1.stars) == 50, "first dragon win awards stars")
	verify(not b2.first and int(b2.stars) == 0, "second dragon win same day awards nothing")

	# --- 同一操作编号只结算一次（A07） ---
	game.state.stars = 500
	game.state.history.clear()
	var before_stars := int(game.state.stars)
	var op_a: Array = game.recruit(1, "test-op-1")
	var op_b: Array = game.recruit(1, "test-op-1")
	verify(op_a.size() == 1 and op_b.size() == 1, "same operation id returns results twice")
	verify(str(op_a[0].id) == str(op_b[0].id) and str(op_a[0].rarity) == str(op_b[0].rarity),
		"retry with same operation id returns identical result")
	verify(int(game.state.stars) == before_stars - 100, "retry with same operation id charges only once")
	verify(game.state.history.size() == 1, "retry with same operation id logs only once")

	# --- 存档：保底、角色、每日、事件都落盘 ---
	game.state.pity_gold = 7
	game.state.events["tunnel"] = true
	game.save()
	var saved_text := FileAccess.get_file_as_string(game.profile_path)
	var saved: Variant = JSON.parse_string(saved_text)
	verify(saved is Dictionary, "profile json is readable")
	if saved is Dictionary:
		verify(int(saved.get("pity_gold", -1)) == 7, "pity counter persists")
		verify(saved.get("events", {}).get("tunnel", false), "event flag persists")
		verify(saved.get("roster", {}).has("lin"), "roster persists")

	# --- 退出重登：数据仍在 ---
	var stars_before := int(game.state.stars)
	verify(game.login(name), "relogin succeeds")
	verify(int(game.state.pity_gold) == 7 and game.state.events.get("tunnel", false),
		"relogin restores pity and event state")
	verify(int(game.state.stars) == stars_before, "relogin restores stars")

	# --- 多档案隔离（A11） ---
	game.state.stars = 777
	game.save()
	verify(game.login("gc_test_other_%d" % int(Time.get_unix_time_from_system())), "second profile login succeeds")
	verify(int(game.state.stars) == 0, "second profile starts with its own stars")
	verify(not game.state.roster.has("yue") or int(game.state.roster["yue"].shards) == 0,
		"second profile does not inherit first profile roster progress")
	verify(game.login(name) and int(game.state.stars) == 777, "switching back restores first profile stars")

	print("GAMEPLAY_TEST checks=", checks, " failures=", failures)
	quit(1 if failures else 0)
