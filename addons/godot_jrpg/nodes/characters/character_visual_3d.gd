## The body of an actor in 3D: a model whose [AnimationPlayer] uses the standard animation names below.
## The field, the events and the battle use the same scene.
##
## To make one, put a glTF model below a node with this script. The model must face +Z and stand on the
## origin. Only [code]idle[/code] is needed: a missing animation is skipped, or replaced by a similar one.
## A model can have others, for a [member Skill.animation].
class_name CharacterVisual3D extends Node3D

const IDLE := &"idle"
## Replaces [constant IDLE] during a battle, if the model has it.
const BATTLE_IDLE := &"battle_idle"
const WALK := &"walk"
const RUN := &"run"
const ATTACK := &"attack"
const CAST := &"cast"
const ITEM := &"item"
const HIT := &"hit"
const DEFEND := &"defend"
const KO := &"ko"
const VICTORY := &"victory"
## Another [constant ATTACK]. They take turns.
const ATTACK_2 := &"attack_2"
## For the great spells, which are filmed from near.
const CAST_LONG := &"cast_long"
## Hit while it defends.
const BLOCK := &"block"
const DODGE := &"dodge"
## After [constant KO].
const GET_UP := &"get_up"
## An enemy at the start of the battle.
const ENTRANCE := &"entrance"

## In metres. Numbers and cursors appear above it.
@export var height: float = 1.8
## In metres. An attacker stops this far from the middle of its target, plus its own radius.
@export var radius: float = 0.5
## Fights from its place instead of running to the target.
@export var is_ranged: bool = false
## For a model whose animations have other names: the standard one, and the one in the model.
@export var animation_names: Dictionary[StringName, StringName] = {}
@export_group("Moments")
## The second of each animation when it does its effect.
@export var attack_moment: float = 0.45
@export var cast_moment: float = 0.5
@export var item_moment: float = 0.7
## For the other animations. Without one, it is a bit before the half.
@export var other_moments: Dictionary[StringName, float] = {}

var animation_player: AnimationPlayer
var own_materials: Array[ShaderMaterial] = []
var trails: Array[WeaponTrail3D] = []

func _ready() -> void:
	animation_player = find_child("AnimationPlayer", true, false) as AnimationPlayer
	# A model from elsewhere may not say which ones repeat.
	for animation: StringName in [IDLE, BATTLE_IDLE, WALK, RUN]:
		if animation_names.has(animation) and has(animation):
			animation_player.get_animation(animation_names[animation]).loop_mode = Animation.LOOP_LINEAR
	play(IDLE)

## The name that the model gives to a standard animation.
func get_own_name(animation: StringName) -> StringName:
	return animation_names.get(animation, animation)

func has(animation: StringName) -> bool:
	return animation_player != null and animation_player.has_animation(get_own_name(animation))

func get_length(animation: StringName) -> float:
	return animation_player.get_animation(get_own_name(animation)).length if has(animation) else 0.0

## When an animation does its effect, in seconds.
func get_moment(animation: StringName) -> float:
	match animation:
		ATTACK: return attack_moment
		CAST: return cast_moment
		ITEM: return item_moment
	return other_moments.get(animation, get_length(animation) * 0.45)

## Plays an animation from the start, unless it is already playing. Returns its length.
func play(animation: StringName, speed: float = 1.0, blend_time: float = 0.18) -> float:
	if not has(animation):
		return 0.0
	if animation_player.current_animation != get_own_name(animation):
		animation_player.play(get_own_name(animation), blend_time)
	animation_player.speed_scale = speed
	return get_length(animation) / maxf(speed, 0.01)

## Like [method play], but starts over when it is already playing, and goes on with [param next].
func play_once(animation: StringName, next: StringName = IDLE, blend_time: float = 0.1, speed: float = 1.0) -> float:
	if not has(animation):
		return 0.0
	animation_player.stop(true)
	animation_player.clear_queue()
	animation_player.speed_scale = speed
	animation_player.play(get_own_name(animation), blend_time)
	if has(next):
		animation_player.queue(get_own_name(next))
	return get_length(animation) / speed

## Stops the animation where it is, until it is called again.
func set_frozen(value: bool) -> void:
	if animation_player:
		animation_player.active = not value

## Whether what it has in the hands leaves a light behind.
func set_trails(value: bool) -> void:
	if value and trails.is_empty():
		for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
			var bone := mesh.get_parent() as BoneAttachment3D
			if bone and mesh.visible and bone.bone_name.to_lower().contains("hand") and WeaponTrail3D.find_tip(mesh.get_aabb()):
				trails.append(WeaponTrail3D.new(mesh))
				add_child(trails.back())
	for trail in trails:
		trail.is_on = value

## Turns towards a point, on the ground.
func face(point: Vector3) -> void:
	var direction := point - global_position
	if Vector2(direction.x, direction.z).length() > 0.01:
		global_rotation.y = atan2(direction.x, direction.z)

## Covers the model with a colour. The alpha is how much of it.
func set_tint(color: Color) -> void:
	set_shader_parameter(&"tint", color)

## 1 is solid, 0 is invisible.
func set_fade(amount: float) -> void:
	set_shader_parameter(&"fade", amount)

func set_shader_parameter(parameter: StringName, value: Variant) -> void:
	if own_materials.is_empty():
		copy_materials()
	for material in own_materials:
		material.set_shader_parameter(parameter, value)

## The materials are shared by every character that uses the model, so this one needs its own to change.
func copy_materials() -> void:
	var copies: Dictionary[Material, ShaderMaterial] = {}
	for mesh in find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var material := (mesh as MeshInstance3D).get_active_material(surface) as ShaderMaterial
			if material == null:
				continue
			if not copies.has(material):
				copies[material] = material.duplicate()
			mesh.set_surface_override_material(surface, copies[material])
	own_materials.assign(copies.values())
