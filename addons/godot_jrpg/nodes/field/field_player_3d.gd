## The character that the player walks with in a 3D map. It moves relative to the camera, and a stick
## that is only partly pushed walks.
class_name FieldPlayer3D extends CharacterBody3D

## The player moved it, this many metres.
signal walked(distance: float)

## In metres.
const STEP_LENGTH := 0.75
## How far the weapon gets from the player, in metres, and how much faster than in a battle.
const STRIKE_REACH := 2.1
const STRIKE_SPEED := 1.5
## In radians. See [method keep_direction].
const KEPT_ANGLE := 0.45
## How far from deep water the player stops, in metres.
const SHORE_REACH := 0.4
## Steps sound of water where it is deeper than this, in metres.
const WET := 0.04
## The highest step that the player walks up or down, in metres.
const STEP_HEIGHT := 0.36
## How fast the model goes up a step that the body has already climbed: the part of it in each second.
const RISE_SPEED := 14.0
## Falling this far below the last safe place brings the player back to it, in metres.
const DEEPEST_FALL := 25.0
const SAFE_INTERVAL := 0.5

@export var walk_speed: float = 1.7
@export var run_speed: float = 4.6
## How far the stick must be pushed to run.
@export_range(0.0, 1.0, 0.01) var run_threshold: float = 0.75
@export var acceleration: float = 24.0
## How fast the character turns to where it walks.
@export var turn_speed: float = 12.0
## The model. It must face +Z, like glTF characters do. Empty uses the [member Actor.visual] of the
## first player of the party.
@export var model: Node3D
## How far in front of the player the events are found, in metres.
@export var reach: float = 0.8
@export_group("Animations")
@export var idle_animation: StringName = &"idle"
@export var walk_animation: StringName = &"walk"
@export var run_animation: StringName = &"run"
## The speed that each animation was made for. The feet slide when it doesn't match.
@export var walk_animation_speed: float = 1.7
@export var run_animation_speed: float = 4.6
@export var blend_time: float = 0.18
## The parts of each animation when a foot lands, for the sound of the steps.
@export var walk_landings: Array[float] = [0.0, 0.5]
@export var run_landings: Array[float] = [0.17, 0.67]

@onready var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

var animation_player: AnimationPlayer
## Where the player wants to go, even if something is in the way.
var wanted_velocity: Vector3
## Who the model is.
var leader: Player
## A command moves or poses it. See [CharacterMover].
var is_acting: bool = false
## See [method strike].
var is_striking: bool = false
## The part of the current step that is done.
var step: float = 0.0
var footstep: SFX
## The ground of the map, for its water. Null if the map has a model.
var ground: Ground3D
## The part of the animation in the last frame.
var last_moment: float = 0.0
## After a cut to another camera, the stick means the same as before until it moves.
var kept_yaw: float
var kept_input: Vector2 = Vector2.ZERO
## Its [Mount].
var riding: Riding3D
## How far the model still is from the body, after a step.
var rise: float = 0.0
## The last place with a floor below, in case the player falls out of the map.
var safe_place: Vector3
var safe_wait: float = 0.0

func _ready() -> void:
	add_to_group("player")
	ground = Ground3D.find_for(self)
	safe_place = global_position
	riding = Riding3D.new(self)
	add_child(riding)
	if model == null:
		GameManager.party.members_changed.connect(_on_members_changed)
		show_leader()
	else:
		set_model(model)

## Looks like the first of the party who has a [member Actor.visual].
func show_leader() -> void:
	for player in GameManager.party.players:
		if player.visual:
			if leader and leader.equipment_changed.is_connected(show_equipment):
				leader.equipment_changed.disconnect(show_equipment)
			leader = player
			leader.equipment_changed.connect(show_equipment)
			var new_model: Node3D = player.visual.instantiate()
			add_child(new_model)
			if model:
				new_model.rotation = model.rotation
				model.queue_free()
			set_model(new_model)
			show_equipment()
			return
	push_error("[FieldPlayer3D] Nobody in the party has a visual.")

