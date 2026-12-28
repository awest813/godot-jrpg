## The formulas and constants of battles. Change [code]default_battle_rules.tres[/code] for the whole game,
## or set [member BattleSettings.rules] for one battle.
class_name BattleRules extends Resource

@export var hit_chance_formula: FormulaHitChance
@export var critical_chance_formula: FormulaCriticalChance
@export var damage_calculator: DamageCalculator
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

@export_group("End")
## Players who fell get up with 1 HP after a victory, or when the others escaped.
@export var fallen_recover: bool = true
## The part of the XP that the members who weren't in the battle get.
@export_range(0.0, 1.0, 0.05) var reserve_xp_rate: float = 0.5

@export_group("Status")
## The status received when defending.
@export var defend_status: Status
