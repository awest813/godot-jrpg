## Plays the battle that the Database asked for, or simulates it many times. The editor can't give
## arguments to a scene, so it leaves them in a file.
extends Control

const SCENE := "res://addons/godot_jrpg/editor/battle_test/test_battle.tscn"
const REQUEST_PATH := "res://.godot/godot_jrpg_test_battle.cfg"
const SIMULATIONS := 200
## How often the party of a simulation uses a skill instead of attacking.
const SKILL_CHANCE := 0.5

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
	set_level(GameManager.party, request.get_value("battle", "level", 1))
	if request.get_value("battle", "is_simulation", false):
		label.text = "Simulating..."
		label.text = get_report(settings, await simulate(settings, GameManager.party, SIMULATIONS))
		print(label.text)
	else:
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

## Everybody attacks and uses skills without a plan, so a person does better than this.
static func simulate(settings: BattleSettings, party: Party, count: int) -> Dictionary:
	var result := {count = count, wins = 0, turns = 0.0, hp = 0.0, fallen = 0.0}
	for i in count:
		var copy := party.create_runtime_copy()
		for player in copy.players:
			var controller := PlayerNPCController.new()
			controller.brain = BrainSkills.new()
			controller.brain.skill_chance = SKILL_CHANCE
			player.controller = controller
		var engine := BattleEngine.new(settings, copy, HeadlessPresenter.new(), i)
		engine.max_turns = 1000
		var is_won := await engine.run() == BattleEngine.Result.VICTORY
		result.turns += float(engine.turn_number) / count
		if is_won:
			result.wins += 1
			for player in copy.players:
				result.hp += float(player.current_hp) / player.get_max_hp() / copy.players.size()
	if result.wins:
		result.hp /= result.wins
	return result

static func get_report(settings: BattleSettings, result: Dictionary) -> String:
	return "%s\n\nWon %d%% of %d battles\n%.0f turns on average\n%d%% of the HP left after winning\n\nThe party attacks and uses skills without a plan, and no items: a person does better." \
			% [settings.resource_path.get_file(), roundi(100.0 * result.wins / result.count), result.count, result.turns, roundi(100.0 * result.hp)]
