## Takes the party to a place of the [WorldMap] where they were, like Zoom and the Chimaera Wing of Dragon Quest. For a
## skill or an item that is used on the map: the player chooses the place, and only then pays for it. In a battle it does
## nothing.
class_name EffectTravel extends Effect

const EDITOR_TEXT := "Flies to a known place"

## Also from the maps that can't be left with the world map alone, like a dungeon. A map can still forbid it: see
## [member Map3D.allows_flight].
@export var works_inside: bool = true

## The one of a skill or an item, or null.
static func find_in(effects: EffectList) -> EffectTravel:
	for effect in effects.entries if effects else ([] as Array[Effect]):
		if effect is EffectTravel:
			return effect
	return null

func is_useful(_target: Battler) -> bool:
	return false
