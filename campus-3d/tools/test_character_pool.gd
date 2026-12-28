extends SceneTree

func _initialize() -> void:
	await _run()

func _run() -> void:
	var game = get_root().get_node("Game")
	await process_frame
	var characters: Array = game.config.get("characters", [])
	assert(characters.size() == 30, "permanent pool must contain 30 characters")
	var genders := {"M": 0, "F": 0}
	var tiers := {"S": 0, "A": 0, "B": 0, "C": 0}
	for character in characters:
		genders[str(character.get("gender", ""))] = int(genders.get(str(character.get("gender", "")), 0)) + 1
		tiers[str(character.get("tier", ""))] = int(tiers.get(str(character.get("tier", "")), 0)) + 1
		assert(not str(character.get("skill_name", "")).is_empty(), "every character has a skill name")
		assert(not str(character.get("poster", "")).is_empty(), "every character has a poster")
	assert(int(genders.M) == 15 and int(genders.F) == 15, "gender ratio must be 1:1")
	assert(int(tiers.S) == 2 and int(tiers.A) == 8 and int(tiers.B) == 10 and int(tiers.C) == 10, "tier distribution mismatch")
	assert(str(game.config.gacha.pool) == "permanent", "pool must be permanent")
	assert(str(game.config.gacha.limited_pool_status) == "开发中", "limited pool must remain placeholder")
	assert(float(game.config.gacha.gold_rate) < float(game.config.gacha.purple_rate), "S rate must be lowest")

	var profile := "character_pool_ci_20261228"
	game.profile_path = "user://" + profile + ".json"
	game.state = {"name": profile, "stars": 2000, "team": [], "roster": {}, "pity_gold": 49, "pity_purple": 0, "history": [], "materials": {"math_b1": 0, "math_b2": 0}, "stamina": 120, "stamina_max": 120, "stamina_updated_at": int(Time.get_unix_time_from_system())}
	var gold_results: Array = game.recruit(1, "character-pool-gold")
	assert(gold_results.size() == 1 and str(gold_results[0].get("tier", "")) == "S", "gold pity must produce S")
	game.state.stars = 2000
	game.state.pity_gold = 0
	game.state.pity_purple = 9
	var purple_results: Array = game.recruit(1, "character-pool-purple")
	assert(purple_results.size() == 1 and str(purple_results[0].get("tier", "")) in ["S", "A"], "purple pity must produce A or S")
	assert(game.state.materials.has("math_b1") and game.state.materials.has("math_b2"), "material inventory must exist")
	var before_stamina := int(game.state.stamina)
	assert(game.consume_stamina(20, "CI"), "stamina should pay a battle cost")
	assert(int(game.state.stamina) == before_stamina - 20, "stamina cost mismatch")
	game.state.stamina_updated_at = int(Time.get_unix_time_from_system()) - 300
	game.refresh_stamina()
	assert(int(game.state.stamina) == before_stamina - 19, "stamina should regenerate one point after 300 seconds")
	print("CHARACTER_POOL_TEST characters=%d gender=M%d/F%d tiers=S%d/A%d/B%d/C%d stamina=ok pity=ok" % [characters.size(), int(genders.M), int(genders.F), int(tiers.S), int(tiers.A), int(tiers.B), int(tiers.C)])
	quit(0)
