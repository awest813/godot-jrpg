## People who only watch. Its children are [CharacterVisual3D]s, and each one makes a gesture from time to time.
class_name Crowd3D extends Node3D

## What a model doesn't have is skipped.
@export var gestures: Array[StringName] = [&"victory"]
## Between two gestures of the same one, in seconds, more or less.
@export_range(0.5, 60.0) var pause: float = 5.0

var waits: Dictionary[CharacterVisual3D, float] = {}

func _ready() -> void:
	for child in get_children():
		if child is CharacterVisual3D:
			waits[child as CharacterVisual3D] = randf() * pause

func _process(delta: float) -> void:
	for visual in waits:
		waits[visual] -= delta
		if waits[visual] <= 0.0:
			var gesture: StringName = gestures.pick_random() if gestures else &""
			waits[visual] = visual.play_once(gesture) + pause * randf_range(0.5, 1.5)
