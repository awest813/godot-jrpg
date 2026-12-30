## Focusing, and the moves that need a full charge.
extends TestCase

const T := BattleEvent.Type
const FIRE := "res://addons/godot_jrpg/demo/skills/fire.tres"
const HASTE := "res://addons/godot_jrpg/demo/skills/haste.tres"
const MEND := "res://addons/godot_jrpg/demo/skills/mend.tres"

var party: Party
var engine: BattleEngine
var player: Player
var enemy: Enemy

## An attack that always does the same damage.
class SteadyDamage extends FormulaDamage:
	func calculate(_param: FormulaDamageParameter) -> int:
		return 10

class NoCritical extends FormulaCriticalChance:
	func calculate(_param: FormulaCriticalChanceParameter) -> float:
		return 0.0

func before_each() -> void:
	party = PARTY.create_runtime_copy()
	for member in party.players:
		member.status.clear()
	var settings := BattleSettings.new()
	settings.rules = load(BattleEngine.DEFAULT_RULES).duplicate(true)
	settings.rules.damage_calculator.physical_damage_formula = SteadyDamage.new()
	settings.rules.critical_chance_formula = NoCritical.new()
	settings.rules.damage_spread = 0.0
	settings.rules.charge_on_action = 10
	settings.rules.charge_on_focus = 20
	settings.rules.charge_on_damage = 100
	var entry := EnemySettings.new()
	entry.enemy = make_enemy()
	entry.enemy.stats.hp.base_value = 5000
	settings.enemies.append(entry)
	engine = BattleEngine.new(settings, party, HeadlessPresenter.new(BrainDumb.new(), true), 1)
	player = party.players[0]
	player.skills = [make_strong_move()]
	player.current_mp = player.get_max_mp()
	enemy = engine.enemies[0]
	engine.current_battler = player

func make_strong_move() -> Skill:
	var skill: Skill = load(FIRE).duplicate(true)
	skill.is_strong = true
	skill.mp_cost = 0
	return skill

func do(action: BattleAction, on: Battler = enemy) -> void:
	var targets: Array[Battler] = [on]
	engine.perform(action.with_targets(targets))

func focus() -> void:
	do(BattleActionFocus.new(player, engine.rules.focus_multipliers), player)

func get_attack_damage() -> int:
	var before := enemy.current_hp
	do(BattleActionAttack.new(player))
	return before - enemy.current_hp

func test_focus_makes_the_next_blow_stronger() -> void:
	var normal := get_attack_damage()
	for multiplier: float in engine.rules.focus_multipliers:
		focus()
	check(not BattleActionFocus.new(player, engine.rules.focus_multipliers).can_use(), "there is a limit")
	check_eq(get_attack_damage(), int(normal * engine.rules.focus_multipliers.back()), "all of it")
	check_eq(player.focus, 0, "it is spent")
	focus()
	check_eq(get_attack_damage(), int(normal * engine.rules.focus_multipliers[0]), "once")
	check_eq(get_attack_damage(), normal, "normal again")

func test_focus_waits_for_something_that_uses_it() -> void:
	focus()
	do(BattleActionSkill.new(player, load(HASTE)), player)
	check_eq(player.focus, 1, "haste doesn't spend it")
	var ally := party.players[1]
	ally.stats.hp.base_value = 5000
	ally.current_hp = 1
	do(BattleActionSkill.new(player, load(MEND)), ally)
	var amount: int = load(MEND).effects.entries[0].amount
	check_eq(ally.current_hp, 1 + int(amount * engine.rules.focus_multipliers[0]), "a cure does")
	check_eq(player.focus, 0, "spent")

func test_focus_ends_with_the_battle_and_with_death() -> void:
	focus()
	engine.damage(player, 9999)
	check_eq(player.focus, 0, "dead")
	player.recover()
	focus()
	player.end_battle()
	check_eq(player.focus, 0, "after the battle")

func test_charge() -> void:
	var strong := BattleActionSkill.new(player, player.skills[0])
	check(not strong.can_use(), "it starts empty")
	do(BattleActionAttack.new(player))
	check_eq(player.charge, 10, "for attacking")
	focus()
	check_eq(player.charge, 30, "for focusing")
	engine.damage(player, player.get_max_hp() / 2)
	check(player.charge in [79, 80], "for losing half of its HP: %d" % player.charge)
	check_eq(enemy.charge, 0, "one without strong moves charges nothing")
	engine.change_charge(player, 500)
	check_eq(player.charge, Battler.MAX_CHARGE, "full")
	check(strong.can_use(), "ready")
	do(strong)
	check_eq(player.charge, 0, "empty again")
	player.charge = 40
	player.end_battle()
	check_eq(player.charge, 40, "it stays after the battle")

func test_charge_rate() -> void:
	var fast := TraitChargeRate.new()
	fast.multiplier = 2.0
	player.traits = TraitList.new()
	player.traits.entries = [fast]
	player.refresh_traits()
	do(BattleActionAttack.new(player))
	check_eq(player.charge, 20, "twice as fast")

func test_effect_changes_both() -> void:
	var effect := EffectCharge.new()
	effect.charge = 50
	effect.focus = 2
	effect.apply(player, player, engine)
	check_eq([player.charge, player.focus], [50, 2], "gained")
	effect.charge = -100
	effect.focus = -5
	check(effect.is_useful(player), "there is something to take")
	effect.apply(player, enemy, engine)
	check_eq([player.charge, player.focus], [0, 0], "lost")
	check(not effect.is_useful(player), "nothing left to take")

func test_rules_without_focus() -> void:
	var has_focus := func() -> bool: return engine.make_request(player).actions.any(func(action: BattleAction): return action is BattleActionFocus)
	check(has_focus.call(), "it can focus")
	engine.rules.focus_multipliers = []
	check(not has_focus.call(), "this game has no focus")
	check_eq(get_attack_damage(), 10, "and attacks still work")

func test_an_enemy_can_plan_a_great_blow() -> void:
	var tactic := Tactic.new()
	tactic.kind = Tactic.Kind.FOCUS
	var request := engine.make_request(enemy)
	check(tactic.get_action(request) is BattleActionFocus, "it focuses")
	enemy.focus = engine.rules.focus_multipliers.size()
	check_eq(tactic.get_action(request), null, "but not more than the limit")

func test_the_charge_is_saved() -> void:
	# This one is not a file.
	player.skills.clear()
	player.charge = 65
	var save := SaveState.new()
	save.store_party(party)
	check_eq(save.restore_party(party).players[0].charge, 65, "saved")
	save.party_data.players[0].erase("charge")
	save.version = 7
	save.migrate()
	check_eq(save.version, SaveState.CURRENT_VERSION, "version")
	check_eq(save.restore_party(party).players[0].charge, 0, "an older save has none")
