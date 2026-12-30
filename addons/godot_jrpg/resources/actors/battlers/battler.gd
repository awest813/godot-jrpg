## Generic class that describes data, like stats and controller, for a battler. 
## It's like a battler character sheet with logic.
class_name Battler extends Actor

## This only exists because Godot has a bug with global names.
const TraitAggregatorScript = preload("uid://jpeqi1pb7q3t")

## What a strong move needs. See [member Skill.is_strong].
const MAX_CHARGE := 100

## The picture used in battles and menus. An enemy without one shows the first letter of its name.
@export var face: Texture2D
## The battler stats.
@export var stats: Stats
## The battler current status.
@export var status: Array[Status]
## The controller used by battler. A human ([PlayerManualController]) or a [Brain]. Learn more in [BattlerController].
@export var controller: BattlerController
## The battler current HP. A battler starts with all of it: see [method fill_up]. It emits a signal on changing.
@export_storage var current_hp: int:
	set(val):
		current_hp = clamp(val, 0, get_max_hp()) if stats else val
		if hp_changed.get_connections().size() > 0:
			hp_changed.emit(current_hp)
## The battler current MP. It emits a signal on changing.
@export_storage var current_mp: int:
	set(val):
		current_mp = clamp(val, 0, get_max_mp()) if stats else val
		if mp_changed.get_connections().size() > 0:
			mp_changed.emit(current_mp)
## How near its strong moves are, up to [constant MAX_CHARGE]. It stays between battles.
@export_storage var charge: int = 0:
	set(val):
		charge = clampi(val, 0, MAX_CHARGE)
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
## How many times it focused for its next move. It ends with the battle.
var focus: int = 0
## The path of the resource this battler was copied from. See [method create_runtime_copy].
var definition_path: String = ""
## Traits from outside: a [Bond], or the [Difficulty]. Call [method refresh_traits] after changing them.
var added_traits: Array[TraitList] = []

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
	# With what the levels added, which is not a property of the file.
	copy.stats = stats.create_draft()
	copy.skills = skills.duplicate()
	if grimoire:
		copy.grimoire = grimoire.create_runtime_copy()
	copy.status = []
	copy.added_traits = added_traits.duplicate()
	for s in status:
		if s != null:
			copy.status.append(s.create_runtime_copy())
	copy.refresh_traits()
	copy.copy_condition(self)
	return copy

## Its HP and MP. They go after everything that changes their limits.
func copy_condition(other: Battler) -> void:
	current_hp = other.current_hp
	current_mp = other.current_mp

## Starts with all its HP and MP, unless it starts dead.
func fill_up() -> void:
	if not is_alive():
		return
	current_hp = get_max_hp()
	current_mp = get_max_mp()

## Collects the traits again and keeps HP and MP inside their new limits. Call it after any change in
## equipment, status or level.
func refresh_traits() -> void:
	trait_aggregator.refresh()
	if current_hp > get_max_hp():
		current_hp = get_max_hp()
	if current_mp > get_max_mp():
		current_mp = get_max_mp()

## Adds a status to battler and returns the added copy. A status that was already there starts over.
## [param rng] decides how long it lasts, when that is random. Returns null if a [TraitStatusCancel] stops it.
func add_status(_status: Status, rng: RandomNumberGenerator = null) -> Status:
	if is_immune_to(_status):
		return null
	var added := _status.create_runtime_copy()
	added.roll_duration(rng)
	put_status(added)
	return added

func is_immune_to(_status: Status) -> bool:
	return trait_aggregator.is_status_canceled(_status)

func put_status(new_status: Status) -> void:
	for i in range(status.size() - 1, -1, -1):
		if status[i].name == new_status.name:
			status.remove_at(i)
	status.append(new_status)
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

## Starts the battler's turn and returns the status that ended with it. What it already has will count
## this turn when it ends. What it receives during the turn starts counting in the next one.
func begin_turn() -> Array[Status]:
	for s in status:
		s.is_counting = true
	for stat in stats.get_all_stats():
		if stat:
			for mod in stat.modifiers:
				mod.is_counting = true
	return count_status(Status.CountdownMoment.TURN_START)

## Ends the battler's turn and returns the status that ended with it. Stat modifiers are counted here.
func end_turn() -> Array[Status]:
	for stat in stats.get_all_stats():
		if stat and not stat.modifiers.is_empty():
			stat.update_modifiers()
	var ended := count_status(Status.CountdownMoment.TURN_END)
	refresh_traits()
	return ended

func count_status(moment: Status.CountdownMoment) -> Array[Status]:
	var ended: Array[Status] = []
	for s in status:
		if s.is_counting and s.countdown_moment == moment and s.count_turn():
			ended.append(s)
	for s in ended:
		remove_status(s)
	return ended

## Counts what it walked on the map, for the status that end that way.
func walk(steps: int) -> void:
	for s: Status in status.duplicate():
		if s.is_ended_by_steps:
			s.steps_left -= steps
			if s.steps_left <= 0:
				remove_status(s)

## The first status that takes its HP in each turn, or null.
func find_harmful_status() -> Status:
	for s in status:
		if s.traits and s.traits.entries.any(func(_trait: Trait):
				return _trait is TraitStat and _trait.stat and _trait.stat.id == Stat.ID.HP_REGEN and _trait.sum < 0):
			return s
	return null

## Whether something in the battler will end after some turns.
func has_temporary_changes() -> bool:
	return status.any(func(s: Status): return s.turns_left > 0) \
			or stats.get_all_stats().any(func(stat: Stat): return stat and stat.modifiers.any(func(mod: StatModifier): return mod.duration > 0))

