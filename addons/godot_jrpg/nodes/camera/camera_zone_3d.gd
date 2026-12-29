## While the player is in it, the game is seen from a fixed place, like in many games of the PS2.
##
## Add a [CollisionShape3D] with its size, and a [Marker3D] where the camera goes: it looks to its -Z.
class_name CameraZone3D extends Area3D

## Over the camera that follows the player, and below the one of the scenes.
const PRIORITY := 20

@export var view: Marker3D
## The camera stays in its place, but turns to the player.
@export var looks_at_player: bool = false
## In degrees.
@export_range(10.0, 100.0) var fov: float = 50.0
## How long the camera takes to come, in seconds. 0 is a cut.
@export var blend_time: float = 0.8

var camera: PhantomCamera3D
var is_active: bool = false

func _ready() -> void:
	collision_layer = 0
	collision_mask = MapEvent3D.CHARACTER_LAYER
	if view == null:
		push_error("[CameraZone3D] %s has no \"View\"." % name)
		return
	camera = PhantomCamera3D.new()
	camera.priority = 0
	camera.tween_resource = PhantomCameraTween.new()
	camera.tween_duration = blend_time
	camera.camera_3d_resource = Camera3DResource.new()
	camera.fov = fov
	view.add_child(camera)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _on_body_entered(body: Node3D) -> void:
	if body is FieldPlayer3D and not is_active:
		is_active = true
		body.keep_direction()
		if looks_at_player:
			camera.look_at_mode = PhantomCamera3D.LookAtMode.SIMPLE
			camera.look_at_offset = Vector3.UP
			camera.look_at_target = body
		camera.priority = PRIORITY

func _on_body_exited(body: Node3D) -> void:
	# During a battle the map leaves the tree, and the player is still here when it comes back.
	if body is FieldPlayer3D and is_active and is_inside_tree() and body.model.is_inside_tree():
		is_active = false
		body.keep_direction()
		var map := find_map()
		if map:
			var facing: Vector3 = body.get_facing()
			map.follow_camera.set_yaw(atan2(-facing.x, -facing.z))
			map.player_camera.tween_duration = blend_time
		camera.priority = 0

func find_map() -> Map3D:
	var node := get_parent()
	while node and not node is Map3D:
		node = node.get_parent()
	return node as Map3D
