## Applies a [GraphicsPreset] to the 3D scene it is in, and undoes it when the scene closes.
class_name GraphicsQuality extends Node

@export var preset: GraphicsPreset: set = set_preset
@export var world_environment: WorldEnvironment
@export var sun: DirectionalLight3D

var viewport: Viewport
var original_scale: float
var original_antialiasing: Viewport.MSAA

func _enter_tree() -> void:
	viewport = get_viewport()
	original_scale = viewport.scaling_3d_scale
	original_antialiasing = viewport.msaa_3d
	viewport.size_changed.connect(_on_viewport_size_changed)
	if is_node_ready():
		apply()

func _ready() -> void:
	apply()

func _exit_tree() -> void:
	viewport.size_changed.disconnect(_on_viewport_size_changed)
	viewport.scaling_3d_scale = original_scale
	viewport.msaa_3d = original_antialiasing

func set_preset(value: GraphicsPreset) -> void:
	preset = value
	if is_node_ready():
		apply()

func apply() -> void:
	if preset == null:
		return
	update_scale()
	viewport.msaa_3d = preset.antialiasing
	if sun:
		sun.shadow_enabled = preset.sun_shadows
	if world_environment:
		world_environment.environment.glow_enabled = preset.bloom
	for node in owner.find_children("*", "GPUParticles3D", true, false):
		node.amount_ratio = preset.particles

func update_scale() -> void:
	if preset:
		viewport.scaling_3d_scale = preset.get_scale(get_window_height())

## The lines that the 3D image is shown with. With the "canvas_items" stretch mode, this is not the
## size of the visible rectangle.
func get_window_height() -> int:
	return viewport.size.y

func _on_viewport_size_changed() -> void:
	update_scale()
