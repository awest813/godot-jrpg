## Plays the battle that the Database asked for. The editor can't give arguments to the scene that it plays, so it leaves
## them in a file. Without a window, it tries many battles for [JRPGBalance] instead, and closes.
extends Control

const SCENE := JRPGBalance.SCENE
const REQUEST_PATH := "res://.godot/godot_jrpg_test_battle.cfg"
## For each way to play and each level.
const SIMULATIONS := 100
## The levels below and above that are tried too.
const LEVELS_AROUND := 2

@export var battle_scene: PackedScene

@onready var label: Label = %Label

static func write_request(path: String, level: int) -> void:
	var request := ConfigFile.new()
	request.set_value("battle", "path", path)
	request.set_value("battle", "level", level)
	request.save(REQUEST_PATH)

func _ready() -> void:
	if JRPGBalance.ARGUMENT in OS.get_cmdline_user_args():
		await try_all(JRPGBalance.read_json(JRPGBalance.REQUEST_PATH))
		get_tree().quit()
		return
	var request := ConfigFile.new()
	var settings: BattleSettings = null
	if request.load(REQUEST_PATH) == OK:
		settings = load(request.get_value("battle", "path")) as BattleSettings
	if settings == null:
		label.text = "Open this from a battle in the Database."
		return
	if JRPGBalance.get_problem(settings):
		label.text = JRPGBalance.get_problem(settings)
		return
	GameManager.start_new_game()
	set_level(GameManager.party, request.get_value("battle", "level", 1))
	await play(settings)
	get_tree().quit()

## Each result is written when it is ready, so the editor can show it.
func try_all(request: Dictionary) -> void:
	for entry: Dictionary in request.get("requests", []):
		# A change during the battles makes the result old.
		var time := int(Time.get_unix_time_from_system())
		var settings := load(entry.path) as BattleSettings
		if settings and JRPGBalance.get_problem(settings) == "":
			GameManager.start_new_game()
			var result := await examine(settings, GameManager.party, int(entry.level), SIMULATIONS, request.get("is_wide", false))
			result.time = time
			JRPGBalance.store_result(entry.path, result)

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

## Everything that [JRPGBalance] explains. [param is_wide] tries the levels around too. Nobody loses levels, so
## [param party] has to be the one of a new game.
static func examine(settings: BattleSettings, party: Party, level: int, count: int, is_wide: bool) -> Dictionary:
	var orders := PartyOrderList.get_for_game().orders
	var brains: Array[Brain] = [BrainDumb.new(), orders[0].brain if orders else BrainSkills.new()]
	var lowest: int = party.players.map(func(player: Player): return player.level).min()
	var result := {level = level, rows = [], harm = {}, xp = settings.get_xp(), needed_xp = 0}
	for near_level: int in [level - LEVELS_AROUND, level, level + LEVELS_AROUND] if is_wide else [level]:
		if near_level < lowest and near_level != level:
			continue
		var copy := party.create_runtime_copy()
		set_level(copy, near_level)
		for i in brains.size():
			var row := await simulate(settings, copy, count, brains[i])
			row.merge({level = near_level, style = JRPGBalance.STYLES[i]})
			result.rows.append(row)
			if near_level == level and i == brains.size() - 1:
				result.harm = row.harm
				result.needed_xp = copy.players[0].get_required_xp()
			row.erase("harm")
	return result

## The party doesn't use its items, and nobody from the reserve comes in.
static func simulate(settings: BattleSettings, party: Party, count: int, brain: Brain) -> Dictionary:
	var result := {count = count, wins = 0, turns = 0.0, hp = 0.0, worst_hp = 0.0, fallen = 0.0, harm = {}}
	var left: Array[float] = []
	for i in count:
		var copy := party.create_runtime_copy()
		for player in copy.players:
			var controller := PlayerNPCController.new()
			controller.brain = brain
			player.controller = controller
		var presenter := HeadlessPresenter.new(BrainDumb.new(), true)
		var engine := BattleEngine.new(settings, copy, presenter, i)
		engine.max_turns = 1000
		var is_won := await engine.run() == BattleEngine.Result.VICTORY
		count_harm(presenter.events, engine, result.harm)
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
	var total: float = result.harm.values().reduce(func(sum: float, amount: float): return sum + amount, 0.0)
	for enemy: String in result.harm:
		result.harm[enemy] /= maxf(total, 1.0)
	return result

## Adds the HP that each kind of enemy took from the party.
static func count_harm(events: Array[BattleEvent], engine: BattleEngine, harm: Dictionary) -> void:
	var actor: Battler = null
	for event in events:
		if event.type in [BattleEvent.Type.ACTION_STARTED, BattleEvent.Type.COUNTERED]:
			actor = event.action.actor
		elif event.type == BattleEvent.Type.DAMAGED and event.battler is Player and actor is Enemy:
			# Without the letter that tells two equal ones apart.
			var enemy: String = engine.files[actor as Enemy].name
			harm[enemy] = harm.get(enemy, 0.0) + event.amount