func show_equipment() -> void:
	if leader and model is CharacterVisual3D:
		model.show_equipment(leader.equip)

func set_model(new_model: Node3D) -> void:
	model = new_model
	animation_player = model.find_child("AnimationPlayer") as AnimationPlayer
	riding.seat_model()
	update_animation()

func _on_members_changed() -> void:
	if GameManager.party.players[0] != leader:
		show_leader()

func _physics_process(delta: float) -> void:
	if riding.is_busy():
		rise = 0.0
		velocity = Vector3.ZERO
		wanted_velocity = Vector3.ZERO
		return
	if is_acting:
		if not GameManager.can_act or CharacterMover.is_walking(self):
			settle(delta)
			velocity = Vector3.ZERO
			wanted_velocity = Vector3.ZERO
			return
		is_acting = false
	var input := Vector2.ZERO
	if GameManager.can_act and not is_striking and not SceneFlow.is_changing:
		input = Input.get_vector("left", "right", "up", "down")
	var target := get_camera_direction(input) * get_target_speed(input)
	if riding.is_on():
		target = riding.steer(target, delta)
	wanted_velocity = target
	var flat := Vector3(velocity.x, 0.0, velocity.z).move_toward(target, acceleration * delta)
	velocity = Vector3(flat.x, 0.0 if is_on_floor() else velocity.y - gravity * delta, flat.z)
	if ground:
		velocity = ground.keep_dry(global_position, velocity, SHORE_REACH)
	var before := global_position
	var was_on_floor := is_on_floor()
	var has_climbed := climb_step(delta)
	var after_step := global_position
	move_and_slide()
	if has_climbed:
		# The next step stops the body in the same moment, and nobody stops at each one.
		velocity = Vector3(flat.x, 0.0, flat.z).limit_length(run_speed)
	if was_on_floor and is_on_floor():
		follow_steps(global_position - after_step)
	settle(delta)
	keep_safe(delta)
	if target:
		count_steps(Vector2(global_position.x - before.x, global_position.z - before.z).length())

	if target:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(target.x, target.z), 1.0 - exp(-turn_speed * delta))
	update_animation()

# --- Steps ---
## A capsule only slides over the lowest ones, so this lifts it on top of what is in the way, if it can stand there.
## Returns whether it did.
func climb_step(delta: float) -> bool:
	var way := Vector3(velocity.x, 0.0, velocity.z) * delta
	if not is_on_floor() or wanted_velocity.is_zero_approx() or way.is_zero_approx():
		return false
	var hit := PhysicsTestMotionResult3D.new()
	if not test_step(global_transform, way, hit) or hit.get_collision_normal().angle_to(Vector3.UP) <= floor_max_angle:
		return false
	# Straight to the step, even if the player goes past it.
	var ahead := -hit.get_collision_normal()
	ahead.y = 0.0
	ahead = ahead.normalized()
	if ahead.dot(way.normalized()) < 0.2:
		return false
	var place := global_transform
	test_step(place, Vector3.UP * STEP_HEIGHT, hit)
	place.origin += hit.get_travel()
	# Far enough to stand on the edge with the round part of the body.
	var body := riding.get_shape()
	var needed := (body.radius if body else 0.35) * (1.0 - sin(floor_max_angle)) + 0.05
	# The next step can be in the way already.
	place.origin += hit.get_travel() if test_step(place, ahead * needed, hit) else ahead * needed
	if not test_step(place, Vector3.DOWN * STEP_HEIGHT, hit) or hit.get_collision_normal().angle_to(Vector3.UP) > floor_max_angle:
		return false
	place.origin += hit.get_travel()
	if place.origin.y <= global_position.y + 0.01:
		return false
	add_rise(global_position.y - place.origin.y)
	global_position = place.origin
	return true

func test_step(from: Transform3D, motion: Vector3, result: PhysicsTestMotionResult3D) -> bool:
	var parameters := PhysicsTestMotionParameters3D.new()
	parameters.from = from
	parameters.motion = motion
	return PhysicsServer3D.body_test_motion(get_rid(), parameters, result)

