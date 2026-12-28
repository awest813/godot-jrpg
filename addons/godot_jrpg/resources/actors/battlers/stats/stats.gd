## This class holds all stats for a battler. 
##
## You can simply use the resource already created in resources/actors/battlers/stats/stats.tres to 
## quickly set all stats for a battler, but remember to duplicate the resource, otherwise it will be 
## shared by two or more battlers, which is not the expected behaviour. You can create new stats and
## place them here, but you will have to implement the logic for it in the game. You can also remove
## a stat, but this can break the system - if you know what you're doing, go ahead.
class_name Stats extends Resource

@export_group("Main Stats")
## The stat used for HP.
@export var hp: Stat
## The stat used for MP.
@export var mp: Stat
## The stat used for Attack.
@export var attack: Stat
## The stat used for Defense.
@export var defense: Stat
## The stat used for Intelligence.
@export var intelligence: Stat
## The stat used for Speed.
@export var speed: Stat
## The stat used for Accuracy.
@export var accuracy: Stat
## The stat used for Evasion.
@export var evasion: Stat
## The stat used for Luck.
@export var luck: Stat

@export_group("Other Stats")
## The part of the maximum HP that the battler gets back in each of its turns, as a percentage. It loses them when it is negative.
@export var hp_regen: Stat
## Like [member hp_regen], for the MP.
@export var mp_regen: Stat
## The critical chance rate. This stat is a percentage. Values greater than 100 will be considered 100.
@export var critical: Stat
## The critical dodge chance rate. This stat is a percentage. Values greater than 100 will be considered 100.
@export var critical_dodge: Stat
## The magical dodge chance rate. This stat is a percentage. Values greater than 100 will be considered 100.
@export var effect_dodge: Stat
## The chance to send a skill of the other side back to its user. This stat is a percentage. Values greater than 100 will be considered 100.
@export var reflection: Stat
## The chance to strike back at who attacks, if they come near. This stat is a percentage. Values greater than 100 will be considered 100.
@export var counter_attack: Stat

## Internal cache for searches by name.
var stat_map: Dictionary = {}

## Returns the stat with this name. Both &"attack" and &"Attack" are accepted, and also &"HP Regen".
func get_stat_by_name(stat_name: StringName) -> Stat:
	if stat_map.is_empty():
		initialize_stat_map()
	return stat_map.get(StringName(stat_name.to_lower().replace(" ", "_").replace("-", "_")))

## Returns a copy whose stats can change, including what changed in this one during the game.
func create_draft() -> Stats:
	var draft := Stats.new()
	for stat_name: StringName in get_stat_names():
		var stat: Stat = stat_map[stat_name]
		if stat:
			var copy: Stat = stat.duplicate()
			copy.copy_changes(stat)
			draft.set(stat_name, copy)
	return draft

func get_stat_names() -> Array:
	if stat_map.is_empty():
		initialize_stat_map()
	return stat_map.keys()

## Maps the names of the stats to them.
func initialize_stat_map() -> void:
	stat_map = {
		## Main stats
		&"hp": hp,
		&"mp": mp,
		&"attack": attack,
		&"defense": defense,
		&"intelligence": intelligence,
		&"speed": speed,
		&"accuracy": accuracy,
		&"evasion": evasion,
		&"luck": luck,
		# Other stats
		&"hp_regen": hp_regen,
		&"mp_regen": mp_regen,
		&"critical": critical,
		&"critical_dodge": critical_dodge,
		&"effect_dodge": effect_dodge,
		&"reflection": reflection,
		&"counter_attack": counter_attack,
	}

## Returns all stats.
func get_all_stats() -> Array[Stat]:
	if stat_map.is_empty():
		initialize_stat_map()
	return stat_map.values()
