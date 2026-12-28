## Class for the usable or passive items.
##
## - If the item have and effect, it's active, an can be consumable.
## [br]- If the item don't have an effect, it's passive. It can have traits to define the passive effects.
## It can also be consumable, but it will have no effect.
## [br]- If the item have an effect and a trait, it is both passive and active, and can be consumable.
## [br]- If the item don't have neither an effect and a trait... well, it's useless.
class_name Item extends Stuff

## Enum to define where the item can be used.
enum USED_ON {
			MAP, ## The item can be used in map. 
			BATTLE, ## The item can be used in battle.
			BOTH ## The item can be used both in map and in battle.
			}
## Refers to the enum that define where the item can be used.
@export var used_on: USED_ON
## Is this item consumable? If it is consumable, it will vanish after use. Otherwise, it will stand in inventory.
@export var is_consumable: bool = true
## The effects for the item. If it have effects, it is an active item. If not, it is a passive item.
@export var effects: EffectList
## The traits for the item. This can be used in passive items.
@export var traits: TraitList
## The targets for the item. It can be, one or all; and enemies, or allies, or both. See [Target] for more
## information.
@export var targets: Target
## Optional VFX played on each target when the item is used in battle.
@export var vfx: VFX
## How long the user waits for the next turn: 1 is very quick, 3 is a normal attack, 6 is twice that.
@export_range(1, 10) var rank: int = 2

## Apply effect for a single target.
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

## Consume the item, removing it from inventory.
func consume(inventory: Inventory) -> void:
	if is_consumable:
		inventory.remove_item(self)
