## Generic class that describes data, like stats and controller, for a battler. 
## It's like a battler character sheet with logic.
class_name Battler extends Actor

## This only exists because Godot has a bug with global names.
const TraitAggregatorScript = preload("uid://jpeqi1pb7q3t")

## The battler stats.
@export var stats: Stats
## The battler current status.
@export var status: Array[Status]
## The controller used by battler. It can be Manual, NPC, Simulation, or RL (Reinforcement Learning). Learn more in [BattlerController].
@export var controller: BattlerController
## The battler current HP. It emits a signal on changing.
@export var current_hp: int:
	set(val):
		current_hp = clamp(val, 0, get_max_hp()) if stats else val
		if hp_changed.get_connections().size() > 0:
			hp_changed.emit(current_hp)
## The battler current MP. It emits a signal on changing.
@export var current_mp: int:
	set(val):
		current_mp = clamp(val, 0, get_max_mp()) if stats else val
		if mp_changed.get_connections().size() > 0:
			mp_changed.emit(current_mp)
## The [TraitList] for the battler.
@export var traits: TraitList
## The battler elements. This can alter damage when used with traits. 
@export var elements: Array[Element]
## The list of skill of the player
@export var skills: Array[Skill]
## The grimoire containing skills available to this battler.
@export var grimoire: Grimoire
## The dead status used to check if the battler died.
@export var dead_status: Status = preload("uid://bhccddi8p1iq3")

## The class used to collect all traits in player, class, status, equip, etc.
var trait_aggregator: TraitAggregator
## The last damage taken, used for display purposes.
var last_damage_taken: int = 0
## The path of the resource this battler was copied from. See [method create_runtime_copy].
var definition_path: String = ""

@warning_ignore_start("unused_signal")
## Used to change values in [Bar] and [BarLabel].
signal hp_changed
signal mp_changed

func _init() -> void:
	trait_aggregator = TraitAggregatorScript.new(self)

## Returns a copy that can change during the game (HP, XP, status, equipment...) without changing the
## resource it came from. Always play with a copy: resources are shared and stay loaded, so changing
## them would leak into other battlers and into a new game.
func create_runtime_copy() -> Battler:
	var copy: Battler = duplicate(true)
	copy.definition_path = definition_path if definition_path else resource_path
	copy.stats = stats.duplicate(true)
	copy.skills = skills.duplicate()
	if grimoire:
		copy.grimoire = grimoire.create_runtime_copy()
	copy.status = []
	for s in status:
		if s != null:
			copy.status.append(s.create_runtime_copy())
	copy.refresh_traits()
	return copy

## Collects the traits again and keeps HP and MP inside their new limits. Call it after any change in
## equipment, status or level.
func refresh_traits() -> void:
	trait_aggregator.refresh()
	if current_hp > get_max_hp():
		current_hp = get_max_hp()
	if current_mp > get_max_mp():
		current_mp = get_max_mp()

## Adds a status to battler.
func add_status(_status: Status) -> void:
	status.append(_status.create_runtime_copy())
	refresh_traits()

## Removes a status safely by checking its name.
func remove_status(status_to_remove: Status) -> bool:
	var removed = false
	for i in range(status.size() - 1, -1, -1):
		if status[i].name == status_to_remove.name:
			status.remove_at(i)
			removed = true
	
	if removed:
		refresh_traits()
		
	return removed

## Counts one turn for the battler's status and temporary stat modifiers, removing the expired ones.
func update_status() -> void:
	var expired: Array[Status] = []
	for s in status:
		if s.process_duration():
			expired.append(s)
	for s in expired:
		remove_status(s)
	for stat in stats.get_all_stats():
		if stat:
			stat.update_modifiers()
	refresh_traits()

## Removes the stat modifiers that last a number of turns. Permanent ones are kept.
func remove_temporary_modifiers() -> void:
	for stat in stats.get_all_stats():
		if stat:
			stat.remove_temporary_modifiers()
	refresh_traits()

## Checks if battler is alive.
func is_alive() -> bool:
	if not is_instance_valid(self) or is_queued_for_deletion(): return false
	return not status.any(func(s: Status): return s.is_dead_state)

## Checks if battler is stunned.
func is_stunned() -> bool:
	return status.any(func(s: Status): return s.action_restriction == s.ACTION_RESTRICTIONS.CANT_ACT)

func can_attack_enemy() -> bool:
	return not status.any(func(s: Status): return s.action_restriction == s.ACTION_RESTRICTIONS.ATTACK_FOE)

