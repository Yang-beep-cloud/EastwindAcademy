extends Node
## Daily campus contracts inspired by the time/event loop seen in open-source campus RPGs.
## The implementation is project-owned and stores only JSON-safe progress in Game.state.

signal changed

const DATA_PATH := "res://data/campus_life/daily_contracts.json"
const METRICS_KEY := "campus_contract_metrics"
const STATE_KEY := "campus_contracts"
const PROGRESS_KEY := "campus_progress"
const DAILY_BONUS_STARS := 180
const DAILY_BONUS_XP := 50
const WEEKLY_TARGET := 5
const WEEKLY_BONUS_STARS := 500
const WEEKLY_BONUS_XP := 120
const RANK_THRESHOLDS := [0, 4, 10, 18, 30, 45, 65]
const RANK_NAMES := ["新生", "熟路同学", "校园观察员", "社团骨干", "校园向导", "学术伙伴", "星轨校友"]

var definitions: Array = []

func _ready() -> void:
	_reload()

func _reload() -> void:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	definitions = parsed if parsed is Array else []

func _day_key() -> String:
	return Time.get_datetime_string_from_unix_time(int(Time.get_unix_time_from_system()) + 8 * 3600).substr(0, 10)

func _journal() -> Dictionary:
	if not Game.state.get("campus_journal") is Dictionary:
		Game.state["campus_journal"] = {}
	var book: Dictionary = Game.state.campus_journal
	for key in ["stamps", "chats", "practice", "events"]:
		if not book.get(key) is Dictionary:
			book[key] = {}
	return book

func _practice_total() -> int:
	var total := 0
	for value in _journal().practice.values():
		total += int(value)
	return total

func _event_total(prefix: String) -> int:
	var total := 0
	for key in _journal().events.keys():
		if str(key).begins_with(prefix):
			total += 1
	return total

func _snapshot() -> Dictionary:
	var metrics: Dictionary = Game.state.get(METRICS_KEY, {})
	return {
		"stamps": _journal().stamps.keys(),
		"chats": _journal().chats.keys(),
		"practice": _practice_total(),
		"events": _event_total("study/"),
		"shots": int(metrics.get("shots", 0)),
		"travels": int(metrics.get("travels", 0)),
		"experiment": bool(Game.state.get("experiment", {}).get("completed", false))
	}

func _unix_day() -> int:
	return floori((Time.get_unix_time_from_system() + 8 * 3600) / 86400.0)

func _day_from_offset(offset: int) -> String:
	return Time.get_datetime_string_from_unix_time((_unix_day() + offset) * 86400 - 8 * 3600).substr(0, 10)

func _week_key() -> String:
	return str(floori(_unix_day() / 7.0))

func _rank_for_points(points: int) -> int:
	var rank := 1
	for threshold in RANK_THRESHOLDS:
		if points >= int(threshold): rank = RANK_THRESHOLDS.find(threshold) + 1
	return rank

func _progress() -> Dictionary:
	var value: Dictionary = Game.state.get(PROGRESS_KEY, {})
	if value.is_empty():
		value = {
			"points": 0,
			"rank": 1,
			"streak": 0,
			"last_complete_day": "",
			"week_key": _week_key(),
			"week_days": 0,
			"daily_bonus_claimed": false,
			"weekly_bonus_claimed": false
		}
	if str(value.get("week_key", "")) != _week_key():
		value["week_key"] = _week_key()
		value["week_days"] = 0
		value["weekly_bonus_claimed"] = false
	value["rank"] = _rank_for_points(int(value.get("points", 0)))
	Game.state[PROGRESS_KEY] = value
	return value

func progress_summary() -> Dictionary:
	var value := _progress()
	var points := int(value.get("points", 0))
	var rank := int(value.get("rank", 1))
	var next_points: int = int(RANK_THRESHOLDS[rank]) if rank < RANK_THRESHOLDS.size() else points
	var reward_bonus := mini(25, maxi(0, rank - 1) * 5)
	return {
		"points": points,
		"rank": rank,
		"rank_name": RANK_NAMES[mini(rank - 1, RANK_NAMES.size() - 1)],
		"next_points": next_points,
		"streak": int(value.get("streak", 0)),
		"week_days": int(value.get("week_days", 0)),
		"weekly_target": WEEKLY_TARGET,
		"reward_bonus": reward_bonus,
		"daily_bonus_claimed": bool(value.get("daily_bonus_claimed", false)),
		"weekly_bonus_claimed": bool(value.get("weekly_bonus_claimed", false))
	}

