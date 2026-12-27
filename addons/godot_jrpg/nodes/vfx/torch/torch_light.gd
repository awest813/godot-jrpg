## A light that flickers like fire.
class_name TorchLight extends OmniLight3D

@export_range(0.0, 1.0, 0.01) var flicker: float = 0.18
@export var flicker_speed: float = 7.0

@onready var steady_energy: float = light_energy

var time: float = 0.0

func _ready() -> void:
	# Torches in different places don't flicker together.
	time = global_position.x * 13.0 + global_position.z * 7.0

func _process(delta: float) -> void:
	time += delta * flicker_speed
	var wave := sin(time) * 0.5 + sin(time * 2.3 + 1.0) * 0.3 + sin(time * 5.1 + 2.0) * 0.2
	light_energy = steady_energy * (1.0 + wave * flicker)
