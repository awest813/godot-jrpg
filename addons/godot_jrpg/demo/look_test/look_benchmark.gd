## Measures every preset at 1280x720 with the load of a big battle, and writes the results to a file.
##
## With "--all-renderers", it then starts the project again with the next renderer.
class_name LookBenchmark extends Node

const REPORT_PATH: String = "user://look_benchmark.txt"
const RENDERERS: PackedStringArray = ["gl_compatibility", "mobile", "forward_plus"]
const SIZE: Vector2i = Vector2i(1280, 720)
## The target on the Low preset: 30 fps.
const TARGET_MS: float = 1000.0 / 30.0
## A battle with 4 party members and 4 enemies. One is the player.
const EXTRA_CHARACTERS: int = 7
const EXTRA_TORCHES: int = 4
const WARM_UP_SECONDS: float = 3.0

# Set by the scene that starts the benchmark. This script must not refer to LookTest: Godot never frees
# scripts that refer to each other.
var presets: Array[GraphicsPreset]
var quality: GraphicsQuality
var camera: PhantomCamera3D
var player: FieldPlayer3D
var info: Label

var room: Node
var seconds: float = 10.0
var lines: PackedStringArray = []
var preset_index: int = -1
var elapsed: float = 0.0
var last_usec: int = 0
var frame_times: PackedFloat32Array = []
var cpu_times: PackedFloat32Array = []
var gpu_times: PackedFloat32Array = []

func _ready() -> void:
	room = get_parent()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(SIZE)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--seconds="):
			seconds = maxf(argument.get_slice("=", 1).to_float(), 1.0)
	add_load()
	write_header()
	start_next_preset()

## Adds what a big battle would have: more animated characters, fires and lights.
func add_load() -> void:
	for i in EXTRA_CHARACTERS:
		var character: Node3D = player.model.duplicate()
		var angle := TAU * i / EXTRA_CHARACTERS
		character.position = Vector3(sin(angle) * 2.8, 0.0, 2.0 + cos(angle) * 2.8)
		character.rotation.y = angle + PI
		room.add_child(character)
		var shadow := BlobShadow3D.new()
		character.add_child(shadow)
		var animation: AnimationPlayer = character.find_child("AnimationPlayer", true, false)
		animation.play(["run", "victory", "walk", "idle", "defend"][i % 5])
	for i in EXTRA_TORCHES:
		var torch: Node3D = load("res://addons/godot_jrpg/nodes/vfx/torch/torch.tscn").instantiate()
		torch.position = Vector3(-4.5 + i * 3.0, 1.0, 4.8)
		room.add_child(torch)
		torch.owner = room

func write_header() -> void:
	lines.append("=== %s | %s | %s" % [get_renderer_name(), RenderingServer.get_video_adapter_name(),
		RenderingServer.get_video_adapter_api_version()])
	lines.append("%s | %s | Godot %s | debug build: %s" % [OS.get_name(), OS.get_processor_name(),
		Engine.get_version_info().string, OS.is_debug_build()])

func start_next_preset() -> void:
	preset_index += 1
	if preset_index >= presets.size():
		finish()
		return
	quality.preset = presets[preset_index]
	elapsed = 0.0
	last_usec = 0
	frame_times.clear()
	cpu_times.clear()
	gpu_times.clear()

func _process(delta: float) -> void:
	if preset_index >= presets.size():
		return
	# The camera goes around, so the result doesn't depend on one view.
	var angles := camera.get_third_person_rotation()
	angles.y = TAU * maxf(elapsed - WARM_UP_SECONDS, 0.0) / seconds
	camera.set_third_person_rotation(angles)
	info.text = "Measuring %s on %s..." % [quality.preset.display_name, get_renderer_name()]

	elapsed += delta
	var now := Time.get_ticks_usec()
	if elapsed > WARM_UP_SECONDS and last_usec > 0:
		var viewport := get_viewport().get_viewport_rid()
		frame_times.append((now - last_usec) / 1000.0)
		cpu_times.append(RenderingServer.viewport_get_measured_render_time_cpu(viewport))
		gpu_times.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
	last_usec = now
	if elapsed > WARM_UP_SECONDS + seconds:
		write_result()
		start_next_preset()

func write_result() -> void:
	var preset := quality.preset
	var average := get_average(frame_times)
	var slow := get_percentile(frame_times, 0.99)
	var viewport := get_viewport()
	var line := "%-7s 3D %4d lines | frame %6.2f ms (%5.1f fps), slowest 1%% %6.2f ms | render CPU %5.2f ms, GPU %6.2f ms | %d draws, %d triangles" % [
		preset.display_name, roundi(viewport.size.y * viewport.scaling_3d_scale), average, 1000.0 / average, slow,
		get_average(cpu_times), get_average(gpu_times),
		viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)]
	if preset_index == 0:
		line += " | " + ("MEETS 30 fps" if slow <= TARGET_MS else "MISSES 30 fps")
	if viewport.size != SIZE:
		line += " | window is %s" % viewport.size
	lines.append(line)

func finish() -> void:
	var arguments := OS.get_cmdline_user_args()
	var method := RENDERERS.find(RenderingServer.get_current_rendering_method())
	var run_all := "--all-renderers" in arguments
	# The first run replaces the old report.
	var file: FileAccess = null
	if run_all and method > 0:
		file = FileAccess.open(REPORT_PATH, FileAccess.READ_WRITE)
	if file:
		file.seek_end()
	else:
		file = FileAccess.open(REPORT_PATH, FileAccess.WRITE)
	file.store_string("\n".join(lines) + "\n\n")
	file.close()
	print("\n".join(lines))
	print("Report: ", ProjectSettings.globalize_path(REPORT_PATH))

	if run_all and method + 1 < RENDERERS.size():
		OS.create_process(OS.get_executable_path(), ["--path", ProjectSettings.globalize_path("res://"),
			"--rendering-method", RENDERERS[method + 1], "--scene", room.scene_file_path, "--"] + Array(arguments))
		get_tree().quit()
	elif "--quit" in arguments:
		get_tree().quit()
	else:
		info.text = "Report: %s\n%s" % [ProjectSettings.globalize_path(REPORT_PATH), "\n".join(lines)]

static func get_average(values: PackedFloat32Array) -> float:
	var sum := 0.0
	for value in values:
		sum += value
	return sum / maxi(values.size(), 1)

static func get_percentile(values: PackedFloat32Array, part: float) -> float:
	if values.is_empty():
		return 0.0
	var sorted := values.duplicate()
	sorted.sort()
	return sorted[mini(int(sorted.size() * part), sorted.size() - 1)]

static func get_renderer_name() -> String:
	match RenderingServer.get_current_rendering_method():
		"forward_plus": return "Forward+"
		"mobile": return "Mobile"
	return "Compatibility"
