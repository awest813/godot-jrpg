## Starts the random battles of a map while the player walks. The map makes it.
##
## The danger grows with each metre, up to a goal that is different each time, so two battles never come one
## right after the other, and a long walk is never quiet.
class_name RandomEncounters extends Node

var map: Map3D
var rng := RandomNumberGenerator.new()
## 1 is the average walk of the table.
var danger: float = 0.0
var goal: float = 1.0
## What the battles run in. It isn't on the map.
var event: MapEvent3D

func _init(_map: Map3D) -> void:
	map = _map
	name = "RandomEncounters"
	reset()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(event):
		event.free()

func reset() -> void:
	danger = 0.0
	goal = rng.randf_range(EncounterTable.SHORTEST, 2.0 - EncounterTable.SHORTEST)

## The battles of where the player is, or null.
func get_table() -> EncounterTable:
	var best: EncounterZone3D = null
	for zone: EncounterZone3D in get_tree().get_nodes_in_group("encounter_zone"):
		if map.is_ancestor_of(zone) and zone.overlaps_body(map.player) and (best == null or zone.priority > best.priority):
			best = zone
	return best.encounters if best else map.encounters

## The same for a place where the player isn't.
func get_table_at(point: Vector3) -> EncounterTable:
	var best: EncounterZone3D = null
	for zone: EncounterZone3D in get_tree().get_nodes_in_group("encounter_zone"):
		if map.is_ancestor_of(zone) and (best == null or zone.priority > best.priority) and zone.has_point(point):
			best = zone
	return best.encounters if best else map.encounters

func _on_player_walked(distance: float) -> void:
	var table := get_table()
	if table == null or table.is_visible or table.get_possible().is_empty():
		return
	danger += distance / table.average_distance * GameManager.party.get_encounter_rate() * map.player.riding.get_encounter_rate()
	if danger >= goal:
		reset()
		start(table)

func start(table: EncounterTable) -> void:
	var command := CommandStartBattle.create(table.pick(rng), table.pick_opening(rng))
	if is_instance_valid(event):
		event.free()
	event = MapEvent3D.new()
	event.keeps_mount = true
	event.commands = CommandList.new().add_command(command)
	EventRunner.run_event(event)
