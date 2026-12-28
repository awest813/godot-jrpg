class_name TraitAggregator extends Resource

# --- All traits list
var all_traits: TraitList = TraitList.new()
# Weak, because the battler already owns this object: two strong references would never be freed.
var battler_ref: WeakRef
var sources: Array[TraitList] = []
## What the equipment adds to each stat.
var equipment_stats: Dictionary[Stat.ID, int] = {}

func _init(_battler: Battler) -> void:
	battler_ref = weakref(_battler)
	clear_cache()

func refresh():
	clear_cache()
	collect_traits()

func clear_cache() -> void:
	all_traits.entries.clear()
	sources.clear()
	equipment_stats.clear()

func collect_traits():
	get_sources()
	for source: TraitList in sources:
		if source == null: 
			continue
		for _trait in source.entries:
			all_traits.entries.append(_trait)

## Adds the base values of [member ItemEquippable.stats_modifiers].
func add_equipment_stats(modifiers: Stats) -> void:
	if modifiers == null:
		return
	for stat_name: String in Stat.ID:
		var stat: Stat = modifiers.get(stat_name.to_lower())
		if stat and stat.base_value != 0:
			var id: Stat.ID = Stat.ID[stat_name]
			equipment_stats[id] = equipment_stats.get(id, 0) + stat.base_value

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
	if battler.traits:
		sources.append(battler.traits)
	for s in battler.status:
		if s.traits:
			sources.append(s.traits)

#---------------
#--- FACADES ---
#---------------
func get_stat_modified(target_stat_id: Stat.ID, base_value: float) -> int:
	var sum: int = equipment_stats.get(target_stat_id, 0)
	var mult: float = 1.0
	
	for _trait in all_traits.entries:
		if _trait is TraitStat:
			if _trait.stat.id == target_stat_id:
				sum += _trait.sum
				mult *= _trait.multiplier
				
	return int((base_value + sum) * mult)

func get_elemental_damage_dealt_modified(target_element: Element, base_damage: float) -> int:
	var sum: int = 0
	var mult: float = 1.0
	
	for _trait in all_traits.entries:
		if _trait is TraitElementDamageDealt:
			if _trait.element.name == target_element.name:
				sum += _trait.sum
				mult *= _trait.multiplier
				
	return max(int((base_damage + sum) * mult), 1)

func get_elemental_damage_received_modified(target_element: Element, base_damage: float) -> int:
	var sum: int = 0
	var mult: float = 1.0
	
	for _trait in all_traits.entries:
		if _trait is TraitElementDamageReceived:
			if _trait.element.name == target_element.name:
				sum += _trait.sum
				mult *= _trait.multiplier
				
	return max(int((base_damage - sum) * mult), 1)

func get_damage_dealt_modified(base_damage: float) -> int:
	var sum: int = 0
	var mult: float = 1.0
	
	for _trait in all_traits.entries:
		if _trait is TraitDamageDealt:
			sum += _trait.sum
			mult *= _trait.multiplier
				
	return max(int((base_damage + sum) * mult), 1)

func get_damage_received_modified(base_damage: float) -> int:
	var sum: int = 0
	var mult: float = 1.0
	
	for _trait in all_traits.entries:
		if _trait is TraitDamageReceived:
			sum += _trait.sum
			mult *= _trait.multiplier

	return max(int((base_damage - sum) * mult), 1)

func get_status_chance_on_attack() -> Dictionary[Status, float]:
	var status_with_chance: Dictionary[Status, float] = {}
	
	for _trait in all_traits.entries:
		if _trait is TraitStatusChanceAttack:
			var current_highest = status_with_chance.get(_trait.status, 0.0)
			if _trait.chance > current_highest:
				status_with_chance[_trait.status] = _trait.chance
				
	return status_with_chance

func get_status_chance_on_defend() -> Dictionary[Status, float]:
	var status_with_chance: Dictionary[Status, float] = {}
	
	for _trait in all_traits.entries:
		if _trait is TraitStatusChanceDefend:
			var current_highest = status_with_chance.get(_trait.status, 0.0)
			if _trait.chance > current_highest:
				status_with_chance[_trait.status] = _trait.chance
				
	return status_with_chance

func get_effect_elemental_damage_dealt_modified(target_element: Element, base_damage: float) -> int:
	var sum: int = 0
	var mult: float = 1.0
	
	for _trait in all_traits.entries:
		if _trait is TraitEffectElementDamageDealt:
			if _trait.element.name == target_element.name:
				sum += _trait.sum
				mult *= _trait.multiplier
				
	return max(int((base_damage + sum) * mult), 1)

func get_effect_elemental_damage_received_modified(target_element: Element, base_damage: float) -> int:
	var sum: int = 0
	var mult: float = 1.0
	
	for _trait in all_traits.entries:
		if _trait is TraitEffectElementDamageReceived:
			if _trait.element.name == target_element.name:
				sum += _trait.sum
				mult *= _trait.multiplier
				
	return max(int((base_damage - sum) * mult), 1)

func get_effect_damage_dealt_modified(base_damage: float) -> int:
	var sum: int = 0
	var mult: float = 1.0
	
	for _trait in all_traits.entries:
		if _trait is TraitEffectDamageDealt:
			sum += _trait.sum
			mult *= _trait.multiplier
				
	return max(int((base_damage + sum) * mult), 1)

func get_effect_damage_received_modified(base_damage: float) -> int:
	var sum: int = 0
	var mult: float = 1.0
	
	for _trait in all_traits.entries:
		if _trait is TraitEffectDamageReceived:
			sum += _trait.sum
			mult *= _trait.multiplier

	return max(int((base_damage - sum) * mult), 1)

func get_turn_delay_modified(base_delay: int) -> int:
	var mult: float = 1.0
	for _trait in all_traits.entries:
		if _trait is TraitTurnDelay:
			mult *= _trait.multiplier
	return roundi(base_delay * mult)

func get_encounter_rate() -> float:
	var mult: float = 1.0
	for _trait in all_traits.entries:
		if _trait is TraitEncounterRate:
			mult *= _trait.multiplier
	return mult

func get_charge_rate() -> float:
	var mult: float = 1.0
	for _trait in all_traits.entries:
		if _trait is TraitChargeRate:
			mult *= _trait.multiplier
	return mult

func has_trait_no_xp() -> bool:
	for _trait in all_traits.entries:
		if _trait is TraitNoXp:
			return true
	return false
