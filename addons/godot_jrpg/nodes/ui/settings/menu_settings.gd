## What the player can change for every game. See [GameSettings].
class_name MenuSettings extends Control

## What each option does, by the name of its node.
const DESCRIPTIONS: Dictionary[String, String] = {
	"Graphics": "Lower is faster, for older computers.",
	"Music": "How loud the music is.",
	"SFX": "How loud everything else is.",
	"TextSpeed": "How fast the letters of a dialogue come.",
	"AutoText": "Dialogues wait a moment and go on without a press.",
	"BattleSpeed": "How fast everybody moves in a battle.",
	"WindowColor": "The colour of the windows, like this one.",
	"CornerMap": "The small map, and which way is up on it.",
	"CameraSpeed": "How fast the camera turns.",
	"InvertX": "The camera turns to the other side.",
	"InvertY": "The camera goes up when you press down.",
	"AutoCenter": "The camera goes behind you while you walk.",
}

@onready var graphics_button: Button = %Graphics
@onready var music_slider: HSlider = %Music
@onready var sfx_slider: HSlider = %SFX
@onready var camera_slider: HSlider = %CameraSpeed
@onready var text_button: Button = %TextSpeed
@onready var battle_button: Button = %BattleSpeed
@onready var map_button: Button = %CornerMap
@onready var window_button: Button = %WindowColor
@onready var description: Label = %Description
## Each switch and its property of [GameSettings].
@onready var switches: Dictionary[CheckButton, String] = {
	%InvertX: "camera_invert_x", %InvertY: "camera_invert_y", %AutoCenter: "camera_auto_center", %AutoText: "auto_text",
}

func _ready() -> void:
	GameSettings.load_file()
	MenuManager.register_menu(self)
	music_slider.value = GameSettings.volumes["Music"]
	sfx_slider.value = GameSettings.volumes["SFX"]
	graphics_button.pressed.connect(_on_graphics_pressed)
	music_slider.value_changed.connect(_on_volume_changed.bind("Music"))
	sfx_slider.value_changed.connect(_on_volume_changed.bind("SFX"))
	camera_slider.value = GameSettings.camera_speed
	camera_slider.value_changed.connect(_on_camera_speed_changed)
	text_button.pressed.connect(_on_text_speed_pressed)
	battle_button.pressed.connect(_on_battle_speed_pressed)
	window_button.pressed.connect(_on_window_color_pressed)
	map_button.pressed.connect(_on_corner_map_pressed)
	for button in switches:
		button.button_pressed = (GameSettings as Script).get(switches[button])
		button.toggled.connect(_on_switch_toggled.bind(switches[button]))
	show_graphics()
	show_text_speed()
	show_battle_speed()
	show_corner_map()
	show_window_color()
	for option in DESCRIPTIONS:
		(get_node("%" + option) as Control).focus_entered.connect(_on_option_focused.bind(option))
	graphics_button.grab_focus()

func _exit_tree() -> void:
	GameSettings.save_file()
	MenuManager.unregister_menu(self)

func show_graphics() -> void:
	graphics_button.text = tr(GameSettings.get_graphics_preset().display_name)

func show_text_speed() -> void:
	text_button.text = tr(GameSettings.TEXT_SPEED_NAMES[GameSettings.text_speed])

func show_battle_speed() -> void:
	battle_button.text = tr(GameSettings.BATTLE_SPEED_NAMES[GameSettings.battle_speed])

func show_window_color() -> void:
	window_button.text = tr(WindowColors.NAMES[GameSettings.window_color])

func _on_window_color_pressed() -> void:
	GameSettings.window_color = (GameSettings.window_color + 1) % WindowColors.NAMES.size()
	WindowColors.apply(GameSettings.window_color)
	show_window_color()

func show_corner_map() -> void:
	map_button.text = tr(GameSettings.CORNER_MAP_NAMES[GameSettings.corner_map])

func _on_corner_map_pressed() -> void:
	GameSettings.corner_map = (GameSettings.corner_map + 1) % GameSettings.CORNER_MAP_NAMES.size()
	show_corner_map()

func _on_battle_speed_pressed() -> void:
	GameSettings.battle_speed = (GameSettings.battle_speed + 1) % GameSettings.BATTLE_SPEEDS.size()
	show_battle_speed()

func _on_text_speed_pressed() -> void:
	GameSettings.text_speed = (GameSettings.text_speed + 1) % GameSettings.TEXT_SPEEDS.size()
	show_text_speed()

func _on_camera_speed_changed(value: float) -> void:
	GameSettings.camera_speed = value

func _on_switch_toggled(value: bool, option: String) -> void:
	(GameSettings as Script).set(option, value)

func _on_graphics_pressed() -> void:
	GameSettings.graphics = (GameSettings.graphics + 1) % GameSettings.PRESETS.size()
	show_graphics()
	for quality: GraphicsQuality in get_tree().root.find_children("*", "GraphicsQuality", true, false):
		quality.preset = GameSettings.get_graphics_preset()

func _on_volume_changed(value: float, bus: String) -> void:
	GameSettings.set_volume(bus, value)

func _on_option_focused(option: String) -> void:
	description.text = tr(DESCRIPTIONS[option])
