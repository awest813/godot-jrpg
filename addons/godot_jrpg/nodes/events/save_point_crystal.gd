extends MeshInstance3D

var time: float = 0.0

@onready var height: float = position.y

func _process(delta: float) -> void:
	time += delta
	rotation.y = time * 0.9
	position.y = height + sin(time * 1.6) * 0.08
