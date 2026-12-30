class_name Director extends Node

static var instance: Director

## The first scene of the game.
@export var splash_screen: PackedScene

var current_scene: Node
## A map that may come back after a defeat. It is outside the tree. See [code]SceneFlow.start_battle()[/code].
var waiting_scene: Node

func _enter_tree() -> void:
	instance = self

func _exit_tree() -> void:
	if instance == self:
		instance = null
	# A battle keeps the map outside the tree, where nothing else would free it.
	if is_instance_valid(current_scene) and current_scene.get_parent() == null:
		current_scene.free()
	if is_instance_valid(waiting_scene):
		waiting_scene.free()


func _ready() -> void:
	GameSettings.load_file()
	SceneFlow.change_scene(splash_screen)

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
