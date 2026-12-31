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
## Turning to someone, in seconds.
const TURN_TIME := 0.14
## Jumping back after a blow: metres per second, the shortest and the longest time, and how high.
const LEAP_SPEED := 13.0
const LEAP_TIME := Vector2(0.26, 0.42)
const LEAP_HEIGHT := 0.55
## The light at the start of a strong move, in seconds.
const GATHER_FLASH := 0.7
## With this part of the HP or less, it can hardly stand.
const WEAK := 0.25
const SLUMPS: Dictionary[Status.BodyLook, float] = {Status.BodyLook.NORMAL: 0.0, Status.BodyLook.TIRED: 0.7, Status.BodyLook.ASLEEP: 1.0}
## How long each status colours the body, when there are many, in seconds.
const COLOR_TIME := 1.6
## The blows after the first one of the same attack.
const REPEAT_SPEED := 1.9
## From another animation to the one of waiting, in seconds.
const BLEND_TIME := 0.2

var battler: Battler
var visual: CharacterVisual3D
var shadow: BlobShadow3D
## Where it stands and looks when nothing happens.
var home: Vector3
var home_rotation: float
## The animation it goes back to.
var pose: StringName = CharacterVisual3D.BATTLE_IDLE
var is_down: bool = false
## Between the start of its action and the end.
var is_acting: bool = false
var aura: FocusAura3D
## The status it shows, and what floats around it because of them.
var shown_status: Array[Status] = []
var particles: Dictionary[String, Node3D] = {}
var mark: Emote3D
## How bent it is while it waits. See [method CharacterVisual3D.set_slump].
var slump: float = 0.0
## How fast it moves while it waits.
var rest_speed: float = 1.0
var color_time: float = 0.0
var flash_color := Color.TRANSPARENT
var is_tinted: bool = false
var tint_tween: Tween
var turn_tween: Tween
var leap_tween: Tween
var move_tween: Tween
var recoil_tween: Tween
var freeze_tween: Tween
var attack_count: int = 0
var last_attack: StringName = CharacterVisual3D.ATTACK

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
		show_condition(float(battler.current_hp) / battler.get_max_hp(), battler.status)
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
	# Nobody sleeps on their guard.
	return pose if visual.has(pose) and not is_asleep() else CharacterVisual3D.IDLE

func is_asleep() -> bool:
	return shown_status.any(func(s: Status): return s.look_body == Status.BodyLook.ASLEEP)

func rest() -> void:
	if not is_down:
		visual.play(get_pose())
		visual.set_slump(slump)

func _process(delta: float) -> void:
	color_time += delta
	update_tint()
	# After any other animation, the one of waiting comes back at the usual speed. Before it slows down or stops, the
	# body has to arrive at it.
	if rest_speed != 1.0 and not is_down and visual.animation_player and visual.animation_player.current_animation == visual.get_own_name(get_pose()) \
			and visual.animation_player.current_animation_position >= BLEND_TIME:
		visual.animation_player.speed_scale = rest_speed

# --- Condition ---
## How it looks with these HP, from 0 to 1, and these status.
func show_condition(hp_rate: float, status: Array[Status]) -> void:
	var old_pose := visual.get_own_name(get_pose())
	shown_status = status.filter(func(s: Status): return not s.is_dead_state) if hp_rate > 0.0 else ([] as Array[Status])
	slump = SLUMPS[Status.BodyLook.TIRED] if hp_rate <= WEAK else 0.0
	var speed := 1.0
	var picture: Texture2D = null
	var scenes: Dictionary[String, PackedScene] = {}
	for s in shown_status:
		slump = maxf(slump, SLUMPS[s.look_body])
		speed *= s.look_speed
		picture = s.look_mark if s.look_mark else picture
		if s.look_particles:
			scenes[s.look_particles.resource_path] = s.look_particles
	# Its animation of waiting can be another one now.
	if not is_acting and not is_down and visual.animation_player and visual.animation_player.current_animation == old_pose:
		visual.play(get_pose(), maxf(speed, 0.05))
	if speed != rest_speed:
		rest_speed = speed
		if visual.animation_player and not is_down:
			visual.animation_player.speed_scale = speed
	for path: String in particles.keys():
		if not scenes.has(path):
			stop_particles(path)
	for path in scenes:
		if not particles.has(path):
			particles[path] = scenes[path].instantiate()
			particles[path].scale = Vector3.ONE * get_height() / 1.8
			add_child(particles[path])
	if (mark.texture if mark else null) != picture:
		if mark:
			mark.leave()
		mark = Emote3D.new(picture, get_height() * (0.85 if is_asleep() else 1.0)) if picture else null
		if mark:
			add_child(mark)
	if not is_acting and not is_down:
		visual.set_slump(slump)
	if is_asleep():
		watch(null)