func progress_text() -> String:
	var value := progress_summary()
	var rank_text := "Lv.%d %s · 声望 %d" % [int(value.rank), str(value.rank_name), int(value.points)]
	var next_text := "满级" if int(value.next_points) <= int(value.points) else "下一档 %d" % int(value.next_points)
	var streak_text := "连续完成 %d 天" % int(value.streak) if int(value.streak) > 0 else "今天开始连续记录"
	return "%s · %s · %s · 本周 %d/%d 天 · 委托奖励 +%d%%" % [rank_text, next_text, streak_text, int(value.week_days), WEEKLY_TARGET, int(value.reward_bonus)]

func _reward_multiplier() -> float:
	var rank := int(_progress().get("rank", 1))
	return 1.0 + float(mini(25, maxi(0, rank - 1) * 5)) / 100.0

func _record_claim(row: Dictionary, saved: Dictionary) -> void:
	var value := _progress()
	var old_rank := int(value.get("rank", 1))
	value["points"] = int(value.get("points", 0)) + maxi(1, int(row.get("reputation", 1)))
	value["rank"] = _rank_for_points(int(value.points))
	if int(value.rank) > old_rank:
		Game.notice("校园声望提升：Lv.%d %s" % [int(value.rank), RANK_NAMES[mini(int(value.rank) - 1, RANK_NAMES.size() - 1)]])
	var complete := true
	var claimed: Dictionary = saved.get("claimed", {})
	for active in saved.get("active", []):
		if not bool(claimed.get(str(active.get("id", "")), false)):
			complete = false
			break
	if not complete: return
	var today := _day_key()
	if str(value.get("last_complete_day", "")) == today: return
	var yesterday := _day_from_offset(-1)
	value["streak"] = int(value.get("streak", 0)) + 1 if str(value.get("last_complete_day", "")) == yesterday else 1
	value["last_complete_day"] = today
	value["week_days"] = int(value.get("week_days", 0)) + 1
	if not bool(value.get("daily_bonus_claimed", false)):
		value["daily_bonus_claimed"] = true
		Game.state.stars = int(Game.state.get("stars", 0)) + DAILY_BONUS_STARS
		Game.add_xp(DAILY_BONUS_XP)
		Game.notice("今日校园循环完成：星石 +%d，队伍经验 +%d" % [DAILY_BONUS_STARS, DAILY_BONUS_XP])
	if int(value.week_days) >= WEEKLY_TARGET and not bool(value.get("weekly_bonus_claimed", false)):
		value["weekly_bonus_claimed"] = true
		Game.state.stars = int(Game.state.get("stars", 0)) + WEEKLY_BONUS_STARS
		Game.add_xp(WEEKLY_BONUS_XP)
		Game.notice("本周校园目标达成：星石 +%d，队伍经验 +%d" % [WEEKLY_BONUS_STARS, WEEKLY_BONUS_XP])

func ensure_day() -> void:
	if Game.state.is_empty():
		return
	if definitions.is_empty():
		_reload()
	var key := _day_key()
	var value := _progress()
	if Game.state.get(STATE_KEY, {}).get("day", "") != key:
		value["daily_bonus_claimed"] = false
	Game.state[PROGRESS_KEY] = value
	var saved: Dictionary = Game.state.get(STATE_KEY, {})
	if saved.get("day", "") == key and saved.get("active") is Array:
		return
	var picks: Array = []
	if not definitions.is_empty():
		var baseline := _snapshot()
		var rng := RandomNumberGenerator.new()
		rng.seed = abs(int((key + str(Game.state.get("name", "traveler"))).hash())) + 17
		var pool: Array = definitions.duplicate(true)
		if bool(baseline.get("experiment", false)):
			pool = pool.filter(func(item): return str(item.get("kind", "")) != "experiment")
		# Keep the daily loop varied. A movement task, a learning task and a
		# campus activity task create a route through different parts of the map.
		# Remaining slots are filled with seeded random picks for replayability.
		var selected: Dictionary = {}
		for slot in ["movement", "learning", "activity"]:
			var candidates: Array = []
			for item in pool:
				if str(item.get("slot", "")) == slot:
					candidates.append(item)
			if candidates.is_empty(): continue
			var pick: Dictionary = candidates[rng.randi_range(0, candidates.size() - 1)].duplicate(true)
			picks.append(pick)
			selected[str(pick.get("id", ""))] = true
		pool = pool.filter(func(item): return not selected.has(str(item.get("id", ""))))
		while picks.size() < mini(3, pool.size()):
			var index := rng.randi_range(0, pool.size() - 1)
			picks.append(pool[index].duplicate(true))
			pool.remove_at(index)
		Game.state[STATE_KEY] = {
			"day": key,
			"snapshot": baseline,
			"active": picks,
			"claimed": {}
		}
		Game.save()

