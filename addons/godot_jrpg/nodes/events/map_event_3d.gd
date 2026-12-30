## Something that happens on a map: a person who talks, a sign, a door, a scene.
##
## Its [CollisionShape3D] is the place where the player can use it. Put a [CharacterVisual3D] or any model
## below it, and a [StaticBody3D] on the characters layer if the player can't walk through it.
## For something that a list of commands can't do, extend this class and override [method get_commands].
class_name MapEvent3D extends Area3D

enum Trigger {
	## The player presses the action button in front of it.
	ACTION,
	## The player walks into it.
	TOUCH,
	## As soon as the player can act.
	AUTO,
}

enum After {
	## It can happen again.
	REPEAT,
	## It stays on the map, but only happens once in the whole game.
	ONCE,
	## It happens once and disappears for the rest of the game.
	VANISH,
}

## The physics layers used by the maps. The world is on the first one.
const EVENT_LAYER := 2
const CHARACTER_LAYER := 4
## To the player and back, in seconds.
const TURN_TIME := 0.25

@export var trigger: Trigger = Trigger.ACTION
@export var after: After = After.REPEAT
@export var commands: CommandList
@export_group("Condition")
## It is on the map only while this switch has the value below. Empty means always.
@export var switch_name: String
@export var switch_value: bool = true
## The same with anything else, like a quest or a member of the party. Both have to be true.
@export var condition: Condition
@export_group("Lock")
## Closed until the party opens it. What it does goes after that.
@export var lock: Lock
@export_group("Look")
## What the action button does, shown when the player is in front of it: Talk, Open, Read...
@export var prompt: String
## A character turns to the player before the commands start.
@export var turns_to_player: bool = true

var visual: CharacterVisual3D
var home_rotation: float
var is_running: bool = false
var is_present: bool = true
## A command moves or poses it. See [CharacterMover].
var is_acting: bool = false
## True while the player stays in it, so touching it counts once.
var is_touched: bool = false
var was_started: bool = false
## The [ActionPrompt3D] is over it.
var is_pointed: bool = false
var turning: Tween
## The player stays on their [Mount] while it runs. Otherwise they are on foot for it.
var keeps_mount: bool = false

func _ready() -> void:
	add_to_group("event")
	collision_layer = EVENT_LAYER
	collision_mask = CHARACTER_LAYER
	for child in get_children():
		if child is CharacterVisual3D:
			visual = child
			home_rotation = visual.rotation.y
	GameManager.switch_changed.connect(_on_switch_changed)
	if condition:
		GameManager.game_state_changed.connect(_on_game_state_changed)
		GameManager.clock.hour_changed.connect(update_presence)
		GameManager.clock.jumped.connect(update_presence)
	update_presence()

func _physics_process(_delta: float) -> void:
	match trigger:
		Trigger.TOUCH:
			var player := find_player()
			if player == null:
				is_touched = false
			elif not is_touched and can_start():
				is_touched = true
				start(player)
		Trigger.AUTO:
			if not was_started and can_start():
				was_started = true
				start(get_tree().get_first_node_in_group("player"))

## The player, if they are in it.
func find_player() -> FieldPlayer3D:
	for body in get_overlapping_bodies():
		if body is FieldPlayer3D:
			return body
	return null

func can_start() -> bool:
	return is_present and not is_running and not (after == After.ONCE and is_done()) \
			and GameManager.can_act and not SceneFlow.is_changing

func start(player: Node3D = null) -> void:
	if can_start():
		if visual and turns_to_player and player:
			turn_to(player)
		EventRunner.run_event(self)

## What it does. Override it to decide in code.
func get_commands() -> CommandList:
	return commands if commands else CommandList.new()

## Called by [code]EventRunner[/code] when it really starts, after its lock.
func begin() -> void:
	pass

## The [CornerMap] shows it.
func has_news() -> bool:
	return false

# --- Lock ---
func is_locked() -> bool:
	return lock != null and not GameManager.get_switch(get_lock_switch())

func get_lock_switch() -> String:
	return get_self_switch() + "/unlocked"

## Opens the lock, or tells why it can't be opened. Returns whether it is open.
func unlock(context: CommandContext) -> bool:
	var way := lock.get_way(GameManager.party)
	var text := ""
	var thief: Player = GameManager.party.find_thief()
	match way:
		Lock.Way.KEY:
			text = tr("Opened with: %s.") % tr(lock.key.display_name)
			if lock.uses_up_key:
				GameManager.party.inventory.remove_item(lock.key)
		Lock.Way.PICK:
			text = tr("%s picks the lock.") % tr(thief.name)
		_:
			text = tr(lock.text)
			if lock.level > 0:
				text += "\n" + (tr("It is too hard for %s.") % tr(thief.name) if thief else tr("Quick fingers could open it."))
	var is_open := way != Lock.Way.NONE
	Audio.play_sfx(Audio.sounds.unlock if is_open else Audio.sounds.denied)
	if is_open:
		GameManager.set_switch(get_lock_switch())
	await CommandShowMessage.create(text).execute(context)
	return is_open

## What the [ActionPrompt3D] says.
func get_prompt() -> String:
	if not is_locked() or prompt == "":
		return tr(prompt)
	return tr("Unlock") if lock.get_way(GameManager.party) != Lock.Way.NONE else tr("Locked")

## Called by [code]EventRunner[/code]. [param is_canceled] is true when the list stopped halfway, like after a defeat.
func finish(is_canceled: bool) -> void:
	is_running = false
	if visual and turns_to_player:
		turn_visual(home_rotation)
	if not is_canceled and after != After.REPEAT:
		GameManager.set_switch(get_self_switch(), true)

## Turns the character without waiting for it. The angle is the one of its [code]rotation.y[/code].
func turn_visual(angle: float) -> void:
	stop_turning()
	if absf(angle_difference(visual.rotation.y, angle)) < 0.01:
		return
	var from := visual.rotation.y
	turning = create_tween()
	turning.tween_method(func(weight: float): visual.rotation.y = lerp_angle(from, angle, weight), 0.0, 1.0, TURN_TIME)

func turn_to(node: Node3D) -> void:
	var way := node.global_position - global_position
	turn_visual(atan2(way.x, way.z) - global_rotation.y)

## Whoever turns the character in another way calls it before.
func stop_turning() -> void:
	if turning:
		turning.kill()

## In metres. Texts go above the character.
func get_text_height() -> float:
	return visual.height + 0.25 if visual else 1.5

# --- What the game remembers ---
## The switch that tells whether it already happened. It has the name of the map and of this node, so
## renaming either makes old saves forget it.
func get_self_switch() -> String:
	var map := get_parent()
	while map and not map is Map3D:
		map = map.get_parent()
	if map == null:
		return "event/%s" % name
	return "%s/%s" % [map.scene_file_path.get_file().get_basename(), map.get_path_to(self)]

func is_done() -> bool:
	return GameManager.get_switch(get_self_switch())

func should_be_present() -> bool:
	if after == After.VANISH and is_done():
		return false
	return (switch_name == "" or GameManager.get_switch(switch_name) == switch_value) \
			and (condition == null or condition.is_met())

func update_presence() -> void:
	is_present = should_be_present()
	visible = is_present
	# Also takes the body below it out of the physics.
	process_mode = Node.PROCESS_MODE_INHERIT if is_present else Node.PROCESS_MODE_DISABLED

func _on_switch_changed(_switch_name: String) -> void:
	update_presence()

## Quests, members and things don't have their own signals, but they only change in events, battles and menus.
func _on_game_state_changed() -> void:
	if GameManager.game_state == GameManager.GameStates.MAP:
		update_presence()
