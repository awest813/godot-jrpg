## A part of a map with its own random battles, like tall grass. Without a table, it is a safe place.
## Where two of them overlap, the one with the highest [member Area3D.priority] counts.
class_name EncounterZone3D extends Area3D

@export var encounters: EncounterTable

func _ready() -> void:
	add_to_group("encounter_zone")
	collision_layer = 0
	collision_mask = MapEvent3D.CHARACTER_LAYER