## Removes everything that only exists in battle.
func end_battle() -> void:
	focus = 0
	status = status.filter(func(s: Status): return not s.is_battle_only)
	remove_temporary_modifiers()

## Returns a copy to try changes in its status and stats without touching the battler.
func create_draft() -> Battler:
	# Much lighter than create_runtime_copy(), because this runs every time the player moves the cursor.
	# What a preview never changes, like the equipment, is shared.
	var draft: Battler = duplicate()
	draft.stats = stats.create_draft()
	draft.status = []
	draft.added_traits = added_traits
	for s in status:
		draft.status.append(s.create_runtime_copy())
	draft.refresh_traits()
	return draft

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

## Gets up with 1 HP, if it was dead.
func recover() -> void:
	if not is_alive():
		status = status.filter(func(s: Status): return not s.is_dead_state)
		refresh_traits()
		current_hp = maxi(current_hp, 1)

## Checks if battler is stunned.
func is_stunned() -> bool:
	return status.any(func(s: Status): return s.action_restriction == s.ACTION_RESTRICTIONS.CANT_ACT)

## Returns the kind of attack that the battler can't avoid, or NOTHING when it is in control.
func get_attack_restriction() -> Status.ACTION_RESTRICTIONS:
	for s in status:
		if s.action_restriction not in [Status.ACTION_RESTRICTIONS.NOTHING, Status.ACTION_RESTRICTIONS.CANT_ACT]:
			return s.action_restriction
	return Status.ACTION_RESTRICTIONS.NOTHING

## Every skill the battler can use: the ones it knows and the ones that a trait gives, without the ones that
## a trait forbids.
func get_skills() -> Array[Skill]:
	var known := get_known_skills()
	var forbidden: Array[Skill] = []
	for _trait in trait_aggregator.all_traits.entries:
		if _trait is TraitCanUseSkill:
			known.append(_trait.skill)
		elif _trait is TraitCanNotUseSkill:
			forbidden.append(_trait.skill)
	var result: Array[Skill] = []
	for skill in known:
		if skill and not result.has(skill) and not forbidden.has(skill):
			result.append(skill)
	return result

## The ones of its own list and its grimoire. It can have repeated and empty ones.
func get_known_skills() -> Array[Skill]:
	var result: Array[Skill] = skills.duplicate()
	if grimoire:
		result.append_array(grimoire.skills)
	return result

func has_strong_move() -> bool:
	return get_skills().any(func(skill: Skill): return skill.is_strong)

## The elements of its normal attacks: its own and the ones of its traits.
func get_attack_elements() -> Array[Element]:
	var result: Array[Element] = elements.duplicate()
	for element in trait_aggregator.get_attack_elements():
		if not result.has(element):
			result.append(element)
	return result

## Makes the battler take damage
func take_damage(damage: int) -> void:
	current_hp -= damage

## Kills the battler. [param how] is another dead state, if it has one of its own.
func die(how: Status = null) -> void:
	focus = 0
	status.clear()
	status.append(how if how else dead_status)
	refresh_traits()

# --- Get stats methods ---
## A stat with everything that changes it. One that the battler doesn't have is 0.
func get_final_stat(stat: Stat, id: Stat.ID) -> int:
	return trait_aggregator.get_stat_modified(id, stat.get_value() if stat else 0)

# -- Main stats --
func get_max_hp() -> int:
	return get_final_stat(stats.hp, Stat.ID.HP)

func get_max_mp() -> int:
	return get_final_stat(stats.mp, Stat.ID.MP)

func get_attack() -> int:
	return get_final_stat(stats.attack, Stat.ID.ATTACK)

func get_defense() -> int:
	return get_final_stat(stats.defense, Stat.ID.DEFENSE)

func get_intelligence() -> int:
	return get_final_stat(stats.intelligence, Stat.ID.INTELLIGENCE)

func get_speed() -> int:
	return get_final_stat(stats.speed, Stat.ID.SPEED)

func get_accuracy() -> int:
	return get_final_stat(stats.accuracy, Stat.ID.ACCURACY)

func get_evasion() -> int:
	return get_final_stat(stats.evasion, Stat.ID.EVASION)

func get_luck() -> int:
	return get_final_stat(stats.luck, Stat.ID.LUCK)

# -- Other stats, all of them percentages --
## The part of its HP that it gets back in each of its turns, or loses when it is negative.
func get_hp_regen() -> int:
	return get_final_stat(stats.hp_regen, Stat.ID.HP_REGEN)

## Like [method get_hp_regen], for its MP.
func get_mp_regen() -> int:
	return get_final_stat(stats.mp_regen, Stat.ID.MP_REGEN)

func get_critical() -> int:
	return get_final_stat(stats.critical, Stat.ID.CRITICAL)

func get_critical_dodge() -> int:
	return get_final_stat(stats.critical_dodge, Stat.ID.CRITICAL_DODGE)

## The chance to avoid the damage of skills and items.
func get_effect_dodge() -> int:
	return get_final_stat(stats.effect_dodge, Stat.ID.EFFECT_DODGE)

## The chance to send a skill of the other side back to its user.
func get_reflection() -> int:
	return get_final_stat(stats.reflection, Stat.ID.REFLECTION)

## The chance to strike back when it is attacked.
func get_counter_attack() -> int:
	return get_final_stat(stats.counter_attack, Stat.ID.COUNTER_ATTACK)
