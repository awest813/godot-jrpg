class_name Director extends Node

static var instance: Director

@export var is_testing: bool = false

# Scenes
@export_category("Scenes")
# Real scenes
@export_group("Real Scenes")
@export var splash_screen: PackedScene
@export var title_menu: PackedScene
@export var map: PackedScene
@export var battle: PackedScene
@export_group("Test Scenes")
# Test scenes
@export var test_splash_screen: PackedScene
@export var test_title_menu: PackedScene
@export var test_map: PackedScene
@export var test_battle: PackedScene

var current_scene: Node

func _enter_tree() -> void:
	instance = self

func _exit_tree() -> void:
	if instance == self:
		instance = null
	# A battle keeps the map outside the tree, where nothing else would free it.
	if is_instance_valid(current_scene) and current_scene.get_parent() == null:
		current_scene.free()


func _ready() -> void:
	if is_testing:
		print("[Director] Test mode activated")
		run_test_flow()
	else:
		print("[Director] Starting game")
		run_flow()

func run_flow():
	var flow = CommandList.new()
	# Splash
	flow.add_command(CommandChangeScene.create(splash_screen))
	flow.add_command(CommandWait.create(2.0))
	await EventRunner.run(flow)

func run_test_flow():
	var flow = CommandList.new()
	# Splash
	flow.add_command(CommandChangeScene.create(test_splash_screen))
	flow.add_command(CommandWait.create(2.0))
	# Menu
	flow.add_command(CommandChangeScene.create(test_title_menu))
	flow.add_command(CommandWait.create(2.0))
	# Map
	flow.add_command(CommandChangeScene.create(test_map))
	flow.add_command(CommandWait.create(2.0))
	# Battle
	var battle_settings = load("uid://caggj6rpows4p")
	flow.add_command(CommandStartBattle.create(battle_settings))

	await EventRunner.run(flow)

## Use [code]SceneFlow[/code] to change scenes. This only swaps the nodes.
func replace_scene(new_scene: Node):
	# Other children, like a battle, belong to the old scene. The old scene itself may be outside the
	# tree, because a battle takes the map out of it.
	for child in get_children():
		child.queue_free()
	if is_instance_valid(current_scene):
		current_scene.queue_free()
	current_scene = new_scene
	add_child(current_scene)