## A step down is a jump too. No slope is as steep as that.
func follow_steps(moved: Vector3) -> void:
	if absf(moved.y) > Vector2(moved.x, moved.z).length() * tan(floor_max_angle) + 0.02:
		add_rise(-moved.y)

## The body jumps on a step, and the model follows it smoothly.
func add_rise(height: float) -> void:
	rise = clampf(rise + height, -STEP_HEIGHT, STEP_HEIGHT)

func settle(delta: float) -> void:
	if rise == 0.0:
		return
	rise = 0.0 if absf(rise) < 0.005 else rise * exp(-RISE_SPEED * delta)
	# A mount carries the model, and follows this by itself.
	if not riding.is_on():
		model.position.y = rise

## Nobody falls forever through a hole of the map.
func keep_safe(delta: float) -> void:
	safe_wait -= delta
	if is_on_floor() and safe_wait <= 0.0:
		safe_wait = SAFE_INTERVAL
		var query := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.5, global_position + Vector3.DOWN * 0.3, 1)
		if get_world_3d().direct_space_state.intersect_ray(query):
			safe_place = global_position
	elif global_position.y < safe_place.y - DEEPEST_FALL:
		push_warning("[FieldPlayer3D] The player fell out of the map, and goes back to %s." % safe_place)
		global_position = safe_place
		velocity = Vector3.ZERO
		reset_physics_interpolation()
		Fade.fade_in(0.5)

func count_steps(distance: float) -> void:
	step += distance / STEP_LENGTH
	if step >= 1.0:
		GameManager.steps_walked += int(step)
		for member in GameManager.party.get_members():
			member.walk(int(step))
	step = fposmod(step, 1.0)
	walked.emit(distance)

## Uses an event instead of polling, so the press that closes a dialogue doesn't open it again.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("action") and GameManager.can_act and not SceneFlow.is_changing:
		var map_event := find_event()
		if map_event:
			get_viewport().set_input_as_handled()
			riding.use(map_event)
		elif can_strike():
			get_viewport().set_input_as_handled()
			strike()
	elif InputMap.has_action(Pickpocket.ACTION) and event.is_action_pressed(Pickpocket.ACTION) and GameManager.can_act and not SceneFlow.is_changing \
			and not riding.is_on() and not riding.is_busy():
		var person := find_event() as NPC3D
		if person and person.can_be_robbed():
			get_viewport().set_input_as_handled()
			person.rob(self)

## Only where there are enemies to hit.
func can_strike() -> bool:
	return not is_striking and not is_acting and not riding.is_on() and not riding.is_busy() and model is CharacterVisual3D and model.has(CharacterVisual3D.ATTACK) \
			and get_tree().get_nodes_in_group("foe").any(func(foe: Encounter3D): return foe.is_present)

## Swings the weapon. An [Encounter3D] that gets it starts the battle surprised.
func strike() -> void:
	is_striking = true
	var visual := model as CharacterVisual3D
	visual.set_trails(true)
	var length := visual.play_once(CharacterVisual3D.ATTACK, idle_animation, 0.05, STRIKE_SPEED)
	var moment := visual.get_moment(CharacterVisual3D.ATTACK) / STRIKE_SPEED
	await wait(moment * 0.7)
	Audio.play_sfx(Audio.sounds.miss)
	await wait(moment * 0.3)
	var foe := find_foe()
	if foe:
		foe.be_struck(self)
	await wait(maxf(length - moment, 0.0) * 0.6)
	# The leader could change meanwhile.
	if is_instance_valid(visual):
		visual.set_trails(false)
	is_striking = false

func wait(seconds: float) -> void:
	var tween := create_tween()
	tween.tween_interval(seconds)
	await tween.finished

