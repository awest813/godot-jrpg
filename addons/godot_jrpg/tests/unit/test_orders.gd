## Members of the party who follow an order, and the brain that they use.
extends TestCase

const MEND := "res://addons/godot_jrpg/demo/skills/mend.tres"
const FIRE := "res://addons/godot_jrpg/demo/skills/fire.tres"
const HASTE := "res://addons/godot_jrpg/demo/skills/haste.tres"
const CLEAVE := "res://addons/godot_jrpg/demo/skills/cleave.tres"
const TONIC := "res://addons/godot_jrpg/demo/items/tonic.tres"
const ORDERS := "res://addons/godot_jrpg/resources/battle/orders/"

class AskedPresenter extends HeadlessPresenter:
	var times: int = 0
	var takes_over: bool = false

	func ask(request: BattleRequest) -> BattleAction:
		times += 1
		return super(request)

	func is_taking_over() -> bool:
		return takes_over

var party: Party
var engine: BattleEngine
var presenter: AskedPresenter

func before_each() -> void:
	party = PARTY.create_runtime_copy()
	for player in party.players:
		# Only what each test teaches them.
		player.player_class = null
		player.second_class = null
		player.grimoire = null
		player.skills.clear()
		player.status.clear()
		player.stats.mp = Stat.new()
		player.stats.mp.id = Stat.ID.MP
		player.stats.mp.base_value = 100
		player.refresh_traits()
		player.fill_up()
	var settings := BattleSettings.new()
	for i in 3:
		var entry := EnemySettings.new()
		entry.enemy = make_enemy()
		entry.enemy.stats.hp.base_value = 2000
		settings.enemies.append(entry)
	presenter = AskedPresenter.new()
	engine = BattleEngine.new(settings, party, presenter, 1)

func get_order(file: String) -> PartyOrder:
	return load(ORDERS + file + ".tres")

func think(file: String, skills: Array, player: Player = party.players[0]) -> BattleAction:
	player.skills.assign(skills.map(func(path: String): return load(path)))
	return get_order(file).brain.get_action(engine.make_request(player))

func hurt(battler: Battler, rate: float) -> void:
	battler.current_hp = roundi(battler.get_max_hp() * rate)

func test_heals_who_needs_it() -> void:
	check(not is_skill(think("fight_wisely", [MEND]), MEND), "nobody is hurt")
	hurt(party.players[1], 0.3)
	var action := think("fight_wisely", [MEND])
	check(is_skill(action, MEND), "someone is hurt")
	check_eq(action.targets, [party.players[1]], "and it is for them")
	check(not is_skill(think("save_mp", [MEND]), MEND), "it costs MP")
	hurt(party.players[1], 0.65)
	check(not is_skill(think("fight_wisely", [MEND]), MEND), "it isn't much")
	check(is_skill(think("heal_first", [MEND]), MEND), "for a healer it is")

func test_items_are_only_for_healers() -> void:
	party.inventory.items.clear()
	party.inventory.add_item(load(TONIC), 1)
	hurt(party.players[1], 0.3)
	check(think("fight_wisely", []) is BattleActionAttack, "the player keeps the items")
	check(think("heal_first", []) is BattleActionItem, "the healer uses them")

func test_raises_the_fallen() -> void:
	party.players[1].die()
	var skill := (load(MEND) as Skill).duplicate(true) as Skill
	var cure := EffectStatusCure.new()
	cure.status = party.players[1].dead_status
	skill.effects.entries.push_front(cure)
	skill.targets.include_dead = true
	party.players[0].skills = [skill]
	var action := get_order("heal_first").brain.get_action(engine.make_request(party.players[0]))
	check(action is BattleActionSkill and action.targets == [party.players[1]], "it raises who fell")

