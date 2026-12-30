extends TestCase

var file_before: PackedByteArray

func before_each() -> void:
	file_before = FileAccess.get_file_as_bytes(GameSettings.PATH) if FileAccess.file_exists(GameSettings.PATH) else PackedByteArray()

## Leaves the settings of whoever runs the tests as they were.
func after_each() -> void:
	if file_before:
		FileAccess.open(GameSettings.PATH, FileAccess.WRITE).store_buffer(file_before)
	else:
		DirAccess.remove_absolute(GameSettings.PATH)
	reload()

func reload() -> void:
	GameSettings.graphics = GameSettings.DEFAULT_GRAPHICS
	GameSettings.camera_speed = 1.0
	GameSettings.camera_invert_y = false
	GameSettings.text_speed = 1
	GameSettings.corner_map = 1
	for bus in GameSettings.volumes:
		GameSettings.set_volume(bus, 1.0)
	GameSettings.is_loaded = false
	GameSettings.load_file()

func test_settings_are_kept() -> void:
	reload()
	GameSettings.graphics = 0
	GameSettings.set_volume("SFX", 0.5)
	GameSettings.camera_speed = 1.6
	GameSettings.camera_invert_y = true
	GameSettings.text_speed = 3
	GameSettings.corner_map = 2
	GameSettings.save_file()
	reload()
	check_near(GameSettings.camera_speed, 1.6, "camera speed", 0.001)
	check(GameSettings.camera_invert_y, "inverted camera")
	check_eq(GameSettings.get_text_speed(), 0.0, "text at once")
	check_eq(GameSettings.graphics, 0, "graphics")
	check_eq(GameSettings.corner_map, 2, "corner map")
	check_eq(GameSettings.get_graphics_preset(), GameSettings.PRESETS[0], "preset")
	check_near(GameSettings.volumes["SFX"], 0.5, "volume", 0.001)
	check_near(AudioServer.get_bus_volume_linear(AudioServer.get_bus_index("SFX")), 0.5, "volume of the bus", 0.001)

func test_a_broken_file_is_ignored() -> void:
	FileAccess.open(GameSettings.PATH, FileAccess.WRITE).store_string("[graphics]\npreset=99\n[map]\ncorner_map=7\n")
	reload()
	check_eq(GameSettings.get_graphics_preset(), GameSettings.PRESETS[-1], "a preset that does not exist")
	check_eq(GameSettings.corner_map, 2, "a corner map that does not exist")