func can_attack_ally() -> bool:
	return not status.any(func(s: Status): return s.action_restriction == s.ACTION_RESTRICTIONS.ATTACK_ALLY)

func can_attack_both_enemy_and_ally() -> bool:
	return not status.any(func(s: Status): return s.action_restriction == s.ACTION_RESTRICTIONS.ATTACK_ALLY)

## Makes the battler take damage
func take_damage(damage: int) -> void:
	last_damage_taken = damage
	current_hp -= damage
	print("[Battler] ", name, " took ", damage, " damage.")

## Kills the battler
func die() -> void:
	status.clear()
	status.append(dead_status)
	refresh_traits()

# --- Get stats methods ---
# -- Main stats --
## Get max hp from the battler
func get_max_hp() -> int:
	var base_val = float(stats.hp.get_value())
	var final_val = trait_aggregator.get_stat_modified(Stat.ID.HP, base_val)
	return int(final_val)

## Get max mp from the battler
func get_max_mp() -> int:
	var base_val = float(stats.mp.get_value())
	var final_val = trait_aggregator.get_stat_modified(Stat.ID.MP, base_val)
	return int(final_val)

## Get attack from the battler
func get_attack() -> int:
	var base_val = float(stats.attack.get_value()) 
	var final_val = trait_aggregator.get_stat_modified(Stat.ID.ATTACK, base_val)
	return int(final_val)

## Get defense from the battler
func get_defense() -> int:
	var base_val = float(stats.defense.get_value())
	var final_val = trait_aggregator.get_stat_modified(Stat.ID.DEFENSE, base_val)
	return int(final_val)

## Get intelligence from the battler
func get_intelligence() -> int:
	var base_val = float(stats.intelligence.get_value())
	var final_val = trait_aggregator.get_stat_modified(Stat.ID.INTELLIGENCE, base_val)
	return int(final_val)

## Get speed from the battler
func get_speed() -> int:
	var base_val = float(stats.speed.get_value())
	var final_val = trait_aggregator.get_stat_modified(Stat.ID.SPEED, base_val)
	return int(final_val)

## Get accuracy from the battler
func get_accuracy() -> int:
	var base_val = float(stats.accuracy.get_value())
	var final_val = trait_aggregator.get_stat_modified(Stat.ID.ACCURACY, base_val)
	return int(final_val)

## Get evasion from the battler
func get_evasion() -> int:
	var base_val = float(stats.evasion.get_value())
	var final_val = trait_aggregator.get_stat_modified(Stat.ID.EVASION, base_val)
	return int(final_val)

## Get luck from the battler
func get_luck() -> int:
	var base_val = float(stats.luck.get_value())
	var final_val = trait_aggregator.get_stat_modified(Stat.ID.LUCK, base_val)
	return int(final_val)

# -- Other stats
## Get the hp regeneration rate from the battler
func get_hp_regen() -> int:
	var base_val = float(stats.hp_regen.get_value())
	var final_val = trait_aggregator.get_stat_modified(Stat.ID.HP_REGEN, base_val)
	return int(final_val)

## Get the mp regeneration rate from the battler
func get_mp_regen() -> int:
	var base_val = float(stats.mp_regen.get_value())
	var final_val = trait_aggregator.get_stat_modified(Stat.ID.MP_REGEN, base_val)
	return int(final_val)

## Get the critical chance rate from the battler
func get_critical() -> int:
	var base_val = float(stats.critical.get_value())
	var final_val = trait_aggregator.get_stat_modified(Stat.ID.CRITICAL, base_val)
	return int(final_val)

## Get the critical dodge chance rate from the battler
func get_critical_dodge() -> int:
	var base_val = float(stats.critical_dodge.get_value())
	var final_val = trait_aggregator.get_stat_modified(Stat.ID.CRITICAL_DODGE, base_val)
	return int(final_val)

## Get the magical dodge chance rate from the battler
func get_effect_dodge() -> int:
	var base_val = float(stats.effect_dodge.get_value())
	var final_val = trait_aggregator.get_stat_modified(Stat.ID.EFFECT_DODGE, base_val)
	return int(final_val)

## Get the reflection (skill) chance rate from the battler
func get_reflection() -> int:
	var base_val = float(stats.reflection.get_value())
	var final_val = trait_aggregator.get_stat_modified(Stat.ID.REFLECTION, base_val)
	return int(final_val)

## Get the counter-attack (attack) chance rate from the battler
func get_counter_attack() -> int:
	var base_val = float(stats.counter_attack.get_value())
	var final_val = trait_aggregator.get_stat_modified(Stat.ID.COUNTER_ATTACK, base_val)
	return int(final_val)
