class_name EffectDamage extends Effect

const EDITOR_TEXT := "Damage: {damage_formula}[, {elements}]"
const EDITOR_REQUIRED: PackedStringArray = ["damage_formula"]

@export var damage_formula: FormulaEffectDamage
@export var chance_formula: FormulaEffectChance
@export var critical_chance_formula: FormulaEffectCriticalChance
@export var is_critical: bool = false

func apply(target: Battler, attacker: Battler = null, engine: BattleEngine = null):
	if engine == null or attacker == null:
		return
	if chance_formula != null and engine.is_effect_missed(self, attacker, target):
		engine.add_event(BattleEvent.Type.MISSED, target)
		return
	engine.is_last_hit_critical = false
	engine.damage(target, engine.rules.damage_calculator.calculate_effect_damage(self, attacker, target, engine))
