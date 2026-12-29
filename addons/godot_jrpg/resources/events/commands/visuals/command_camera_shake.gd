## Shakes the camera, like with a blow or an earthquake.
class_name CommandCameraShake extends Command

const EDITOR_MENU := "Camera/Shake the camera"
const EDITOR_TEXT := "Shake the camera for {duration} s"

## In metres.
@export var intensity: float = 0.15
@export var duration: float = 0.5

func execute(_context: CommandContext) -> void:
	var camera := (Engine.get_main_loop() as SceneTree).root.get_camera_3d()
	if camera == null:
		push_warning("[CommandCameraShake] There is no 3D camera.")
		return
	var tween := camera.create_tween()
	tween.tween_method(func(time: float):
		var strength := intensity * (1.0 - time / duration)
		camera.h_offset = sin(time * 61.0) * strength
		camera.v_offset = sin(time * 73.0) * strength, 0.0, duration, duration)
	await tween.finished