## The ones that are in the air fall first.
func stop_particles(path: String) -> void:
	var effect := particles[path]
	particles.erase(path)
	var longest := 0.0
	for emitter: GPUParticles3D in effect.find_children("*", "GPUParticles3D", true, false):
		emitter.emitting = false
		longest = maxf(longest, emitter.lifetime)
	var tween := effect.create_tween()
	tween.tween_interval(longest)
	tween.tween_callback(effect.queue_free)

## A flash covers the colours of the status, which take turns.
func update_tint() -> void:
	var color := flash_color
	if color.a <= 0.01:
		var colors := shown_status.filter(func(s: Status): return s.look_color.a > 0.0)
		if colors:
			color = colors[int(color_time / COLOR_TIME) % colors.size()].look_color
			color.a *= 0.65 + 0.35 * cos(color_time / COLOR_TIME * TAU + PI)
	if color.a > 0.0 or is_tinted:
		visual.set_tint(color)
		is_tinted = color.a > 0.0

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
	last_attack = animation if visual.has(animation) else CharacterVisual3D.ATTACK
	await start(last_attack)

## Another blow of the same attack, quicker than the first.
func repeat_attack() -> void:
	if is_down:
		return
	visual.play_once(last_attack, get_pose(), 0.06, REPEAT_SPEED)
	await wait(visual.get_moment(last_attack) / REPEAT_SPEED)

func start_cast(target: BattlerView3D, animation: StringName = CharacterVisual3D.CAST) -> void:
	face(target.global_position)
	await start(animation if visual.has(animation) else CharacterVisual3D.CAST)

func start_item(target: BattlerView3D) -> void:
	face(target.global_position)
	await start(CharacterVisual3D.ITEM)

func start(animation: StringName) -> void:
	is_acting = true
	# It gets hold of itself for a moment.
	visual.set_slump(0.0)
	visual.play_once(animation, get_pose())
	await wait(visual.get_moment(animation))

## The moment before a strong move. It keeps its aura until the move ends.
func gather(seconds: float) -> void:
	aura.show_level(FocusAura3D.COLORS.size())
	flash(Color(1.0, 0.85, 0.4), minf(seconds, GATHER_FLASH))
	visual.play_once(CharacterVisual3D.TAUNT if visual.has(CharacterVisual3D.TAUNT) else CharacterVisual3D.CAST, get_pose())
	await wait(seconds)

func gather_focus() -> void:
	visual.play_once(CharacterVisual3D.TAUNT if visual.has(CharacterVisual3D.TAUNT) else CharacterVisual3D.CAST, get_pose())
	await wait(0.4)

## Goes back to its place.
func finish_action() -> void:
	visual.set_trails(false)
	is_acting = false
	if is_down:
		await return_body()
		return
	if global_position.distance_to(home) > 0.1:
		await go_home()
	else:
		turn_to(home_rotation)
	rest()

