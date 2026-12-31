## What two or more members of the party do together: who can, what it costs and what it does.
extends TestCase

const T := BattleEvent.Type
const FIRE := "res://addons/godot_jrpg/demo/skills/fire.tres"

var party: Party
var engine: BattleEngine
var one: Player
var two: Player
var enemy: Enemy
var skill: TeamSkill

## Does 10 each time.
class SteadyDamage extends FormulaEffectDamage:
	func calculate(_param: FormulaEffectDamageParameter) -> int:
		return 10

class NoCritical extends FormulaEffectCriticalChance:
	func calculate(_param: FormulaEffectCriticalChanceParameter) -> float:
		return 0.0

func before_each() -> void:
	party = PARTY.create_runtime_copy()
	one = party.players[0]
	two = party.players[1]
	skill = make_team_skill([PARTY.players[0], PARTY.players[1]])
	party.team_skills = [skill]
	start()

func after_each() -> void:
	GameManager.start_new_game()

func make_blow() -> EffectList:
	var effect := EffectDamage.new()
	effect.damage_formula = SteadyDamage.new()
	effect.critical_chance_formula = NoCritical.new()
	var list := EffectList.new()
	list.entries = [effect]
	return list

func make_team_skill(members: Array) -> TeamSkill:
	var made := TeamSkill.new()
	made.display_name = "Together"
	made.leader = members[0]
	made.effects = make_blow()
	made.targets = Target.new()
	made.used_on = Skill.USED_ON.BATTLE
	made.is_strong = true
	for member: Player in members.slice(1):
		var part := TeamPart.new()
		part.player = member
		part.skill = Skill.new()
		part.skill.effects = make_blow()
		part.power = 3.0
		part.rank = 2
		made.partners.append(part)
	return made

func start() -> void:
	for member in party.get_members():
		member.status.clear()
		member.skills.clear()
		member.charge = 0
		member.fill_up()
	var settings := BattleSettings.new()
	settings.rules = load(BattleEngine.DEFAULT_RULES).duplicate(true)
	settings.rules.damage_spread = 0.0
	var entry := EnemySettings.new()
	entry.enemy = make_enemy()
	entry.enemy.stats.hp.base_value = 5000
	settings.enemies.append(entry)
	engine = BattleEngine.new(settings, party, HeadlessPresenter.new(BrainDumb.new(), true), 1)
	enemy = engine.enemies[0]
	engine.current_battler = one

func find_action(actor: Battler) -> BattleActionTeam:
	for action in engine.make_request(actor).actions:
		if action is BattleActionTeam:
			return action
	return null

func charge_both() -> void:
	one.charge = Battler.MAX_CHARGE
	two.charge = Battler.MAX_CHARGE

func do(action: BattleAction) -> int:
	var before := enemy.current_hp
	var targets: Array[Battler] = [enemy]
	engine.perform(action.with_targets(targets))
	return before - enemy.current_hp

func test_who_can_start_it() -> void:
	check(find_action(one) != null and find_action(two) != null, "both know it")
	check(not find_action(one).can_use(), "nobody is charged")
	one.charge = Battler.MAX_CHARGE
	two.charge = 30
	check(not find_action(one).can_use(), "one isn't")
	two.charge = Battler.MAX_CHARGE
	check(find_action(one).can_use() and find_action(two).can_use(), "both are")
	two.die()
	check(not find_action(one).can_use(), "one fell")
	two.recover()
	two.add_status(load("res://addons/godot_jrpg/resources/status/asleep.tres"), engine.rng)
	check(not find_action(one).can_use(), "one sleeps")

func test_someone_who_is_not_there() -> void:
	party.players = [one]
	party.reserve = [two]
	start()
	check_eq(find_action(one), null, "the other one waits outside")
	engine.players.append(two)
	check(find_action(one) != null, "now they are both in")

func test_what_it_does_and_costs() -> void:
	skill.mp_cost = 4
	charge_both()
	var mp := [one.current_mp, two.current_mp]
	check_eq(do(find_action(one)), 40, "10 and three times 10")
	check_eq([one.charge, two.charge], [0, 0], "both are empty")
	check_eq([one.current_mp, two.current_mp], [mp[0] - 4, mp[1] - 4], "and both paid")
	var joined := engine.events.filter(func(event: BattleEvent): return event.type == T.JOINED_IN)
	check_eq(joined.map(func(event: BattleEvent): return event.battler), [two], "who followed")
	charge_both()
	check_eq(do(find_action(two)), 40, "the same when the other one starts it")
	check_eq(engine.power, 1.0, "the next action is normal")

