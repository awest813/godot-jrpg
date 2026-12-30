## Plays the battle that the Database asked for, or simulates it many times. The editor can't give
## arguments to a scene, so it leaves them in a file.
extends Control

const SCENE := "res://addons/godot_jrpg/editor/battle_test/test_battle.tscn"
const REQUEST_PATH := "res://.godot/godot_jrpg_test_battle.cfg"
## For each way to play and each level.
const SIMULATIONS := 100
## The levels below and above that are tried too.
const LEVELS_AROUND := 2

@export var battle_scene: PackedScene

@onready var label: Label = %Label

static func write_request(path: String, level: int, is_simulation: bool) -> void:
	var request := ConfigFile.new()
	request.set_value("battle", "path", path)
	request.set_value("battle", "level", level)
	request.set_value("battle", "is_simulation", is_simulation)
	request.save(REQUEST_PATH)

func _ready() -> void:
	var request := ConfigFile.new()
	var settings: BattleSettings = null
	if request.load(REQUEST_PATH) == OK:
		settings = load(request.get_value("battle", "path")) as BattleSettings
	if settings == null:
		label.text = "Open this from a battle in the Database."
		return
	if settings.enemies.is_empty() or settings.enemies.any(func(entry: EnemySettings): return entry == null or entry.enemy == null):
		label.text = "This battle has no enemies, or an empty place in its list of enemies."
		return
	GameManager.start_new_game()
	var level: int = request.get_value("battle", "level", 1)
	if request.get_value("battle", "is_simulation", false):
		label.text = "Simulating..."
		label.text = get_report(settings, await compare(settings, GameManager.party, level, SIMULATIONS), level)
		print(label.text)
	else:
		set_level(GameManager.party, level)
		await play(settings)
		get_tree().quit()

func play(settings: BattleSettings) -> void:
	label.hide()
	var battle: Battle = battle_scene.instantiate()
	add_child(battle)
	battle.setup(settings)
	UI.set_ui_lock(false)
	await battle.run()

static func set_level(party: Party, level: int) -> void:
	for player in party.get_members():
		player.raise_to_level(level)
		player.fill_up()

## How a battle goes for a party that only attacks, and for one that follows the first [PartyOrder] of the game.
## Nobody loses levels, so [param party] has to be the one of a new game.
static func compare(settings: BattleSettings, party: Party, level: int, count: int) -> Array[Dictionary]:
	var orders := PartyOrderList.get_for_game().orders
	var styles: Array[Dictionary] = [
		{name = "Only attacking", brain = BrainDumb.new()},
		{name = "Playing well", brain = orders[0].brain if orders else BrainSkills.new()},
	]
	var results: Array[Dictionary] = []
	for near_level: int in [level - LEVELS_AROUND, level, level + LEVELS_AROUND]:
		if near_level < 1:
			continue
		var copy := party.create_runtime_copy()
		set_level(copy, near_level)
		for style in styles:
			var result := await simulate(settings, copy, count, style.brain)
			result.merge({level = near_level, style = style.name})
			results.append(result)
	return results

## The party doesn't use its items, and nobody from the reserve comes in.
static func simulate(settings: BattleSettings, party: Party, count: int, brain: Brain) -> Dictionary:
	var result := {count = count, wins = 0, turns = 0.0, hp = 0.0, worst_hp = 0.0, fallen = 0.0}
	var left: Array[float] = []
	for i in count:
		var copy := party.create_runtime_copy()
		for player in copy.players:
			var controller := PlayerNPCController.new()
			controller.brain = brain
			player.controller = controller
		var engine := BattleEngine.new(settings, copy, HeadlessPresenter.new(), i)
		engine.max_turns = 1000
		var is_won := await engine.run() == BattleEngine.Result.VICTORY
		result.turns += float(engine.turn_number) / count
		if is_won:
			result.wins += 1
			var hp := 0.0
			for player in copy.players:
				hp += float(player.current_hp) / player.get_max_hp() / copy.players.size()
				# Who fell has 1 after a victory.
				result.fallen += 1.0 if player.current_hp <= 1 else 0.0
			left.append(hp)
	if left:
		left.sort()
		result.hp = left.reduce(func(sum: float, hp: float): return sum + hp, 0.0) / left.size()
		result.worst_hp = left[left.size() / 10]
		result.fallen /= left.size()
	return result

static func get_report(settings: BattleSettings, results: Array[Dictionary], level: int) -> String:
	var lines: PackedStringArray = [settings.resource_path.get_file(), get_verdict(results, level), ""]
	for result in results:
		if result.style == results[0].style:
			lines.append("Level %d" % result.level)
		var text := "    %s: won %d%% in %.0f turns" % [result.style, get_win_rate(result), result.turns]
		if result.wins:
			text += ", with %d%% of the HP left (%d%% in a bad one)" % [roundi(100.0 * result.hp), roundi(100.0 * result.worst_hp)]
		if result.fallen >= 0.05:
			text += ", %.1f fell" % result.fallen
		lines.append(text)
	lines.append_array(["", "%d battles for each line. The party chooses alone and uses no items, so a person does a bit better." % results[0].count])
	return "\n".join(lines)

## In plain words, for the level that was asked.
static func get_verdict(results: Array[Dictionary], level: int) -> String:
	var rates := results.filter(func(result: Dictionary): return result.level == level).map(get_win_rate)
	if rates[0] >= 95:
		return "Easy at level %d: attacking is enough." % level
	if rates[1] >= 90:
		return "Fair at level %d: it asks for some thought." % level
	if rates[1] >= 50:
		return "Hard at level %d: also a party that plays well loses sometimes. Good for a boss." % level
	return "Too hard at level %d: most parties lose." % level

static func get_win_rate(result: Dictionary) -> int:
	return roundi(100.0 * result.wins / result.count)
