## The last words and the credits. The action button leaves it.
extends Control

@export var title_scene: PackedScene
@export var music: Music
@export var scroll_time: float = 26.0

@onready var text: Label = %Text
@onready var camera: Camera3D = %Camera

var is_leaving: bool = false

func _ready() -> void:
	GameManager.change_game_state(GameManager.GameStates.INTRO)
	GameManager.can_act = false
	Audio.play_music(music)
	text.position.y = size.y
	var tween := create_tween()
	tween.tween_property(text, "position:y", (size.y - text.size.y) / 2.0 if text.size.y < size.y else size.y - text.size.y - 24.0, scroll_time)
	tween.parallel().tween_property(camera, "position:z", camera.position.z - 6.0, scroll_time)
	tween.tween_interval(6.0)
	tween.tween_callback(leave)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("action") and not SceneFlow.is_changing:
		leave()

func leave() -> void:
	if not is_leaving:
		is_leaving = true
		SceneFlow.change_scene(title_scene, 3.0)