func test_focus_is_for_everybody() -> void:
	charge_both()
	one.focus = 1
	check_eq(do(find_action(one)), int(40 * engine.rules.focus_multipliers[0]), "all of it")
	check_eq(one.focus, 0, "spent")

func test_the_first_blow_can_end_it() -> void:
	charge_both()
	enemy.current_hp = 5
	do(find_action(one))
	check(not engine.events.any(func(event: BattleEvent): return event.type == T.JOINED_IN), "there is nobody left to hit")

func test_the_others_wait_longer() -> void:
	charge_both()
	var action := find_action(one)
	var targets: Array[Battler] = [enemy]
	engine.scheduler.advance()
	engine.current_battler = (engine.scheduler as CTBScheduler).current
	action = find_action(one if engine.current_battler != two else two)
	var other: Battler = action.get_others()[0]
	var before: int = engine.scheduler.counters[other]
	var expected := engine.scheduler.preview(6, action, targets)
	engine.perform(action.with_targets(targets))
	check(engine.scheduler.counters[other] > before, "their turn moved")
	engine.scheduler.refresh()
	engine.scheduler.end_turn(action.get_rank(engine.rules))
	check_eq(engine.scheduler.preview(6), expected, "as the preview said")

func test_it_charges_who_has_no_strong_move() -> void:
	do(BattleActionAttack.new(one))
	check(one.charge > 0, "one of the two")
	party.team_skills.clear()
	start()
	do(BattleActionAttack.new(one))
	check_eq(one.charge, 0, "without it there is nothing to charge")

func test_an_order_only_uses_its_own_charge() -> void:
	charge_both()
	skill.partners[0].power = 60.0
	var brain := BrainPlanner.new()
	brain.support = 0.0
	var order := PartyOrder.new()
	order.brain = brain
	one.order = order
	two.order = null
	check(not brain.get_action(engine.make_request(one)) is BattleActionTeam, "the player chooses for the other one")
	two.order = order
	check(brain.get_action(engine.make_request(one)) is BattleActionTeam, "both follow orders")

func test_three_together() -> void:
	skill = make_team_skill([PARTY.players[0], PARTY.players[1], PARTY.players[0]])
	party.team_skills = [skill]
	start()
	check_eq(find_action(one), null, "nobody does two parts")
	check_eq(engine.events.size(), 0, "nothing happened")

func test_a_bond_teaches_it() -> void:
	var bond := Bond.new()
	bond.resource_path = "res://test_team_bond.tres"
	bond.player = PARTY.players[1]
	bond.levels = [BondLevel.new()]
	bond.levels[0].points = 5
	bond.levels[0].team_skill = skill
	var book := BondBook.new()
	book.bonds = [bond]
	var bonds := BondLog.new(book)
	party.team_skills.clear()
	bonds.apply_to(party)
	check_eq(party.team_skills, [] as Array[TeamSkill], "not yet")
	bonds.add_points(bond, 5)
	bonds.apply_to(party)
	bonds.apply_to(party)
	check_eq(party.team_skills, [skill] as Array[TeamSkill], "once")

func test_it_is_saved() -> void:
	var file: TeamSkill = load("res://addons/godot_jrpg/demo/skills/team/timberfall.tres")
	GameManager.start_new_game()
	var played: Party = GameManager.party
	check(played.learn_team_skill(file) and not played.learn_team_skill(file), "it is learned once")
	var save := SaveState.new()
	save.store_party(played)
	check_eq(save.restore_party(GameManager.starting_party).team_skills, [file] as Array[TeamSkill], "saved")
	save.party_data.erase("team_skills")
	save.version = 17
	save.migrate()
	check_eq(save.version, SaveState.CURRENT_VERSION, "version")
	check_eq(save.restore_party(GameManager.starting_party).team_skills.size(), 0, "an older save has none")

func test_the_ones_of_the_demo() -> void:
	GameManager.start_new_game()
	for file in JRPGLibrary.find_resources(&"TeamSkill"):
		var made: TeamSkill = load(file)
		if made.leader is Enemy:
			# See test_monster_combinations.gd.
			continue
		check(made.get_members().all(func(member: Battler): return GameManager.party.find_member(member) != null), "%s has who does it" % file)
		check(made.icon != null and made.get_others_text(GameManager.party.find_member(made.leader)) != "", "%s can be shown" % file)