func test_chooses_the_best_blow() -> void:
	engine.enemies[1].current_hp = 1
	var action := think("save_mp", [])
	check(action is BattleActionAttack and action.targets == [engine.enemies[1]], "the one that falls")
	engine.enemies[1].current_hp = 2000
	check(is_skill(think("all_out", [CLEAVE]), CLEAVE), "all of them at once")
	for enemy in engine.enemies.slice(1):
		enemy.die()
	check(think("fight_wisely", [CLEAVE]) is BattleActionAttack, "but not for only one")

func test_support_goes_first_in_long_battles_and_once() -> void:
	var action := think("fight_wisely", [HASTE])
	check(is_skill(action, HASTE), "a long battle")
	for player in party.players:
		player.add_status(load("res://addons/godot_jrpg/resources/status/haste.tres"))
	check(think("fight_wisely", [HASTE]) is BattleActionAttack, "everybody has it")
	for player in party.players:
		player.status.clear()
	for enemy in engine.enemies:
		enemy.current_hp = 5
	check(think("fight_wisely", [HASTE]) is BattleActionAttack, "it is almost over")

func test_everything_it_chooses_is_legal() -> void:
	for file: String in ["fight_wisely", "all_out", "save_mp", "heal_first"]:
		for path in JRPGLibrary.find_resources(&"Skill"):
			hurt(party.players[1], 0.2)
			var action := think(file, [path])
			check(engine.make_request(party.players[0]).is_legal(action), "%s with %s" % [file, path.get_file()])

func test_an_order_is_followed_without_asking() -> void:
	var player := party.players[0]
	player.controller = PlayerManualController.new()
	var request := engine.make_request(player)
	await player.controller.choose(request)
	check_eq(presenter.times, 1, "without an order it asks")
	player.order = get_order("fight_wisely")
	check(await player.controller.choose(request) != null, "it chooses")
	check_eq(presenter.times, 1, "without asking")
	presenter.takes_over = true
	await player.controller.choose(request)
	check_eq(presenter.times, 2, "the player took over")

func test_the_list_goes_around() -> void:
	var list := PartyOrderList.get_for_game()
	var order: PartyOrder = null
	for i in list.orders.size():
		order = list.get_next(order)
		check_eq(order, list.orders[i], "the next one")
	check_eq(list.get_next(order), null, "back to choosing")
	check_eq(list.get_next(null, -1), list.orders.back(), "and backwards")

func test_the_party_wins_alone() -> void:
	for file: String in ["fight_wisely", "all_out", "save_mp", "heal_first"]:
		var copy := (load("res://addons/godot_jrpg/demo/actors/party.tres") as Party).create_runtime_copy()
		for player in copy.players:
			player.fill_up()
			player.order = get_order(file)
		var battle := BattleEngine.new(load("res://addons/godot_jrpg/demo/battle/road_1.tres"), copy, presenter, 3)
		battle.max_turns = 300
		check_eq(await battle.run(), BattleEngine.Result.VICTORY, file)
	check_eq(presenter.times, 0, "nobody asked")

func is_skill(action: BattleAction, path: String) -> bool:
	return action is BattleActionSkill and action.skill == load(path)

func test_the_order_is_saved() -> void:
	var player := party.players[0]
	var save := SaveState.new()
	player.order = get_order("all_out")
	check_eq(save.store_player(player).order, save.get_id(player.order), "its file")
	var data := save.store_player(player)
	check_eq(save.restore_player(data, party).order, player.order, "and it comes back")

func test_only_the_greedy_steal() -> void:
	var steal := "res://addons/godot_jrpg/demo/skills/steal.tres"
	var loot := Loot.new()
	loot.item = load(TONIC)
	engine.enemies[1].fill_pockets([loot])
	check(not is_skill(think("fight_wisely", [steal]), steal), "it doesn't help to win")
	var action := think("steal_first", [steal])
	check(is_skill(action, steal), "it steals")
	check_eq(action.targets, [engine.enemies[1]] as Array[Battler], "from who has something")
	engine.enemies[1].pockets.clear()
	check(not is_skill(think("steal_first", [steal]), steal), "and then it fights")
