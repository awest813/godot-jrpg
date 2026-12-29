## What happens in the middle of a battle.
extends TestCase

const T := BattleEvent.Type
const WRATH: Skill = preload("res://addons/godot_jrpg/demo/skills/kings_wrath.tres")

var party: Party
var presenter: HeadlessPresenter
var settings: BattleSettings

func before_each() -> void:
	party = PARTY.create_runtime_copy()
	for player in party.players:
		player.status.clear()
		player.stats.hp.base_value = 5000
		player.fill_up()
	presenter = HeadlessPresenter.new(BrainDumb.new(), true)
	settings = BattleSettings.new()
	settings.enemies = [make_entry("King"), make_entry("Guard")]

func make_entry(enemy_name: String) -> EnemySettings:
	var entry := EnemySettings.new()
	entry.enemy = make_enemy()
	entry.enemy.name = enemy_name
	return entry

func add_moment(when: BattleMoment.When, enemy: Enemy = settings.enemies[0].enemy) -> BattleMoment:
	var moment := BattleMoment.new()
	moment.when = when
	moment.enemy = enemy
	settings.moments.append(moment)
	return moment

func play(max_turns: int = 0) -> BattleEngine:
	var engine := BattleEngine.new(settings, party, presenter, 1)
	engine.max_turns = max_turns
	await engine.run()
	return engine

func get_types() -> Array:
	return presenter.events.map(func(event: BattleEvent): return event.type)

func get_events(type: BattleEvent.Type) -> Array[BattleEvent]:
	return presenter.events.filter(func(event: BattleEvent): return event.type == type)

func test_each_happens_once_in_its_time() -> void:
	var there := add_moment(BattleMoment.When.THERE)
	var low := add_moment(BattleMoment.When.HP)
	var alone := add_moment(BattleMoment.When.ALONE, null)
	var engine := await play()
	var moments := get_events(T.MOMENT)
	check_eq(moments.size(), 3, "three moments")
	check(get_types().find(T.MOMENT) < get_types().find(T.TURN_STARTED) and moments[0].moment == there, "one before the first turn")
	for event in moments:
		if event.moment == low:
			check(event.hp > 0 and event.hp <= event.battler.get_max_hp() * 0.5 and event.battler == engine.enemies[0], "the king is weak")
	check(moments.any(func(event: BattleEvent): return event.moment == alone), "the last one standing")
	check(engine.moments.is_empty(), "nothing is left")

func test_after_its_turns() -> void:
	add_moment(BattleMoment.When.TURNS).turns = 2
	for entry in settings.enemies:
		entry.enemy.stats.hp.base_value = 100000
	var engine := await play(60)
	var index := presenter.events.find(get_events(T.MOMENT)[0])
	var before := presenter.events.slice(0, index).filter(func(event: BattleEvent): return event.type == T.ACTION_STARTED and event.battler == engine.enemies[0])
	check_eq(before.size(), 2, "its turns")

func test_help_arrives() -> void:
	var moment := add_moment(BattleMoment.When.THERE)
	moment.arrivals = [make_entry("Guard")]
	var last := add_moment(BattleMoment.When.THERE, moment.arrivals[0].enemy)
	var money := party.money
	var engine := await play()
	check_eq(engine.result, BattleEngine.Result.VICTORY, "won")
	check_eq(engine.enemies.map(func(enemy: Enemy): return enemy.name), ["King", "Guard", "Guard B"], "names")
	check_eq(get_events(T.ARRIVED)[0].battler, engine.enemies[2], "the new one")
	check(get_events(T.TURN_STARTED).any(func(event: BattleEvent): return event.battler == engine.enemies[2]), "it has turns")
	check(get_events(T.MOMENT).any(func(event: BattleEvent): return event.moment == last), "it can have its own moments")
	check_eq(party.money - money, settings.enemies[0].enemy.money * 3, "its reward")
	check_eq(engine.files.size(), 3, "the quests count it")

func test_the_last_one_can_come_back_as_another() -> void:
	var moment := add_moment(BattleMoment.When.FALLS)
	moment.arrivals = [make_entry("True King")]
	settings.enemies.resize(1)
	var engine := await play()
	var types := get_types()
	check_eq(types.find(T.MOMENT) + 1, types.find(T.DIED), "it talks before it disappears")
	check(types.find(T.ARRIVED) < types.find(T.BATTLE_ENDED), "the battle goes on")
	check_eq(types.count(T.DIED), 2, "until both fell")
	check_eq(engine.result, BattleEngine.Result.VICTORY, "won")

func test_a_skill_that_it_does_not_know() -> void:
	add_moment(BattleMoment.When.THERE).skill = WRATH
	var engine := await play(1)
	var event := get_events(T.ACTION_STARTED)[0]
	check(event.battler == engine.enemies[0] and event.action.get_data() == WRATH, "at once")
	check(not get_events(T.STAT_CHANGED).is_empty(), "it works")
	check(not engine.history.get(engine.enemies[0], []).has(event.action), "it isn't its turn")

func test_who_can_not_act_waits() -> void:
	var enemy := make_enemy()
	var moment := BattleMoment.new()
	moment.when = BattleMoment.When.THERE
	check(moment.is_now(enemy, 0, 1), "now")
	var stun := Status.new()
	stun.action_restriction = Status.ACTION_RESTRICTIONS.CANT_ACT
	enemy.status.append(stun)
	check(not moment.is_now(enemy, 0, 1), "later")

func test_the_same_seed_repeats_it() -> void:
	add_moment(BattleMoment.When.HP).arrivals = [make_entry("Guard")]
	await play(80)
	var first := presenter.get_transcript()
	before_each()
	add_moment(BattleMoment.When.HP).arrivals = [make_entry("Guard")]
	await play(80)
	check_eq(presenter.get_transcript(), first, "the same battle")

func test_the_editor_describes_them() -> void:
	var moment := JRPGMoments.create(settings, JRPGMoments.When.HP)
	check_eq(moment.enemy, null, "two enemies: the designer chooses")
	check_eq(Array(JRPGMoments.get_problems(settings, moment)), ["nothing happens"], "an empty one")
	moment.enemy = settings.enemies[0].enemy
	moment.lines = [TalkLine.create("King", "Rise!")] as Array[TalkLine]
	moment.arrivals = [make_entry("Guard"), make_entry("Mage")] as Array[EnemySettings]
	moment.skill = WRATH
	check_eq(JRPGMoments.describe_when(moment), "King has 50% of its HP", "when")
	check_eq(JRPGMoments.describe_what(moment), "Guard and Mage arrive, King's Wrath, \"Rise!\"", "what")
	check(JRPGMoments.get_problems(settings, moment).is_empty(), "nothing is wrong")
	moment.enemy = make_enemy()
	moment.when = BattleMoment.When.FALLS
	check_eq(JRPGMoments.get_problems(settings, moment).size(), 2, "someone else, and a skill after falling")
	check_eq(JRPGMoments.NAMES.size(), BattleMoment.When.size(), "all of them")
	check_eq(JRPGMoments.When, BattleMoment.When, "in the same order")
	check_eq(JRPGMoments.guess_speaker(load("res://addons/godot_jrpg/demo/actors/enemies/bone_king.tres")), "Bone King", "who talks")