## The closest enemy that the weapon reaches.
func find_foe() -> Encounter3D:
	var closest: Encounter3D = null
	for foe: Encounter3D in get_tree().get_nodes_in_group("foe"):
		var way := foe.global_position - global_position
		if absf(way.y) > 1.5 or not foe.can_start():
			continue
		way.y = 0.0
		var far := way.length()
		if far < STRIKE_REACH and (far < 0.6 or way.normalized().dot(get_facing()) > 0.35) \
				and (closest == null or far < global_position.distance_to(closest.global_position)):
			closest = foe
	return closest

## The closest event in front of the player that waits for the action button.
func find_event() -> MapEvent3D:
	var sphere := SphereShape3D.new()
	sphere.radius = 0.5
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = sphere
	query.transform.origin = global_position + Vector3.UP * 0.8 + get_facing() * reach
	query.collision_mask = MapEvent3D.EVENT_LAYER
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var closest: MapEvent3D = null
	for hit in get_world_3d().direct_space_state.intersect_shape(query):
		var map_event := hit.collider as MapEvent3D
		if map_event and map_event.trigger == MapEvent3D.Trigger.ACTION and map_event.can_start():
			if closest == null or global_position.distance_squared_to(map_event.global_position) < global_position.distance_squared_to(closest.global_position):
				closest = map_event
	return closest

func look_towards(direction: Vector3) -> void:
	model.rotation.y = atan2(direction.x, direction.z)

func get_target_speed(input: Vector2) -> float:
	if input.is_zero_approx():
		return 0.0
	var mount := riding.get_mount()
	if input.length() < run_threshold or Input.is_action_pressed("walk"):
		return mount.walk_speed if mount else walk_speed
	return mount.run_speed if mount else run_speed

## Turns the input into a direction on the ground, as seen from the current camera.
func get_camera_direction(input: Vector2) -> Vector3:
	if kept_input:
		if input.length() > 0.2 and absf(input.angle_to(kept_input)) < KEPT_ANGLE:
			return Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, kept_yaw).normalized()
		kept_input = Vector2.ZERO
	var yaw := get_camera_yaw()
	return Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, yaw).normalized()

func get_camera_yaw() -> float:
	var camera := get_viewport().get_camera_3d()
	return camera.global_rotation.y if camera else 0.0

## Called before the camera changes, so the player doesn't turn around.
func keep_direction() -> void:
	if not kept_input:
		kept_yaw = get_camera_yaw()
	kept_input = Input.get_vector("left", "right", "up", "down")

## Where the model looks at.
func get_facing() -> Vector3:
	return model.global_basis.z.normalized()

func update_animation() -> void:
	if animation_player == null or is_striking:
		return
	var speed := Vector2(get_real_velocity().x, get_real_velocity().z).length()
	if riding.is_on():
		riding.follow(speed)
		return
	if speed < 0.2:
		play(idle_animation, 1.0)
	elif speed < (walk_speed + run_speed) / 2.0:
		play(walk_animation, speed / walk_animation_speed)
	else:
		play(run_animation, speed / run_animation_speed)
	play_footsteps()

## Heard when a foot of the animation lands.
func play_footsteps() -> void:
	var animation := animation_player.current_animation
	if animation == String(idle_animation) or animation_player.current_animation_length <= 0.0:
		last_moment = -1.0
		return
	var moment := animation_player.current_animation_position / animation_player.current_animation_length
	if has_landed(walk_landings if animation == String(walk_animation) else run_landings, last_moment, moment):
		Audio.play_sfx(get_footstep(), -5.0 if animation == String(walk_animation) else 0.0)
	last_moment = moment

## Whether one of the landings is between two parts of an animation that repeats.
static func has_landed(landings: Array[float], before: float, now: float) -> bool:
	return before >= 0.0 and now != before and landings.any(func(landing: float):
		return fposmod(landing - before, 1.0) <= fposmod(now - before, 1.0))

func get_footstep() -> SFX:
	if ground and Audio.sounds.wade and ground.get_depth_of(global_position) > WET:
		return Audio.sounds.wade
	return footstep if footstep else Audio.sounds.footstep

func play(animation: StringName, speed: float) -> void:
	if animation_player.current_animation != animation:
		animation_player.play(animation, blend_time)
	animation_player.speed_scale = speed
