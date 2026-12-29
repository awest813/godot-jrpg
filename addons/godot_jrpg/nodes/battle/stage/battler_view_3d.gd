## Shows one battler on the [BattleStage3D]. It only plays: it never decides or changes anything.
class_name BattlerView3D extends Node3D

const RUN_SPEED := 9.0
const FLASH_TIME := 0.28
const DEATH_TIME := 0.9
const SHADOW := 0.7
## To its place, from [method arrive] or [method turn_home], in seconds.
const ARRIVE_TIME := 0.5
## How far a hit pushes the body, in metres.
const RECOIL := 0.18

var battler: Battler
var visual: CharacterVisual3D
var shadow: BlobShadow3D
## Where it stands and looks when nothing happens.
var home: Vector3
var home_rotation: float
## The animation it goes back to.
var pose: StringName = CharacterVisual3D.BATTLE_IDLE
var is_down: bool = false
var aura: FocusAura3D
var tint_tween: Tween
var move_tween: Tween
var recoil_tween: Tween
var freeze_tween: Tween
var attack_count: int = 0

func setup(_battler: Battler, scene: PackedScene, model_scale: float = 1.0) -> void:
	battler = _battler
	visual = scene.instantiate() as CharacterVisual3D
	visual.scale = Vector3.ONE * model_scale
	add_child(visual)
	if battler is Player:
		visual.show_equipment(battler.equip)
	shadow = BlobShadow3D.new()
	shadow.radius = visual.radius * 1.5 * model_scale
	add_child(shadow)
	aura = FocusAura3D.new(get_radius(), get_height())
	add_child(aura)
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
## The next one of its attacks.
func get_attack() -> StringName:
	attack_count += 1
	return CharacterVisual3D.ATTACK_2 if attack_count % 2 == 0 and visual.has(CharacterVisual3D.ATTACK_2) else CharacterVisual3D.ATTACK

## Runs to the targets and hits.
func start_attack(targets: Array[BattlerView3D], animation: StringName = get_attack()) -> void:
	var middle := Vector3.ZERO
	var target_radius := 0.0
	for target in targets:
		middle += target.global_position / targets.size()
		target_radius = maxf(target_radius, target.get_radius())
	face(middle)
	if not visual.is_ranged and not targets.has(self):
		var way := middle - global_position
		var distance := way.length() - get_radius() - target_radius - 0.35
		if distance > 0.1:
			visual.play(CharacterVisual3D.RUN, 1.4)
			await move_to(global_position + way.normalized() * distance)
	visual.set_trails(true)
	await start(animation if visual.has(animation) else CharacterVisual3D.ATTACK)

func start_cast(target: BattlerView3D, animation: StringName = CharacterVisual3D.CAST) -> void:
	face(target.global_position)
	await start(animation if visual.has(animation) else CharacterVisual3D.CAST)

func start_item(target: BattlerView3D) -> void:
	face(target.global_position)
	await start(CharacterVisual3D.ITEM)

func start(animation: StringName) -> void:
	visual.play_once(animation, get_pose())
	await wait(visual.get_moment(animation))

## The moment before a strong move. It keeps its aura until the move ends.
func gather(seconds: float) -> void:
	aura.show_level(FocusAura3D.COLORS.size())
	flash(Color(1.0, 0.85, 0.4), seconds)
	visual.play_once(CharacterVisual3D.TAUNT if visual.has(CharacterVisual3D.TAUNT) else CharacterVisual3D.CAST, get_pose())
	await wait(seconds)

func gather_focus() -> void:
	visual.play_once(CharacterVisual3D.TAUNT if visual.has(CharacterVisual3D.TAUNT) else CharacterVisual3D.CAST, get_pose())
	await wait(0.4)

## Goes back to its place.
func finish_action() -> void:
	visual.set_trails(false)
	if is_down:
		await return_body()
		return
	if global_position.distance_to(home) > 0.1:
		visual.play(CharacterVisual3D.RUN, 1.4)
		face(home)
		await move_to(home)
	global_rotation.y = home_rotation
	rest()

