## What the player chose in the settings. It is kept in a file, apart from the saves.
class_name GameSettings extends RefCounted

const PATH := "user://settings.cfg"
const PRESETS: Array[GraphicsPreset] = [
	preload("res://addons/godot_jrpg/resources/graphics/low.tres"),
	preload("res://addons/godot_jrpg/resources/graphics/medium.tres"),
	preload("res://addons/godot_jrpg/resources/graphics/high.tres"),
]
const DEFAULT_GRAPHICS := 1

static var graphics: int = DEFAULT_GRAPHICS
static var volumes: Dictionary[String, float] = {"Music": 1.0, "SFX": 1.0}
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
	for bus in volumes:
		set_volume(bus, file.get_value("audio", bus, 1.0))

static func save_file() -> void:
	var file := ConfigFile.new()
	file.set_value("graphics", "preset", graphics)
	for bus in volumes:
		file.set_value("audio", bus, volumes[bus])
	var error := file.save(PATH)
	if error != OK:
		push_error("[GameSettings] Can't write %s: %s" % [PATH, error_string(error)])

## From 0 to 1.
static func set_volume(bus: String, volume: float) -> void:
	volumes[bus] = volume
	var index := AudioServer.get_bus_index(bus)
	if index >= 0:
		AudioServer.set_bus_volume_linear(index, volume)
