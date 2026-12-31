## Plays many whole battles, with every kind of action chosen at random.
extends TestCase

const BATTLES := 1000
const SKILLS := "res://addons/godot_jrpg/resources/skills/"
const ITEMS := "res://addons/godot_jrpg/resources/stuff/items/"

## Checks that the turn order shown before each choice is the one that follows.
class CheckingPresenter extends HeadlessPresenter:
	var expected: Array[Battler] = []
	var checked: int = 0
	var visits: int = 0
	var is_visited: bool = false
	var problems: PackedStringArray = []

	func get_turn_order_size() -> int:
		return 1

	func play(new_events: Array[BattleEvent]) -> void:
		super(new_events)
		for event in new_events:
			if event.type == BattleEvent.Type.REFLECTED:
				# Chance, like a miss: the preview shows what happens without it.
				expected = []
			if event.type == BattleEvent.Type.SIDE_CHANGED:
				is_visited = event.amount > 0
				visits += int(is_visited)
			if event.type == BattleEvent.Type.DIED and event.battler is Player and is_visited:
				# The others get its turns, so the party comes back at another time.
				expected = []
			if event.type == BattleEvent.Type.TURN_STARTED and expected:
				# The preview can't know who dies, and only that can change it.
				while expected and not expected[0].is_alive() and expected[0] != event.battler:
					expected.pop_front()
				checked += 1
				if expected[0] != event.battler:
					problems.append("expected %s, but %s acted" % [expected[0].name, event.battler.name])
				expected = []

	func remember(request: BattleRequest, action: BattleAction) -> BattleAction:
		# After a swap, the new one chooses in the same turn.
		expected.clear()
		if action is not BattleActionSwap:
			expected = request.preview(12, action, action.targets)
		return action

## Shared by both sides, so every choice of the battle is checked.
class CheckingBrain extends BrainRandom:
	func get_action(request: BattleRequest) -> BattleAction:
		var action := super(request)
		if request.presenter is CheckingPresenter:
			request.presenter.remember(request, action)
		return action

func play_battle(rng_seed: int, presenter: HeadlessPresenter) -> BattleEngine:
	var setup := RandomNumberGenerator.new()
	setup.seed = rng_seed
	var settings := BattleSettings.new()
	for i in setup.randi_range(1, 4):
		var enemy := make_enemy()
		enemy.stats.speed.base_value = setup.randi_range(1, 40)
		enemy.stats.attack.base_value = setup.randi_range(10, 200)
		enemy.stats.hp.base_value = setup.randi_range(50, 1500)
		enemy.current_hp = enemy.get_max_hp()
		enemy.skills = get_all(SKILLS, "Skill")
		(enemy.controller as EnemyAIController).brain = CheckingBrain.new()
		var enemy_settings := EnemySettings.new()
		enemy_settings.enemy = enemy
		settings.enemies.append(enemy_settings)
	var party := PARTY.create_runtime_copy()
	for player in party.players:
		player.stats.speed.base_value = setup.randi_range(1, 40)
		player.stats.attack.base_value = setup.randi_range(10, 200)
		player.skills = get_all(SKILLS, "Skill")
	if setup.randi_range(0, 1) == 0:
		party.reserve.append(party.players.pop_back())
	for item in get_all(ITEMS, "Item"):
		party.inventory.items[item] = 5
	# With a way out, a random party nearly always takes it before the end.
	settings.can_escape = setup.randi_range(0, 3) == 0
	var engine := BattleEngine.new(settings, party, presenter, rng_seed)
	engine.max_turns = 5000
	if setup.randi_range(0, 1) == 0:
		for i in setup.randi_range(1, 3):
			engine.helpers.append(make_helper(setup.randi_range(1, 40)))
	await engine.run()
	return engine

func make_helper(speed: int) -> Player:
	var monster := TeamMonster.new()
	monster.enemy = make_enemy()
	monster.enemy.stats.speed.base_value = speed
	monster.enemy.skills = get_all(SKILLS, "Skill")
	monster.brain = CheckingBrain.new()
	return monster.create_fighter(1)

var cache: Dictionary = {}

