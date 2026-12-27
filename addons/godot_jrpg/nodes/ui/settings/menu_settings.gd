class_name MenuSettings extends Control

@onready var graphics_button: Button = %Graphics
@onready var music_slider: HSlider = %Music
@onready var sfx_slider: HSlider = %SFX

func _ready() -> void:
	GameSettings.load_file()
	MenuManager.register_menu(self)
	music_slider.value = GameSettings.volumes["Music"]
	sfx_slider.value = GameSettings.volumes["SFX"]
	graphics_button.pressed.connect(_on_graphics_pressed)
	music_slider.value_changed.connect(_on_volume_changed.bind("Music"))
	sfx_slider.value_changed.connect(_on_volume_changed.bind("SFX"))
	show_graphics()
	graphics_button.grab_focus()

func _exit_tree() -> void:
	GameSettings.save_file()
	MenuManager.unregister_menu(self)

func show_graphics() -> void:
	graphics_button.text = tr(GameSettings.get_graphics_preset().display_name)

func _on_graphics_pressed() -> void:
	GameSettings.graphics = (GameSettings.graphics + 1) % GameSettings.PRESETS.size()
	show_graphics()
	for quality: GraphicsQuality in get_tree().root.find_children("*", "GraphicsQuality", true, false):
		quality.preset = GameSettings.get_graphics_preset()

func _on_volume_changed(value: float, bus: String) -> void:
	GameSettings.set_volume(bus, value)
