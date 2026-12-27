## Class that describes info for a player. It's like a player character sheet.
class_name Player extends Battler

## The player's face used in battle and menus.
@export var face: CompressedTexture2D
## The player's level.
@export var level: int = 1
## The player's current xp.
@export var xp: int = 0
## The player's class.
@export var player_class: PlayerClass
## The formula used to calculate the necessary xp required to achieve a certain level.
@export var xp_formula: FormulaXP
## The character equipment
@export var equip: EquipmentSlots

## Signal emitted when player level up.
signal leveled_up(new_level: int)

func _init() -> void:
	super()
	equip = EquipmentSlots.new()

func create_runtime_copy() -> Battler:
	var copy: Player = super()
	copy.equip = equip.create_runtime_copy()
	copy.refresh_traits()
	return copy

## Adds an amount of xp to player.
func get_skills() -> Array[Skill]:
	var result := super()
	if player_class and player_class.grimoire:
		for skill in player_class.grimoire.skills:
			if skill and not result.has(skill):
				result.append(skill)
	return result

func add_xp(amount: int):
	xp += amount
	check_level_up()

## Checks if the player leveled up by earning xp.
func check_level_up():
	var xp_formula_param = FormulaXPParameter.new()
	xp_formula_param.level = level + 1 
	var required = int(xp_formula.calculate(xp_formula_param))
	if required <= 0:
		required = 1
	while xp >= required:
		level += 1
		xp -= required
		update_base_stats()
		leveled_up.emit(level)
		print("[Battler] %s level up to level %d!" % [name, level])
		xp_formula_param.level = level + 1
		required = int(xp_formula.calculate(xp_formula_param))
		if required <= 0:
			required = 1

## Goes up to a level without the XP. It never goes down.
func raise_to_level(new_level: int) -> void:
	while level < new_level:
		level += 1
		update_base_stats()

## Updates the stats when the battler level up. It uses a [FormulaStatGrowthParameter] 
## to give flexibility to the rules for updating stats. Learn more at [Formula] and [StatGrowth].
func update_base_stats():
	if player_class == null:
		return
	var param = FormulaStatGrowthParameter.new()
	param.level = level

	for stat_name in ["hp", "mp", "attack", "defense", "intelligence", "speed", "accuracy", "evasion", "luck"]:
		var stat = stats.get_stat_by_name(stat_name)
		var growth_formula = player_class.get(stat_name + "_growth")
		param.base_stat_value = stat.base_value
		stat.level_growth_value = growth_formula.calculate(param)

func change_equipment(slot: EquipmentSlot, new_item: ItemEquippable) -> ItemEquippable:
	var old_item = null

	if slot is WeaponSlot:
			old_item = equip.weapon.item
			equip.weapon.item = new_item
	elif slot is ArmorSlot:
			old_item = equip.armor.item
			equip.armor.item = new_item
	elif slot is AccessorySlot:
			old_item = equip.accessory.item
			equip.accessory.item = new_item
	elif slot is HeadSlot:
			old_item = equip.head.item
			equip.head.item = new_item
	elif slot is ShieldSlot:
			old_item = equip.shield.item
			equip.shield.item = new_item

	refresh_traits()
	
	return old_item
