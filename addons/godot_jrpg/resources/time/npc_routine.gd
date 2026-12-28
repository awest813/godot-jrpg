## Where an [NPC3D] is from an hour until the next routine starts, and what they do there.
class_name NPCRoutine extends Resource

@export_range(0, 23) var from_hour: int = 8
## The names of the markers to walk through, in order. The last one is the place, and they look where it looks (-Z).
## Empty is where the person stands in the map.
@export var way: Array[String] = []
## They go through a door in the last marker, and nobody sees them until the next routine.
@export var is_inside: bool = false
@export var movement: NPC3D.Movement = NPC3D.Movement.STILL
