class_name Skill extends Resource

enum USED_ON {MAP, BATTLE, BOTH}

@export var display_name: String
@export var description: String
@export var used_on: USED_ON
@export var effects: EffectList
@export var targets: Target
@export var message: String
@export var icon: Texture2D
@export var mp_cost: int
## It needs a full charge, which grows by fighting and by receiving damage, and empties it. See [BattleRules].
@export var is_strong: bool = false
## Optional VFX played on each target when the skill is used in battle.
@export var vfx: VFX
## What the user does: the name of an animation of its character. Without it, a common one takes its place.
@export_custom(PROPERTY_HINT_ENUM_SUGGESTION, "cast,cast_long,attack,attack_2,stab,spin,bash,slam,taunt")
var animation: StringName = &"cast"
## Runs to the target, as in an attack.
@export var is_melee: bool = false
## How long the user waits for the next turn: 1 is very quick, 3 is a normal attack, 6 is twice that.
@export_range(1, 10) var rank: int = 3

## Apply effects to a target.
func apply_effects(target: Battler, attacker: Battler = null, engine: BattleEngine = null) -> void:
	var was_alive := target.is_alive()
	if effects != null and effects.entries != null:
		for effect in effects.entries:
			if effect != null:
				effect.apply(target, attacker, engine)
				# The rest does nothing to a battler that this effect killed.
				if was_alive and not target.is_alive():
					return

## Whether it would change something in the target now.
func is_useful(target: Battler) -> bool:
	return effects != null and effects.entries.any(func(effect: Effect): return effect and effect.is_useful(target))

## Checks if the battler has enough MP, and the charge for a strong move.
func can_pay_cost(user: Battler) -> bool:
	return user.current_mp >= mp_cost and (not is_strong or user.charge >= Battler.MAX_CHARGE)

## Consumes MP and charge.
func pay_cost(user: Battler) -> void:
	if is_strong:
		user.charge = 0
	if mp_cost > 0:
		user.current_mp -= mp_cost
		user.current_mp = max(user.current_mp, 0)
