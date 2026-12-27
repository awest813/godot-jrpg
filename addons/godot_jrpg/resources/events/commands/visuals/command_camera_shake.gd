class_name CommandCameraShake extends Command

@export var intensity: float = 5.0
@export var duration: float = 0.5

func execute(_context: CommandContext) -> void:
	var camera = Engine.get_main_loop().root.get_viewport().get_camera_2d()
	if camera and camera.has_method("shake"):
		camera.shake(intensity, duration)
	else:
		push_warning("[CommandCameraShake] The current camera has no shake() method.")
