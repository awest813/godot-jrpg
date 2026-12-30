## Class that describes info for a player. It's like a player character sheet.
class_name Player extends Battler

## The player's level.
@export var level: int = 1
## The player's current xp.
@export var xp: int = 0
## The player's class.
@export var player_class: PlayerClass
## The other classes that the player can change to. [CommandUnlockClass] adds more during the game.
@export var classes: Array[PlayerClass] = []
## Gives the skills that the player learned in it, and nothing else.
@export var second_class: PlayerClass
## What the player can learn with the skill points of the levels. Empty is nothing.
@export var skill_board: SkillBoard
## What it does in the battles without asking. Empty lets the player choose every action.
@export var order: PartyOrder
## The formula used to calculate the necessary xp required to achieve a certain level.
@export var xp_formula: FormulaXP
## The character equipment
@export var equip: EquipmentSlots

## Signal emitted when player level up.
signal leveled_up(new_level: int)
signal equipment_changed

## What the player earned in each class. It stays when the class changes.
@export_storage var class_points: Dictionary[PlayerClass, int] = {}
## The [member SkillPanel.id] of what the player learned in the [member skill_board].
@export_storage var learned_panels: Array[int] = []
## The skill points that were not of a level. See [CommandGiveSkillPoints].
@export_storage var bonus_skill_points: int = 0

## What it can do with others, of the ones that the party knows. Each battle fills it.
var team_skills: Array[TeamSkill] = []

func _init() -> void:
	super()
	equip = EquipmentSlots.new()

func create_runtime_copy() -> Battler:
	var copy: Player = super()
	copy.equip = equip.create_runtime_copy()
	copy.player_class = player_class
	copy.second_class = second_class
	copy.classes = classes.duplicate()
	copy.class_points = class_points.duplicate()
	copy.skill_board = skill_board
	copy.order = order
	copy.learned_panels = learned_panels.duplicate()
	copy.refresh_traits()
	copy.copy_condition(self)
	return copy

## Its own skills, and what it learned in its two classes and in its board.
func get_known_skills() -> Array[Skill]:
	var result := super()
	for each in [player_class, second_class]:
		if each:
			result.append_array(get_class_skills(each))
	for panel in get_learned_panels():
		result.append(panel.skill)
	return result

func has_strong_move() -> bool:
	return super() or team_skills.any(func(skill: TeamSkill): return skill.is_strong)

# --- Classes ---
## The classes that the player can choose from. The current ones are always there.
func get_classes() -> Array[PlayerClass]:
	var result: Array[PlayerClass] = []
	for each in [player_class, second_class] + classes:
		if each and not result.has(each):
			result.append(each)
	return result

func get_class_level(of: PlayerClass) -> int:
	return of.get_level_for(class_points.get(of, 0))

func get_class_skills(of: PlayerClass) -> Array[Skill]:
	return of.get_skills_for(get_class_level(of))

func has_mastered(of: PlayerClass) -> bool:
	return not of.levels.is_empty() and get_class_level(of) == of.levels.size()

## Returns false if the player already had it.
func unlock_class(new_class: PlayerClass) -> bool:
	if get_classes().has(new_class):
		return false
	# The first change would lose the one it started with.
	if player_class and not classes.has(player_class):
		classes.append(player_class)
	classes.append(new_class)
	return true

## Earns points in the current class. Returns true if it reached another level.
func add_class_points(amount: int) -> bool:
	if player_class == null:
		return false
	var old_level := get_class_level(player_class)
	class_points[player_class] = mini(class_points.get(player_class, 0) + amount, player_class.get_points_for(player_class.levels.size()))
	refresh_traits()
	return get_class_level(player_class) > old_level

## Changes the class. If it was the second one, they change places. What the new class can't wear goes to
## the inventory. Returns false if it isn't one of the player's classes.
func change_class(new_class: PlayerClass, inventory: Inventory) -> bool:
	if new_class == null or not get_classes().has(new_class):
		return false
	var known := get_classes()
	if new_class == second_class:
		second_class = player_class
	player_class = new_class
	for each in known:
		if not classes.has(each):
			classes.append(each)
	update_base_stats()
	refresh_traits()
	take_off_forbidden(inventory)
	return true

## Null is no second class. Returns false if the player can't have it.
func change_second_class(new_class: PlayerClass) -> bool:
	if new_class and (new_class == player_class or not get_classes().has(new_class)):
		return false
	if second_class and not classes.has(second_class):
		classes.append(second_class)
	second_class = new_class
	return true

# --- Skill board ---
## The skill points to spend. They are counted from the level, so changing a board never loses any.
func get_skill_points() -> int:
	if skill_board == null:
		return 0
	var points := skill_board.get_points_for(level) + bonus_skill_points
	for panel in get_learned_panels():
		points -= panel.cost
	return maxi(points, 0)

func get_learned_panels() -> Array[SkillPanel]:
	var result: Array[SkillPanel] = []
	if skill_board:
		result = skill_board.panels.filter(has_panel)
	return result

func has_panel(panel: SkillPanel) -> bool:
	return learned_panels.has(panel.id)

