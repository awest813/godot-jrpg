class_name TraitAggregator extends Resource

# --- All traits list
var all_traits: TraitList = TraitList.new()
# Weak, because the battler already owns this object: two strong references would never be freed.
var battler_ref: WeakRef
var sources: Array[TraitList] = []
## What the equipment and the skill board add to each stat.
var bonus_stats: Dictionary[Stat.ID, int] = {}

func _init(_battler: Battler) -> void:
	battler_ref = weakref(_battler)
	clear_cache()

func refresh():
	clear_cache()
	collect_traits()

func clear_cache() -> void:
	all_traits.entries.clear()
	sources.clear()
	bonus_stats.clear()

func collect_traits():
	get_sources()
	for source: TraitList in sources:
		if source == null: 
			continue
		for _trait in source.entries:
			if _trait:
				all_traits.entries.append(_trait)

## Adds the base values of [member ItemEquippable.stats_modifiers].
func add_equipment_stats(modifiers: Stats) -> void:
	if modifiers == null:
		return
	for stat_name: String in Stat.ID:
		var stat: Stat = modifiers.get(stat_name.to_lower())
		if stat and stat.base_value != 0:
			var id: Stat.ID = Stat.ID[stat_name]
			add_bonus(id, stat.base_value)

func add_bonus(id: Stat.ID, amount: int) -> void:
	bonus_stats[id] = bonus_stats.get(id, 0) + amount

func get_sources():
	var battler: Battler = battler_ref.get_ref()
	if battler is Player:
		if battler.player_class and battler.player_class.traits:
			sources.append(battler.player_class.traits)
		for mastered: PlayerClass in battler.class_points:
			if battler.has_mastered(mastered):
				sources.append(mastered.mastery_traits)
		for slot in battler.equip.get_slots():
			if slot.item:
				sources.append(slot.item.traits)
				add_equipment_stats(slot.item.stats_modifiers)
		for panel: SkillPanel in battler.get_learned_panels():
			add_bonus(panel.stat, panel.amount)
			if panel.traits:
				sources.append(panel.traits)
	if battler.traits:
		sources.append(battler.traits)
	sources.append_array(battler.added_traits)
	for s in battler.status:
		if s.traits:
			sources.append(s.traits)

#---------------
#--- FACADES ---
#---------------
func get_stat_modified(target_stat_id: Stat.ID, base_value: float) -> int:
	var sum: int = bonus_stats.get(target_stat_id, 0)
	var mult: float = 1.0
	for _trait in all_traits.entries:
		if _trait is TraitStat and _trait.stat and _trait.stat.id == target_stat_id:
			sum += _trait.sum
			mult *= _trait.multiplier
	return int((base_value + sum) * mult)

## What the traits of a kind do to a damage: at least 1 is left, except when one of them makes it 0.
## [param way] is -1 when their sums protect. Only the traits of [param element] count, if there is one.
func modify_damage(type: Script, damage: float, way: int, element: Element = null) -> int:
	var sum: int = 0
	var mult: float = 1.0
	for _trait in all_traits.entries:
		if is_instance_of(_trait, type) and (element == null or _trait.element and _trait.element.name == element.name):
			sum += _trait.sum
			mult *= _trait.multiplier
	if damage <= 0.0 or mult <= 0.0:
		return 0
	return maxi(int((damage + way * sum) * mult), 1)

func get_damage_dealt_modified(damage: float) -> int:
	return modify_damage(TraitDamageDealt, damage, 1)

func get_damage_received_modified(damage: float) -> int:
	return modify_damage(TraitDamageReceived, damage, -1)

func get_elemental_damage_dealt_modified(element: Element, damage: float) -> int:
	return modify_damage(TraitElementDamageDealt, damage, 1, element)

func get_elemental_damage_received_modified(element: Element, damage: float) -> int:
	return modify_damage(TraitElementDamageReceived, damage, -1, element)

func get_effect_damage_dealt_modified(damage: float) -> int:
	return modify_damage(TraitEffectDamageDealt, damage, 1)

func get_effect_damage_received_modified(damage: float) -> int:
	return modify_damage(TraitEffectDamageReceived, damage, -1)

func get_effect_elemental_damage_dealt_modified(element: Element, damage: float) -> int:
	return modify_damage(TraitEffectElementDamageDealt, damage, 1, element)

func get_effect_elemental_damage_received_modified(element: Element, damage: float) -> int:
	return modify_damage(TraitEffectElementDamageReceived, damage, -1, element)

func get_status_chance_on_attack() -> Dictionary[Status, float]:
	var status_with_chance: Dictionary[Status, float] = {}
	
	for _trait in all_traits.entries:
		if _trait is TraitStatusChanceAttack and _trait.status:
			var current_highest = status_with_chance.get(_trait.status, 0.0)
			if _trait.chance > current_highest:
				status_with_chance[_trait.status] = _trait.chance
				
	return status_with_chance

func get_status_chance_on_defend() -> Dictionary[Status, float]:
	var status_with_chance: Dictionary[Status, float] = {}
	
	for _trait in all_traits.entries:
		if _trait is TraitStatusChanceDefend and _trait.status:
			var current_highest = status_with_chance.get(_trait.status, 0.0)
			if _trait.chance > current_highest:
				status_with_chance[_trait.status] = _trait.chance
				
	return status_with_chance

func is_status_canceled(status: Status) -> bool:
	return all_traits.entries.any(func(_trait: Trait):
		return _trait is TraitStatusCancel and _trait.status and _trait.status.name == status.name)

func get_attack_elements() -> Array[Element]:
	var elements: Array[Element] = []
	for _trait in all_traits.entries:
		if _trait is TraitElementOfAttack and _trait.element:
			elements.append(_trait.element)
	return elements

## How many times it hits with a normal attack.
func get_attack_count() -> int:
	var count: int = 1
	for _trait in all_traits.entries:
		if _trait is TraitAdditionalAttack:
			count += _trait.extra_attacks_number
	return maxi(count, 1)

func get_turn_delay_modified(base_delay: int) -> int:
	var mult: float = 1.0
	for _trait in all_traits.entries:
		if _trait is TraitTurnDelay:
			mult *= _trait.multiplier
	return roundi(base_delay * mult)

func get_encounter_rate() -> float:
	return multiply(TraitEncounterRate)

func get_charge_rate() -> float:
	return multiply(TraitChargeRate)

func get_steal_rate() -> float:
	return multiply(TraitStealRate)

## The level of the locks that they can pick, or 0 for someone who is no thief.
func get_thievery() -> int:
	var level: int = 0
	for _trait in all_traits.entries:
		if _trait is TraitThievery:
			level = maxi(level, _trait.level)
	return level

## All the multipliers of a kind of trait together.
func multiply(type: Script) -> float:
	var mult: float = 1.0
	for _trait in all_traits.entries:
		if is_instance_of(_trait, type):
			mult *= _trait.multiplier
	return mult

func has_trait_no_xp() -> bool:
	for _trait in all_traits.entries:
		if _trait is TraitNoXp:
			return true
	return false
