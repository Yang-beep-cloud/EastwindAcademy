extends Node
## Daily campus contracts inspired by the time/event loop seen in open-source campus RPGs.
## The implementation is project-owned and stores only JSON-safe progress in Game.state.

const DATA_PATH := "res://data/campus_life/daily_contracts.json"
const METRICS_KEY := "campus_contract_metrics"
const STATE_KEY := "campus_contracts"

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

func ensure_day() -> void:
	if Game.state.is_empty():
		return
	if definitions.is_empty():
		_reload()
	var key := _day_key()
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
	Game.state.stars = int(Game.state.get("stars", 0)) + int(row.get("reward", 0))
	Game.add_xp(int(row.get("xp", 0)))
	Game.save()
	Game.notice("每日委托完成：%s　星石 +%d　经验 +%d" % [str(row.title), int(row.reward), int(row.xp)])
	return true

func _bump(name: String, amount: int = 1) -> void:
	ensure_day()
	var metrics: Dictionary = Game.state.get(METRICS_KEY, {})
	metrics[name] = int(metrics.get(name, 0)) + amount
	Game.state[METRICS_KEY] = metrics
	Game.save()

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