## Whether it is a start, or next to a panel that the player learned.
func is_panel_open(panel: SkillPanel) -> bool:
	return panel.is_start or get_learned_panels().any(func(other: SkillPanel): return HexGrid.are_neighbours(panel.place, other.place))

func can_learn_panel(panel: SkillPanel) -> bool:
	return skill_board != null and skill_board.panels.has(panel) and not has_panel(panel) \
			and is_panel_open(panel) and panel.cost <= get_skill_points()

## Whether there is a panel to learn now.
func can_learn_something() -> bool:
	return skill_board != null and skill_board.panels.any(can_learn_panel)

## Returns false, changing nothing, if the player can't have it yet.
func learn_panel(panel: SkillPanel) -> bool:
	if not can_learn_panel(panel):
		return false
	learned_panels.append(panel.id)
	refresh_traits()
	return true

## All the points come back.
func forget_panels() -> void:
	learned_panels.clear()
	refresh_traits()

# --- Level ---
## Adds an amount of xp to player.
func add_xp(amount: int):
	xp += amount
	check_level_up()

## The XP that the next level takes, counted from this one.
func get_required_xp() -> int:
	var param := FormulaXPParameter.new()
	param.level = level + 1
	return maxi(int(xp_formula.calculate(param)), 1)

## Checks if the player leveled up by earning xp.
func check_level_up():
	while xp >= get_required_xp():
		xp -= get_required_xp()
		level += 1
		update_base_stats()
		leveled_up.emit(level)
		print("[Battler] %s level up to level %d!" % [name, level])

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
		if growth_formula == null:
			continue
		param.base_stat_value = stat.base_value
		stat.level_growth_value = growth_formula.calculate(param)

# --- Equipment ---
## Whether the class lets the player wear it. A trait for this very item wins over the class.
func can_equip(item: ItemEquippable) -> bool:
	for _trait in trait_aggregator.all_traits.entries:
		if _trait is TraitCanNotUseEquip and _trait.equip == item:
			return false
	for _trait in trait_aggregator.all_traits.entries:
		if _trait is TraitCanUseEquip and _trait.equip == item:
			return true
	return player_class == null or player_class.can_equip(item)

## Puts an item in a slot, whatever the rules say, and returns the one that was there. The inventory is not
## changed: see [method wear].
func change_equipment(slot: EquipmentSlot, new_item: ItemEquippable) -> ItemEquippable:
	var old_item: ItemEquippable = null
	for own_slot in equip.get_slots():
		if own_slot.get_script() == slot.get_script():
			old_item = own_slot.item
			own_slot.item = new_item
	refresh_traits()
	equipment_changed.emit()
	return old_item

## Takes something from the inventory and wears it. What was in its place goes to the inventory.
func wear(item: ItemEquippable, inventory: Inventory) -> bool:
	if not can_equip(item) or inventory.get_amount(item) < 1:
		return false
	take_off(equip.get_slot_for(item), inventory)
	if item is Weapon and item.is_two_handed:
		take_off(equip.shield, inventory)
	elif item is Shield and equip.weapon.item and equip.weapon.item.is_two_handed:
		take_off(equip.weapon, inventory)
	inventory.remove_item(item)
	change_equipment(equip.get_slot_for(item), item)
	return true

func take_off(slot: EquipmentSlot, inventory: Inventory) -> void:
	var item := change_equipment(slot, null)
	if item:
		inventory.add_item(item)

func take_off_forbidden(inventory: Inventory) -> void:
	for slot in equip.get_slots():
		if slot.item and not can_equip(slot.item):
			take_off(slot, inventory)

## A copy of the player with other equipment, to compare them. A null item empties the slot.
func preview_equipment(slot: EquipmentSlot, item: ItemEquippable) -> Player:
	var preview := create_runtime_copy() as Player
	var inventory := Inventory.new()
	if item:
		inventory.add_item(item)
		preview.wear(item, inventory)
	else:
		for own_slot in preview.equip.get_slots():
			if own_slot.get_script() == slot.get_script():
				preview.take_off(own_slot, inventory)
	return preview

## Wears the best of the inventory in every slot, by [method rate_equipment].
func wear_best(inventory: Inventory) -> void:
	for slot in equip.get_slots():
		var best: ItemEquippable = null
		var best_rate := rate_equipment(self)
		for item in inventory.equippables:
			if equip.get_slot_for(item) == slot and can_equip(item):
				var rate := rate_equipment(preview_equipment(slot, item))
				if rate > best_rate:
					best = item
					best_rate = rate
		if best:
			wear(best, inventory)

## How good someone is with what they wear. The class decides whether the weapon or the magic counts more.
func rate_equipment(player: Player) -> float:
	var fights := stats.attack.get_value() >= stats.intelligence.get_value()
	return player.get_attack() * (3.0 if fights else 0.5) + player.get_intelligence() * (0.5 if fights else 3.0) \
			+ player.get_defense() * 2.0 + player.get_speed() * 2.0 + player.get_max_hp() * 0.1 + player.get_max_mp() * 0.1 \
			+ (player.get_accuracy() + player.get_evasion() + player.get_luck()) * 0.5

func get_attack_elements() -> Array[Element]:
	var result := super()
	if equip.weapon.item:
		for element in equip.weapon.item.elements:
			if not result.has(element):
				result.append(element)
	return result
