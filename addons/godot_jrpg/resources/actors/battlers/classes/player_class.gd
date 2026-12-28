## The class for... classes! I mean, character classes.
## It have some [StatGrowth] variables, so the progression for a stat is defined here.
class_name PlayerClass extends Resource

## The class name.
@export var name: String
## The class description.
@export_multiline var description: String
## The list of traits for the class
@export var traits: TraitList
## The skills that anybody in this class knows from the start.
@export var grimoire: Grimoire
## What the class teaches, in order, for the class points that its member earns in battles.
@export var levels: Array[ClassLevel] = []
## What stays with a character who finished every level, whatever their class is afterwards.
@export var mastery_traits: TraitList

@export_group("Equipment")
## The kinds of weapon it can use. Empty is all of them.
@export var weapon_types: Array[WeaponType] = []
## The kinds of armor it can wear. Empty is all of them.
@export var armor_types: Array[ArmorType] = []
## The kinds of headgear it can wear. Empty is all of them.
@export var head_types: Array[HeadType] = []
## The kinds of shield it can use. Empty is all of them.
@export var shield_types: Array[ShieldType] = []
## Slots that this class never uses.
@export_flags("Weapon", "Armor", "Head", "Shield", "Accessory") var closed_slots: int = 0

@export_group("Growth Methods")
## The progression by level for hp.
@export var hp_growth: StatGrowth
## The progression by level for mp.
@export var mp_growth: StatGrowth
## The progression by level for attack.
@export var attack_growth: StatGrowth
## The progression by level for defense.
@export var defense_growth: StatGrowth
## The progression by level for intelligence.
@export var intelligence_growth: StatGrowth
## The progression by level for speed.
@export var speed_growth: StatGrowth
## The progression by level for accuracy.
@export var accuracy_growth: StatGrowth
## The progression by level for evasion.
@export var evasion_growth: StatGrowth
## The progression by level for luck.
@export var luck_growth: StatGrowth

## Whether its members can wear something. A character can have a [TraitCanUseEquip] that says otherwise:
## see [method Player.can_equip].
func can_equip(item: ItemEquippable) -> bool:
	if closed_slots & (1 << EquipmentSlots.SLOT_NAMES.find(item.get_slot_name())):
		return false
	var types: Array = []
	if item is Weapon: types = weapon_types
	elif item is Armor: types = armor_types
	elif item is Head: types = head_types
	elif item is Shield: types = shield_types
	return types.is_empty() or types.has(item.get_type())

## The level that this many class points reach.
func get_level_for(points: int) -> int:
	var level: int = 0
	for step in levels:
		points -= step.points
		if points < 0:
			break
		level += 1
	return level

## The class points that a level takes, counted from zero.
func get_points_for(level: int) -> int:
	var total: int = 0
	for step in levels.slice(0, level):
		total += step.points
	return total

## Everything that the class teaches up to a level.
func get_skills_for(level: int) -> Array[Skill]:
	var result: Array[Skill] = []
	if grimoire:
		result.append_array(grimoire.skills)
	for step in levels.slice(0, level):
		result.append_array(step.skills)
	return result
