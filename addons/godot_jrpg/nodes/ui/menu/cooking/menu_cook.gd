## The pan is on the fire: the player takes it off at the right moment. See [CookTiming].
class_name MenuCook extends Control

const START_DELAY := 0.5
const END_TIME := 1.1
const TEXTS: Dictionary[CookTiming.Result, String] = {
	CookTiming.Result.POOR: "Oh no...", CookTiming.Result.GOOD: "Good!", CookTiming.Result.PERFECT: "Perfect!",
}

@onready var name_label: Label = %Name
@onready var icon_rect: TextureRect = %Icon
@onready var bar: HeatBar = %Bar
@onready var text: Label = %Text

## Set it before it opens.
var stuff: Stuff
var rng := RandomNumberGenerator.new()
var timing: CookTiming
var result: CookTiming.Result = CookTiming.Result.POOR
var delay: float = START_DELAY
var is_done: bool = false

func _ready() -> void:
	MenuManager.register_menu(self)
	timing = CookTiming.new(rng)
	bar.timing = timing
	name_label.text = tr(stuff.display_name)
	icon_rect.texture = stuff.icon
	text.text = tr("Take it off the fire at the right moment: %s") % ButtonNames.get_for(&"ui_accept")
	Audio.play_sfx(Audio.sounds.sizzle)

func _exit_tree() -> void:
	MenuManager.unregister_menu(self)

## The food is already in the pan.
func handle_back() -> bool:
	return true

func _process(delta: float) -> void:
	delay -= delta
	if delay <= 0.0 and not is_done and not timing.advance(delta):
		finish()

func _input(event: InputEvent) -> void:
	var is_click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if event.is_action_pressed("ui_accept") or is_click:
		get_viewport().set_input_as_handled()
		if delay <= 0.0:
			finish()

func finish() -> void:
	if is_done:
		return
	is_done = true
	result = timing.get_result()
	text.text = tr(TEXTS[result])
	Audio.play_sfx(Audio.sounds.hammer_perfect if result == CookTiming.Result.PERFECT else Audio.sounds.select if result == CookTiming.Result.GOOD else Audio.sounds.denied)
	await get_tree().create_timer(END_TIME).timeout
	queue_free()