func _current_value(kind: String, saved: Dictionary) -> int:
	var snap: Dictionary = saved.get("snapshot", {})
	match kind:
		"stamps":
			var before: Array = snap.get("stamps", [])
			var value := 0
			for id in _journal().stamps.keys():
				if id not in before:
					value += 1
			return value
		"chats":
			var before: Array = snap.get("chats", [])
			var value := 0
			for id in _journal().chats.keys():
				if id not in before:
					value += 1
			return value
		"practice":
			return maxi(0, _practice_total() - int(snap.get("practice", 0)))
		"shots":
			return maxi(0, int(Game.state.get(METRICS_KEY, {}).get("shots", 0)) - int(snap.get("shots", 0)))
		"travels":
			return maxi(0, int(Game.state.get(METRICS_KEY, {}).get("travels", 0)) - int(snap.get("travels", 0)))
		"experiment":
			return 1 if bool(Game.state.get("experiment", {}).get("completed", false)) and not bool(snap.get("experiment", false)) else 0
	return 0

func contracts() -> Array:
	ensure_day()
	var saved: Dictionary = Game.state.get(STATE_KEY, {})
	var claimed: Dictionary = saved.get("claimed", {})
	var result: Array = []
	for definition in saved.get("active", []):
		var row: Dictionary = definition.duplicate(true)
		row["progress"] = mini(int(row.get("target", 1)), _current_value(str(row.get("kind", "")), saved))
		row["completed"] = int(row.progress) >= int(row.target)
		row["claimed"] = bool(claimed.get(str(row.id), false))
		result.append(row)
	return result

func _definition(id: String) -> Dictionary:
	for row in contracts():
		if str(row.id) == id:
			return row
	return {}

func claim(id: String) -> bool:
	var row := _definition(id)
	if row.is_empty() or not bool(row.get("completed", false)) or bool(row.get("claimed", false)):
		return false
	var saved: Dictionary = Game.state.get(STATE_KEY, {})
	var claimed: Dictionary = saved.get("claimed", {})
	claimed[id] = true
	saved["claimed"] = claimed
	Game.state[STATE_KEY] = saved
	var reward := roundi(float(row.get("reward", 0)) * _reward_multiplier())
	var xp := roundi(float(row.get("xp", 0)) * _reward_multiplier())
	Game.state.stars = int(Game.state.get("stars", 0)) + reward
	Game.add_xp(xp)
	_record_claim(row, saved)
	Game.save()
	var reputation := maxi(1, int(row.get("reputation", 1)))
	Game.notice("每日委托完成：%s　星石 +%d　经验 +%d　声望 +%d" % [str(row.title), reward, xp, reputation])
	changed.emit()
	return true

func _bump(name: String, amount: int = 1) -> void:
	ensure_day()
	var metrics: Dictionary = Game.state.get(METRICS_KEY, {})
	metrics[name] = int(metrics.get(name, 0)) + amount
	Game.state[METRICS_KEY] = metrics
	Game.save()
	changed.emit()

func on_shot_made() -> void:
	_bump("shots")

func on_travel(_region_id: String) -> void:
	_bump("travels")

func summary() -> String:
	var rows := contracts()
	var done := 0
	for row in rows:
		if row.completed:
			done += 1
	return "今日委托 %d / %d 已完成" % [done, rows.size()]

func destination(row: Dictionary, campus) -> Dictionary:
	var candidates: Array = row.get("places", [])
	for id in candidates:
		if campus.life.places.has(id):
			return campus.life.places[id]
		if campus.life.courts.has(id):
			return campus.life.courts[id]
	return {}
