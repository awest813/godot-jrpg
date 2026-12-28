## A sound, with how it is played.
class_name SFX extends Resource

@export var stream: AudioStream
@export_range(-80.0, 6.0) var volume_db: float = 0.0
@export_range(0.01, 4.0) var pitch_scale: float = 1.0
## Each time it is this much higher or lower, so steps and blows don't sound like a machine.
@export_range(0.0, 0.5, 0.01) var pitch_variation: float = 0.0

var bus: StringName = &"SFX"

func get_pitch() -> float:
	return pitch_scale * (1.0 + randf_range(-pitch_variation, pitch_variation))