## Someone who fell far from their place, because a target struck back.
func return_body() -> void:
	if global_position.distance_to(home) <= 0.1:
		return
	if visible:
		await fade(1.0, 0.0, 0.3)
	global_position = home
	global_rotation.y = home_rotation
	if visible:
		await fade(0.0, 1.0, 0.3)

func fade(from: float, to: float, time: float) -> void:
	var tween := create_tween()
	tween.tween_method(visual.set_fade, from, to, time)
	tween.parallel().tween_property(shadow, "strength", to * SHADOW, time)
	await tween.finished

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

## Someone who takes a place comes from behind.
func arrive(distance: float = 4.0) -> void:
	global_position -= Vector3.BACK.rotated(Vector3.UP, home_rotation) * distance
	if not is_down:
		visual.play(CharacterVisual3D.RUN, 1.4)
	await move_to(home)
	rest()

## Someone who was looking the other way.
func turn_home() -> void:
	var from := global_rotation.y
	create_tween().tween_method(func(weight: float): global_rotation.y = lerp_angle(from, home_rotation, weight), 0.0, 1.0, ARRIVE_TIME * 0.6)

## Returns how long it takes, in seconds.
func play_entrance() -> float:
	return 0.0 if is_down else visual.play_once(CharacterVisual3D.ENTRANCE, get_pose(), 0.0)

# --- Reactions ---
func play_hit(strength: float = 1.0) -> void:
	var is_blocking := pose == CharacterVisual3D.DEFEND
	flash(Color(0.7, 0.85, 1.0) if is_blocking else Color(1.0, 0.25, 0.2))
	if is_down:
		return
	var animation := CharacterVisual3D.BLOCK if is_blocking and visual.has(CharacterVisual3D.BLOCK) else CharacterVisual3D.HIT
	visual.play_once(animation, get_pose(), 0.05)
	recoil(RECOIL * strength * (0.5 if is_blocking else 1.0))

func dodge() -> void:
	if not is_down:
		visual.play_once(CharacterVisual3D.DODGE, get_pose(), 0.05)
		recoil(0.7, 0.2)

## Moves the body back for a moment. The battler keeps its place.
func recoil(distance: float, hold: float = 0.0) -> void:
	if recoil_tween:
		recoil_tween.kill()
	recoil_tween = create_tween().set_trans(Tween.TRANS_QUAD)
	recoil_tween.tween_property(visual, "position:z", -distance, 0.08).set_ease(Tween.EASE_OUT)
	recoil_tween.tween_interval(hold)
	recoil_tween.tween_property(visual, "position:z", 0.0, 0.25)

## Stops for an instant, so a blow feels heavy.
func freeze(seconds: float) -> void:
	if freeze_tween:
		freeze_tween.kill()
	visual.set_frozen(true)
	freeze_tween = create_tween()
	freeze_tween.tween_interval(seconds)
	freeze_tween.tween_callback(visual.set_frozen.bind(false))

func flash(color: Color, time: float = FLASH_TIME) -> void:
	if tint_tween:
		tint_tween.kill()
	tint_tween = create_tween()
	tint_tween.tween_method(func(amount: float): visual.set_tint(Color(color, amount)), 0.6, 0.0, time)

func set_defending(value: bool) -> void:
	pose = CharacterVisual3D.DEFEND if value else CharacterVisual3D.BATTLE_IDLE
	rest()

## Players stay on the ground, because they can be revived. Enemies disappear.
func die() -> void:
	is_down = true
	aura.show_level(0)
	pose = CharacterVisual3D.BATTLE_IDLE
	await wait(visual.play_once(CharacterVisual3D.KO, &"") * 0.8)
	if battler is Enemy:
		await fade(1.0, 0.0, DEATH_TIME)
		hide()

func revive() -> void:
	is_down = false
	show()
	visual.set_fade(1.0)
	shadow.strength = SHADOW
	if not visual.play_once(CharacterVisual3D.GET_UP, get_pose(), 0.1, 1.6):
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
