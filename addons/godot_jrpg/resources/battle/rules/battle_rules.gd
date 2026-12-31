## The formulas and constants of battles. Change [code]default_battle_rules.tres[/code] for the whole game,
## or set [member BattleSettings.rules] for one battle.
class_name BattleRules extends Resource

@export var hit_chance_formula: FormulaHitChance
@export var critical_chance_formula: FormulaCriticalChance
@export var damage_calculator: DamageCalculator
## How different two equal blows can be: with 0.1, each one does from 10% less to 10% more. The preview shows the middle.
@export_range(0.0, 0.5, 0.01) var damage_spread: float = 0.0
## How long a battler waits between turns, from its speed.
@export var turn_delay_formula: FormulaTurnDelay
## Whether the party gets away. Without it, nobody can escape from any battle.
@export var escape_chance_formula: FormulaEscapeChance

@export_group("Ranks")
## The wait after an action is multiplied by its rank. This one is used at the start of the battle and when
## a turn is skipped. Skills and items have their own.
@export_range(1, 10) var default_rank: int = 3
@export_range(1, 10) var attack_rank: int = 3
@export_range(1, 10) var defend_rank: int = 2
@export_range(1, 10) var escape_rank: int = 3

@export_range(1, 10) var focus_rank: int = 2

@export_group("Focus and strong moves")
## What the next blow or cure is multiplied by, after focusing once, twice... Nobody can focus without any.
@export var focus_multipliers: Array[float] = [1.7, 3.0, 4.5]
## A [member Skill.is_strong] needs 100 of charge. This is what an attack or a skill gives to its user.
@export_range(0, 100) var charge_on_action: int = 8
@export_range(0, 100) var charge_on_focus: int = 12
## For losing all the HP. A blow gives the part of it that it took.
@export_range(0, 500) var charge_on_damage: int = 80

@export_group("Stealing")
## The chance of an enemy that steals from the party. The other way around, each thing has its own.
@export_range(0.0, 1.0, 0.05) var enemy_steal_chance: float = 0.6
## Stealing from someone who can't act, like one asleep, is this many times easier.
@export_range(1.0, 5.0, 0.1) var helpless_steal_rate: float = 2.0

@export_group("Monster team")
## The turns that each monster has when the party calls them. The quick ones may take some of the others.
@export_range(1, 10) var helper_turns: int = 2
## The party catches its breath meanwhile: the part of the HP that whoever stands gets back.
@export_range(0.0, 1.0, 0.05) var helper_rest: float = 0.4

@export_group("End")
## Players who fell get up with 1 HP after a victory, or when the others escaped.
@export var fallen_recover: bool = true
## The part of the XP that the members who weren't in the battle get.
@export_range(0.0, 1.0, 0.05) var reserve_xp_rate: float = 0.5

@export_group("Status")
## The status received when defending.
@export var defend_status: Status

func get_focus_multiplier(focus: int) -> float:
	return 1.0 if focus <= 0 or focus_multipliers.is_empty() else focus_multipliers[mini(focus, focus_multipliers.size()) - 1]
