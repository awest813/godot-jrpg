## A room to judge the PS2 look and measure what it costs. See the README in this folder.
class_name LookTest extends Node3D

@export var presets: Array[GraphicsPreset]

@onready var quality: GraphicsQuality = $GraphicsQuality
@onready var crystal: MeshInstance3D = $Crystal/Mesh
## Phantom Camera moves this node below a spring arm when the scene starts, so it has no fixed path.
@onready var camera: PhantomCamera3D = $FollowCamera.camera
@onready var info: Label = %Info

var benchmark: LookBenchmark

func _ready() -> void:
	if "--benchmark" in OS.get_cmdline_user_args():
		start_benchmark()

func _process(delta: float) -> void:
	crystal.rotate_y(delta * 0.8)
	if benchmark:
		return
	info.text = "%s  |  %s  |  %d fps\n1 Low   2 Medium   3 High   B Benchmark\nMove: WASD or left stick   Camera: Q/E or right stick   Walk: Shift" % [
		quality.preset.display_name, get_renderer_name(), Engine.get_frames_per_second()]

func _unhandled_key_input(event: InputEvent) -> void:
	if benchmark or not event.is_pressed() or event.is_echo():
		return
	match (event as InputEventKey).keycode:
		KEY_1, KEY_2, KEY_3:
			quality.preset = presets[event.keycode - KEY_1]
		KEY_B:
			start_benchmark()

func start_benchmark() -> void:
	benchmark = LookBenchmark.new()
	benchmark.room = self
	add_child(benchmark)

static func get_renderer_name() -> String:
	match RenderingServer.get_current_rendering_method():
		"forward_plus": return "Forward+"
		"mobile": return "Mobile"
	return "Compatibility"