func get_all(dir: String, type: String) -> Variant:
	if not cache.has(dir):
		var skills: Array[Skill] = []
		var items: Array[Item] = []
		for file in DirAccess.get_files_at(dir):
			if file.ends_with(".tres"):
				var resource := load(dir + file)
				if resource is Skill: skills.append(resource)
				elif resource is Item: items.append(resource)
		cache[dir] = skills if type == "Skill" else items
	return cache[dir].duplicate()

func test_random_battles_end_1() -> void:
	await play_random_battles(0)

func test_random_battles_end_2() -> void:
	await play_random_battles(1)

func test_random_battles_end_3() -> void:
	await play_random_battles(2)

func test_random_battles_end_4() -> void:
	await play_random_battles(3)

## Plays a quarter of the 1,000 battles.
func play_random_battles(part: int) -> void:
	var results := {}
	var turns: int = 0
	for i in BATTLES / 4:
		var engine := await play_battle(part * BATTLES / 4 + i, HeadlessPresenter.new(BrainRandom.new()))
		results[engine.result] = results.get(engine.result, 0) + 1
		turns += engine.turn_number
	print("[Simulation] %d battles, %d turns, results: %s" % [BATTLES / 4, turns, results])
	check_eq(results.get(BattleEngine.Result.DRAW, 0) + results.get(BattleEngine.Result.NONE, 0), 0, "battles without a winner")
	check(results.get(BattleEngine.Result.VICTORY, 0) > 0 and results.get(BattleEngine.Result.DEFEAT, 0) > 0, "both sides win sometimes")
	check(results.get(BattleEngine.Result.ESCAPED, 0) > 0, "and sometimes the party escapes")

func test_the_same_seed_repeats_the_battle() -> void:
	var transcripts := {}
	for i in 100:
		var texts: Array[PackedStringArray] = []
		for run in 2:
			var presenter := HeadlessPresenter.new(BrainRandom.new(), true)
			await play_battle(i, presenter)
			texts.append(presenter.get_transcript())
			# Nothing may depend on the global source of chance.
			seed(run * 1000 + i)
			randi()
		check(texts[0] == texts[1], "battle %d repeats" % i)
		transcripts[texts[0]] = true
	check_eq(transcripts.size(), 100, "different battles with different seeds")

func test_the_previewed_turn_comes_next_1() -> void:
	await check_previews(0)

func test_the_previewed_turn_comes_next_2() -> void:
	await check_previews(100)

func check_previews(first_seed: int) -> void:
	var checked: int = 0
	for i in range(first_seed, first_seed + 100):
		var presenter := CheckingPresenter.new(CheckingBrain.new())
		await play_battle(i, presenter)
		checked += presenter.checked
		if presenter.problems:
			check(false, "battle %d: %s" % [i, presenter.problems[0]])
	print("[Simulation] %d previews checked" % checked)
	check(checked > 1000, "previews were checked")

func test_battles_do_not_change_the_game_data() -> void:
	var paths := [PARTY.resource_path, ENEMY.resource_path]
	for dir in [SKILLS, ITEMS, "res://addons/godot_jrpg/resources/status/"]:
		for file in DirAccess.get_files_at(dir):
			if file.ends_with(".tres"):
				paths.append(dir + file)
	var before := paths.map(func(path: String): return describe(load(path)))
	for i in 30:
		await play_battle(i, HeadlessPresenter.new(BrainRandom.new()))
	for i in paths.size():
		check_eq(describe(load(paths[i])), before[i], paths[i])

## Every saved value of a resource and of the ones inside it.
func describe(resource: Resource, seen: Dictionary = {}) -> String:
	if seen.has(resource):
		return ""
	seen[resource] = true
	var text := ""
	for property in resource.get_property_list():
		if property.usage & PROPERTY_USAGE_STORAGE and property.name != "script":
			text += "%s=%s;" % [property.name, describe_value(resource.get(property.name), seen)]
	return text

func describe_value(value: Variant, seen: Dictionary) -> String:
	if value is Resource:
		return describe(value, seen) if value.get_script() else value.resource_path
	if value is Array:
		return str(value.map(func(item: Variant): return describe_value(item, seen)))
	if value is Dictionary:
		return str(value.keys().map(func(key: Variant): return describe_value(key, seen) + ":" + str(value[key])))
	return str(value)
