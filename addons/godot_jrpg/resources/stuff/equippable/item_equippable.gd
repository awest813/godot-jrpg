## Something that a [Player] wears. A trait on it also counts for whoever wears it: with a
## [TraitCanUseSkill], for example, a sword teaches a skill while it is in the hand.
@abstract class_name ItemEquippable extends Stuff

## The base values are added to the stats of whoever has it equipped.
@export var stats_modifiers: Stats
@export var traits: TraitList
## How a weapon or a shield looks in the hand. Without one, the character keeps what its own model has.
@export var model: PackedScene

## How many times a smith can make it better.
const MAX_PLUS := 3
## What each time adds to its stats, and to its price. A stat grows by 1 at least.
const PLUS_RATE := 0.1

## The better ones, by the thing of the file and then by how good. There is only one of each, so they stack in the
## [Inventory] like the others.
static var better: Dictionary[ItemEquippable, Array] = {}

## 1 is "+1". The one of the file is 0.
var plus: int = 0
## The one of the file, for a better one.
var base: ItemEquippable

## The one of the file.
func get_base() -> ItemEquippable:
	return base if base else self

## Without stats there is nothing to make better.
func can_improve() -> bool:
	return plus < MAX_PLUS and get_base().stats_modifiers != null and not get_base().is_key \
			and get_base().get_stats().any(func(stat: Stat): return stat.base_value > 0)

func get_stats() -> Array[Stat]:
	var found: Array[Stat] = []
	if stats_modifiers:
		for stat_name: StringName in stats_modifiers.get_stat_names():
			var stat := stats_modifiers.get(stat_name) as Stat
			if stat:
				found.append(stat)
	return found

## The same thing after a good smith had it. It isn't in any file: a save remembers the file and the number.
func get_improved(level: int) -> ItemEquippable:
	level = clampi(level, 0, MAX_PLUS)
	var from := get_base()
	if level == 0 or from.stats_modifiers == null:
		return from
	var made: Array = better.get_or_add(from, [])
	for i in range(made.size() + 1, level + 1):
		made.append(from.make_better(i))
	return made[level - 1]

func make_better(level: int) -> ItemEquippable:
	var copy := duplicate() as ItemEquippable
	copy.base = self
	copy.plus = level
	copy.display_name = "%s +%d" % [display_name, level]
	copy.price = int(price * (1.0 + PLUS_RATE * 2.0 * level))
	copy.stats_modifiers = stats_modifiers.create_draft()
	for stat in copy.get_stats():
		if stat.base_value > 0:
			stat.base_value += maxi(roundi(stat.base_value * PLUS_RATE * level), level)
	return copy

## The property of [EquipmentSlots] where it goes.
@abstract func get_slot_name() -> String

## Its kind, which decides who can wear it. Can be null.
@abstract func get_type() -> Resource