## Jumps back without turning its back to the enemy, or runs if its model can't.
func go_home() -> void:
	if not visual.has(CharacterVisual3D.DODGE):
		visual.play(CharacterVisual3D.RUN, 1.4)
		face(home)
		await move_to(home)
		turn_to(home_rotation)
		await wait(TURN_TIME)
		global_rotation.y = home_rotation
		return
	var time := clampf(global_position.distance_to(home) / LEAP_SPEED, LEAP_TIME.x, LEAP_TIME.y)
	visual.play_once(CharacterVisual3D.DODGE, get_pose(), 0.06, visual.get_length(CharacterVisual3D.DODGE) / time)
	turn_to(home_rotation, time)
	if leap_tween:
		leap_tween.kill()
	leap_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	leap_tween.tween_method(func(way: float): visual.position.y = sin(way * PI) * LEAP_HEIGHT, 0.0, 1.0, time)
	await move_to(home, time)
	global_rotation.y = home_rotation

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

func move_to(point: Vector3, time: float = global_position.distance_to(point) / RUN_SPEED) -> void:
	if move_tween:
		move_tween.kill()
	move_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	move_tween.tween_property(self, "global_position", point, time)
	await move_tween.finished

func face(point: Vector3) -> void:
	var way := point - global_position
	if Vector2(way.x, way.z).length() > 0.05:
		turn_to(atan2(way.x, way.z))

## Turns by the shortest way.
func turn_to(yaw: float, time: float = TURN_TIME) -> void:
	if turn_tween:
		turn_tween.kill()
	if absf(angle_difference(global_rotation.y, yaw)) < 0.01:
		global_rotation.y = yaw
		return
	var from := global_rotation.y
	turn_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	turn_tween.tween_method(func(weight: float): global_rotation.y = lerp_angle(from, yaw, weight), 0.0, 1.0, time)
	turn_tween.tween_callback(func(): global_rotation.y = yaw)

## The head follows what another one does. Null looks ahead again, and who sleeps sees nothing.
func watch(other: BattlerView3D) -> void:
	var can_see := other and other != self and not is_down and not is_asleep()
	visual.look_at_node(other.visual if can_see else null)

## Turns around and runs away.
func flee(distance: float = 6.0) -> void:
	if is_down:
		return
	var goal := home - Vector3.BACK.rotated(Vector3.UP, home_rotation) * distance
	face(goal)
	visual.play(CharacterVisual3D.RUN, 1.4)
	await move_to(goal)

## Back in its place after waiting outside.
func step_in() -> void:
	global_position = home
	global_rotation.y = home_rotation
	show()

## Someone who takes a place comes from behind.
func arrive(distance: float = 4.0) -> void:
	global_position -= Vector3.BACK.rotated(Vector3.UP, home_rotation) * distance
	if not is_down:
		visual.play(CharacterVisual3D.RUN, 1.4)
	await move_to(home)
	rest()

## Someone who was looking the other way.
func turn_home() -> void:
	turn_to(home_rotation, ARRIVE_TIME * 0.6)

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
	tint_tween.tween_method(func(amount: float): flash_color = Color(color, amount), 0.6, 0.0, time)

func set_defending(value: bool) -> void:
	pose = CharacterVisual3D.DEFEND if value else CharacterVisual3D.BATTLE_IDLE
	rest()

## [param speed] is less than 1 to see it better. Players stay on the ground, because they can be revived. Enemies disappear.
func die(speed: float = 1.0) -> void:
	is_down = true
	aura.show_level(0)
	pose = CharacterVisual3D.BATTLE_IDLE
	show_condition(0.0, [])
	visual.set_slump(0.0)
	watch(null)
	await wait(visual.play_once(CharacterVisual3D.KO, &"", 0.1, speed) * 0.8)
	if battler is Enemy:
		await fade(1.0, 0.0, DEATH_TIME)
		hide()

func revive() -> void:
	is_down = false
	show()
	visual.set_fade(1.0)
	shadow.strength = SHADOW
	visual.set_slump(slump)
	if not visual.play_once(CharacterVisual3D.GET_UP, get_pose(), 0.1, 1.6):
		rest()

func celebrate() -> void:
	if not is_down:
		pose = CharacterVisual3D.VICTORY
		show_condition(1.0, [])
		rest()

## The tween belongs to this node, so nothing continues after the battle is removed.
func wait(seconds: float) -> void:
	if seconds > 0.0:
		var tween := create_tween()
		tween.tween_interval(seconds)
		await tween.finished
