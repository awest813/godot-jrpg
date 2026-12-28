## Shows one battler on the [BattleStage3D]. It only plays: it never decides or changes anything.
class_name BattlerView3D extends Node3D

const RUN_SPEED := 9.0
const FLASH_TIME := 0.28
const DEATH_TIME := 0.9

var battler: Battler
var visual: CharacterVisual3D
var shadow: BlobShadow3D
## Where it stands and looks when nothing happens.
var home: Vector3
var home_rotation: float
## The animation it goes back to.
var pose: StringName = CharacterVisual3D.BATTLE_IDLE
var is_down: bool = false
var tint_tween: Tween
var move_tween: Tween

func setup(_battler: Battler, scene: PackedScene, model_scale: float = 1.0) -> void:
	battler = _battler
	visual = scene.instantiate() as CharacterVisual3D
	visual.scale = Vector3.ONE * model_scale
	add_child(visual)
	shadow = BlobShadow3D.new()
	shadow.radius = visual.radius * 1.5 * model_scale
	add_child(shadow)
	home = global_position
	home_rotation = global_rotation.y
	if battler.is_alive():
		rest()
	else:
		is_down = true
		visual.play(CharacterVisual3D.KO, 100.0)

## The middle of the body, for effects.
func get_hit_position() -> Vector3:
	return global_position + Vector3.UP * get_height() * (0.2 if is_down else 0.55)

func get_top_position() -> Vector3:
	return global_position + Vector3.UP * (0.8 if is_down else get_height())

func get_height() -> float:
	return visual.height * visual.scale.y

func get_radius() -> float:
	return visual.radius * visual.scale.x

func get_pose() -> StringName:
	if is_down:
		return CharacterVisual3D.KO
	return pose if visual.has(pose) else CharacterVisual3D.IDLE

func rest() -> void:
	if not is_down:
		visual.play(get_pose())

# --- Actions. Each one returns when it is time to show its effect. ---
func start_attack(target: BattlerView3D) -> void:
	face(target.global_position)
	if not visual.is_ranged and target != self:
		var way := target.global_position - global_position
		var distance := way.length() - get_radius() - target.get_radius() - 0.35
		if distance > 0.1:
			visual.play(CharacterVisual3D.RUN, 1.4)
			await move_to(global_position + way.normalized() * distance)
	visual.play_once(CharacterVisual3D.ATTACK, get_pose())
	await wait(visual.attack_moment)

func start_cast(target: BattlerView3D) -> void:
	face(target.global_position)
	visual.play_once(CharacterVisual3D.CAST, get_pose())
	await wait(visual.cast_moment)

func start_item(target: BattlerView3D) -> void:
	face(target.global_position)
	visual.play_once(CharacterVisual3D.ITEM, get_pose())
	await wait(visual.item_moment)

## Goes back to its place.
func finish_action() -> void:
	if is_down:
		return
	if global_position.distance_to(home) > 0.1:
		visual.play(CharacterVisual3D.RUN, 1.4)
		face(home)
		await move_to(home)
	global_rotation.y = home_rotation
	rest()

func move_to(point: Vector3) -> void:
	if move_tween:
		move_tween.kill()
	move_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	move_tween.tween_property(self, "global_position", point, global_position.distance_to(point) / RUN_SPEED)
	await move_tween.finished

func face(point: Vector3) -> void:
	var way := point - global_position
	if Vector2(way.x, way.z).length() > 0.05:
		global_rotation.y = atan2(way.x, way.z)

## Turns around and runs away.
func flee(distance: float = 6.0) -> void:
	if is_down:
		return
	var goal := home - Vector3.BACK.rotated(Vector3.UP, home_rotation) * distance
	face(goal)
	visual.play(CharacterVisual3D.RUN, 1.4)
	await move_to(goal)

# --- Reactions ---
func play_hit() -> void:
	flash(Color(1.0, 0.25, 0.2))
	if not is_down:
		visual.play_once(CharacterVisual3D.HIT, get_pose(), 0.05)

func flash(color: Color, time: float = FLASH_TIME) -> void:
	if tint_tween:
		tint_tween.kill()
	tint_tween = create_tween()
	tint_tween.tween_method(func(amount: float): visual.set_tint(Color(color, amount)), 0.75, 0.0, time)

func set_defending(value: bool) -> void:
	pose = CharacterVisual3D.DEFEND if value else CharacterVisual3D.BATTLE_IDLE
	rest()

## Players stay on the ground, because they can be revived. Enemies disappear.
func die() -> void:
	is_down = true
	pose = CharacterVisual3D.BATTLE_IDLE
	await wait(visual.play_once(CharacterVisual3D.KO, &"") * 0.8)
	if battler is Enemy:
		var tween := create_tween()
		tween.tween_method(visual.set_fade, 1.0, 0.0, DEATH_TIME)
		tween.parallel().tween_property(shadow, "strength", 0.0, DEATH_TIME)
		await tween.finished
		hide()

func revive() -> void:
	is_down = false
	show()
	visual.set_fade(1.0)
	rest()

func celebrate() -> void:
	if not is_down:
		pose = CharacterVisual3D.VICTORY
		rest()

## The tween belongs to this node, so nothing continues after the battle is removed.
func wait(seconds: float) -> void:
	if seconds > 0.0:
		var tween := create_tween()
		tween.tween_interval(seconds)
		await tween.finished
