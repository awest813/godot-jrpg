## Enemies that walk around on a map and run after the player. Touching them starts a battle.
class_name Encounter3D extends MapEvent3D

const EDITOR_REQUIRED: PackedStringArray = ["settings"]

@export var settings: BattleSettings
@export var fade_pattern: Texture2D
## They are back when the player returns to the map. Otherwise they are gone for the rest of the game.
@export var comes_back: bool = true
@export_group("Movement")
@export var walk_speed: float = 1.1
@export var chase_speed: float = 3.3
## They see the player from this far.
@export var sight: float = 5.5
## They go this far from their place to chase, and a third of it to walk around.
@export var leash: float = 8.0
## How long they leave the player alone after a battle, in seconds.
@export var rest_after_battle: float = 2.5

var home: Vector3
var goal: Vector3
var pause: float = 0.0
var rest: float = 0.0
var is_beaten: bool = false

func _ready() -> void:
	trigger = Trigger.TOUCH
	after = After.REPEAT if comes_back else After.VANISH
	turns_to_player = false
	super()
	home = global_position
	goal = home

## A battle takes the map out of the tree, and here it comes back.
func _enter_tree() -> void:
	rest = rest_after_battle

func _physics_process(delta: float) -> void:
	if not GameManager.can_act or SceneFlow.is_changing:
		if visual:
			visual.play(CharacterVisual3D.IDLE)
		return
	rest = maxf(rest - delta, 0.0)
	if rest <= 0.0:
		super(delta)
	move(delta)

func move(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var speed := walk_speed
	if rest <= 0.0 and player and player.global_position.distance_to(global_position) < sight \
			and player.global_position.distance_to(home) < leash:
		goal = player.global_position
		speed = chase_speed
		pause = 0.0
	elif pause > 0.0:
		pause -= delta
		if pause <= 0.0:
			goal = home + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf() * leash / 3.0
	var way := goal - global_position
	way.y = 0.0
	if pause > 0.0 or way.length() < 0.1:
		if pause <= 0.0:
			pause = randf_range(1.0, 3.0)
		visual.play(CharacterVisual3D.IDLE)
		return
	var step := way.normalized() * minf(speed * delta, way.length())
	if is_blocked(way.normalized()):
		goal = global_position
		return
	global_position = get_ground(global_position + step)
	visual.rotation.y = lerp_angle(visual.rotation.y, atan2(way.x, way.z) - global_rotation.y, 1.0 - exp(-8.0 * delta))
	visual.play(CharacterVisual3D.RUN if speed > 2.0 else CharacterVisual3D.WALK, 1.0 if speed > 2.0 else 0.75)

func is_blocked(direction: Vector3) -> bool:
	var from := global_position + Vector3.UP * 0.5
	return not cast(from, from + direction * 0.7).is_empty()

func get_ground(point: Vector3) -> Vector3:
	var hit := cast(point + Vector3.UP, point + Vector3.DOWN * 2.0)
	return hit.position if hit else point

func cast(from: Vector3, to: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))

func get_commands() -> CommandList:
	var list := CommandList.new()
	list.add_command(CommandStartBattle.create(settings, fade_pattern))
	list.commands.append_array(super().commands)
	return list

func finish(is_canceled: bool) -> void:
	is_beaten = not is_canceled
	super(is_canceled)
	update_presence()

func should_be_present() -> bool:
	return not is_beaten and super()
