## Shown after a defeat. The player can try the same battle again, if it allows it, or go to the title.
class_name GameOver extends Control

## The player decided what to do after [method ask_to_retry].
signal answered(wants_to_retry: bool)

## A press from the battle doesn't choose anything, in seconds.
const PAUSE := 0.6
const FADE_TIME := 1.2

@export var title_scene = preload("uid://daeh6hcpb60r1")

@onready var retry_button: Button = %Retry
@onready var title_button: Button = %ToTitle

func _ready() -> void:
	Audio.play_music(Audio.sounds.game_over_music)
	retry_button.hide()
	title_button.hide()
	retry_button.pressed.connect(_on_answered.bind(true))
	title_button.pressed.connect(_on_answered.bind(false))
	if SceneFlow.is_changing:
		await SceneFlow.transition_finished
	var tween := create_tween()
	tween.tween_interval(PAUSE)
	await tween.finished
	title_button.show()
	(retry_button if retry_button.visible else title_button).grab_focus()

## Returns false when the player gives up, and then the title opens.
func ask_to_retry() -> bool:
	retry_button.show()
	return await answered

func _on_answered(wants_to_retry: bool) -> void:
	retry_button.disabled = true
	title_button.disabled = true
	answered.emit(wants_to_retry)
	if not wants_to_retry:
		SceneFlow.change_scene(title_scene, FADE_TIME)
