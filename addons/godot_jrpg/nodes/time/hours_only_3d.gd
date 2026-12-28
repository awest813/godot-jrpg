## What is below it is only there during some hours, like the flame of a street lamp. For people, use
## [member NPC3D.routines], and for other events a [ConditionTime].
class_name HoursOnly3D extends Node3D

@export_range(0, 23) var from_hour: int = 18
## Until this hour starts. It can be tomorrow.
@export_range(0, 23) var to_hour: int = 6

func _ready() -> void:
	GameManager.clock.hour_changed.connect(update)
	GameManager.clock.jumped.connect(update)
	update()

func update() -> void:
	visible = GameManager.clock.is_between(from_hour, to_hour)
	# The sounds and the particles rest too.
	process_mode = Node.PROCESS_MODE_INHERIT if visible else Node.PROCESS_MODE_DISABLED
