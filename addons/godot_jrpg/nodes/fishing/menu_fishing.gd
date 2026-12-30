## Fishing, one throw after another. The player waits for the bite, and then keeps the button pressed to pull the fish
## in, but not while it runs, or the line breaks. The rules are in [FishingFight].
class_name MenuFishing extends Control

enum States {THROWING, WAITING, BITE, FIGHT, RESULT}

## Before the bite, in seconds.
const WAIT := Vector2(2.2, 5.5)
const MAX_NIBBLES := 2
## To press the button after it.
const BITE_TIME := 0.9
const REEL_SOUND_TIME := 0.22
const SAFE := Color(0.5, 0.9, 0.55)
const DANGER := Color(1.0, 0.3, 0.25)

@onready var fight_panel: Control = %Fight
@onready var line_bar: ProgressBar = %Line
@onready var distance_bar: ProgressBar = %Distance
@onready var text: Label = %Text

## Set them before it opens. The scene can be null.
var spot: FishingSpot3D
var rod: FishingRod
var scene: FishingScene3D
var rng := RandomNumberGenerator.new()

var state: States = States.THROWING
var found: FishCatch
var fight: FishingFight
## The one that is on the line, in centimetres. 0 is a thing that isn't a [Fish].
var size_of_fish: int = 0
var time_left: float = 0.0
## When it only touches the hook, in seconds before the bite.
var nibbles: Array[float] = []
var reel_time: float = 0.0

func _ready() -> void:
	MenuManager.register_menu(self)
	throw()

func _exit_tree() -> void:
	MenuManager.unregister_menu(self)

## A fish on the line doesn't wait.
func handle_back() -> bool:
	return state == States.THROWING or state == States.FIGHT

func _input(event: InputEvent) -> void:
	var is_click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if not event.is_action_pressed("ui_accept") and not is_click:
		return
	get_viewport().set_input_as_handled()
	match state:
		States.WAITING:
			end_throw(tr("Too early! The fish is gone."))
		States.BITE:
			hook()
		States.RESULT:
			if time_left <= 0.0:
				throw()

func is_pulling() -> bool:
	return Input.is_action_pressed("ui_accept") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)

func _process(delta: float) -> void:
	(text.get_parent() as Control).visible = text.text != ""
	time_left -= delta
	match state:
		States.WAITING:
			while nibbles and time_left <= nibbles[0]:
				nibbles.pop_front()
				if scene:
					scene.dip(0.05, false)
			if time_left <= 0.0:
				bite()
		States.BITE:
			if time_left <= 0.0:
				end_throw(tr("Too late. It took the bait and left."))
		States.FIGHT:
			update_fight(delta, is_pulling())

# --- States ---
func throw() -> void:
	if not spot.has_fish():
		queue_free()
		return
	state = States.THROWING
	fight_panel.hide()
	text.text = ""
	found = FishCatch.draw(spot.catches, rng)
	if scene:
		await scene.throw()
	if found == null:
		end_throw(tr("Nothing bites at this hour."))
		return
	start_waiting()

func start_waiting() -> void:
	state = States.WAITING
	size_of_fish = found.item.draw_size(rng) if found.item is Fish else 0
	time_left = rng.randf_range(WAIT.x, WAIT.y)
	nibbles.clear()
	for i in rng.randi_range(0, MAX_NIBBLES):
		nibbles.append(rng.randf_range(0.5, time_left * 0.6))
	nibbles.sort()
	nibbles.reverse()
	text.text = tr("Wait until the bobber goes under...")
	if scene:
		scene.bring_fish(clampf(size_of_fish / 60.0, 0.5, 2.2), time_left * 0.8)

func bite() -> void:
	state = States.BITE
	time_left = BITE_TIME
	text.text = tr("Now! Press %s!") % ButtonNames.get_for(&"ui_accept")
	Audio.play_sfx(Audio.sounds.bite)
	if scene:
		scene.dip(0.25, true)
		Emote3D.show_on(scene.visual, &"surprise", BITE_TIME)

func hook() -> void:
	state = States.FIGHT
	fight = FishingFight.new(found.item.strength if found.item is Fish else 1, rod.power, rng)
	fight_panel.show()
	update_fight(0.0, false)

func update_fight(delta: float, pulls: bool) -> void:
	var was_running := fight.is_running
	var result := fight.update(delta, pulls)
	line_bar.value = fight.tension
	line_bar.modulate = SAFE.lerp(DANGER, clampf(fight.tension * 1.4 - 0.3, 0.0, 1.0))
	distance_bar.value = fight.distance / FishingFight.MAX_DISTANCE
	if delta == 0.0 or was_running != fight.is_running:
		text.text = tr("It runs! Let go!") if fight.is_running else tr("Hold %s to pull it in.") % ButtonNames.get_for(&"ui_accept")
	reel_time -= delta
	if pulls and reel_time <= 0.0:
		reel_time = REEL_SOUND_TIME
		Audio.play_sfx(Audio.sounds.reel)
	if scene:
		scene.fight = fight.distance / FishingFight.START_DISTANCE
		scene.depth = 0.12
	match result:
		FishingFight.State.CAUGHT:
			land()
		FishingFight.State.BROKEN:
			end_throw(tr("The line broke!"))
		FishingFight.State.ESCAPED:
			end_throw(tr("It got away."))

func land() -> void:
	var item := found.item
	var line_text := tr(item.display_name)
	if item is Fish:
		var is_first: bool = GameManager.fish.get_caught(item) == 0
		var is_record: bool = GameManager.fish.add(item, size_of_fish)
		line_text = tr("%s, %d cm!") % [tr(item.display_name), size_of_fish]
		if is_first:
			line_text += "  " + tr("A new one for the book!")
		elif is_record:
			line_text += "  " + tr("Your longest one!")
	if GameManager.party.inventory.get_amount(item) < Shop.MAX_AMOUNT:
		GameManager.party.inventory.add_item(item)
	else:
		line_text += "  " + tr("You can't carry more, so you let it go.")
	if scene:
		scene.show_catch(item)
	Audio.play_jingle(Audio.sounds.item_found)
	finish_throw(line_text)

func end_throw(message: String) -> void:
	Audio.play_sfx(Audio.sounds.splash)
	if scene:
		scene.lose()
	finish_throw(message)

func finish_throw(message: String) -> void:
	state = States.RESULT
	# Whoever was pulling doesn't throw again at once.
	time_left = 0.6
	fight_panel.hide()
	if found:
		spot.take_fish()
	var next := tr("%s: throw again") % ButtonNames.get_for(&"ui_accept") if spot.has_fish() else tr("The others hide for a while.")
	text.text = "%s\n%s    %s" % [message, next, tr("%s: leave") % ButtonNames.get_for(&"cancel")]
