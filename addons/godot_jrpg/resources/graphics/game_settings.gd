## What the player chose in the settings. It is kept in a file, apart from the saves.
class_name GameSettings extends RefCounted

const PATH := "user://settings.cfg"
const PRESETS: Array[GraphicsPreset] = [
	preload("res://addons/godot_jrpg/resources/graphics/low.tres"),
	preload("res://addons/godot_jrpg/resources/graphics/medium.tres"),
	preload("res://addons/godot_jrpg/resources/graphics/high.tres"),
]
const DEFAULT_GRAPHICS := 1
## The seconds that each letter takes.
const TEXT_SPEEDS: Array[float] = [0.035, 0.018, 0.008, 0.0]
const TEXT_SPEED_NAMES: Array[String] = ["Slow", "Normal", "Fast", "At once"]
## How many times faster the battles are.
const BATTLE_SPEEDS: Array[float] = [1.0, 1.5, 2.2]
const BATTLE_SPEED_NAMES: Array[String] = ["Normal", "Fast", "Very fast"]
## In the order of [enum CornerMap.Mode].
const CORNER_MAP_NAMES: Array[String] = ["Off", "North is up", "Turns with you"]
## What is kept in the file apart from the graphics and the volumes, by section.
const OPTIONS: Dictionary[String, Array] = {
	"camera": ["camera_speed", "camera_invert_x", "camera_invert_y", "camera_auto_center"],
	"text": ["text_speed", "auto_text"],
	"battle": ["battle_speed"],
	"map": ["corner_map"],
	"windows": ["window_color"],
}

static var graphics: int = DEFAULT_GRAPHICS
static var volumes: Dictionary[String, float] = {"Music": 1.0, "SFX": 1.0}
## 1 is the normal speed.
static var camera_speed: float = 1.0
static var camera_invert_x: bool = false
static var camera_invert_y: bool = false
## The camera swings behind the player.
static var camera_auto_center: bool = true
## The place in [constant TEXT_SPEEDS].
static var text_speed: int = 1
## The dialogues go on alone.
static var auto_text: bool = false
## The place in [constant BATTLE_SPEEDS].
static var battle_speed: int = 0
## One of [enum CornerMap.Mode].
static var corner_map: int = 1
## The place in [constant WindowColors.NAMES].
static var window_color: int = 0
static var is_loaded: bool = false

static func get_graphics_preset() -> GraphicsPreset:
	load_file()
	return PRESETS[clampi(graphics, 0, PRESETS.size() - 1)]

static func load_file() -> void:
	if is_loaded:
		return
	is_loaded = true
	var file := ConfigFile.new()
	if file.load(PATH) != OK:
		return
	graphics = file.get_value("graphics", "preset", DEFAULT_GRAPHICS)
	var script: Script = GameSettings
	for section in OPTIONS:
		for option: String in OPTIONS[section]:
			var value: Variant = file.get_value(section, option, script.get(option))
			if typeof(value) == typeof(script.get(option)):
				script.set(option, value)
	camera_speed = clampf(camera_speed, 0.2, 3.0)
	window_color = clampi(window_color, 0, WindowColors.NAMES.size() - 1)
	WindowColors.apply(window_color)
	corner_map = clampi(corner_map, 0, CORNER_MAP_NAMES.size() - 1)
	for bus in volumes:
		set_volume(bus, file.get_value("audio", bus, 1.0))

static func save_file() -> void:
	var file := ConfigFile.new()
	file.set_value("graphics", "preset", graphics)
	var script: Script = GameSettings
	for section in OPTIONS:
		for option: String in OPTIONS[section]:
			file.set_value(section, option, script.get(option))
	for bus in volumes:
		file.set_value("audio", bus, volumes[bus])
	var error := file.save(PATH)
	if error != OK:
		push_error("[GameSettings] Can't write %s: %s" % [PATH, error_string(error)])

static func get_text_speed() -> float:
	load_file()
	return TEXT_SPEEDS[clampi(text_speed, 0, TEXT_SPEEDS.size() - 1)]

static func get_battle_speed() -> float:
	load_file()
	return BATTLE_SPEEDS[clampi(battle_speed, 0, BATTLE_SPEEDS.size() - 1)]

## From 0 to 1.
static func set_volume(bus: String, volume: float) -> void:
	volumes[bus] = volume
	var index := AudioServer.get_bus_index(bus)
	if index >= 0:
		AudioServer.set_bus_volume_linear(index, volume)
