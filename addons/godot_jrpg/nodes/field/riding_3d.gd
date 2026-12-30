## The [Mount] of the player on a map: it comes when it is called, carries them, and waits where they got off. The
## [FieldPlayer3D] makes it, and still moves by itself.
class_name Riding3D extends Node3D

enum State {ON_FOOT, BUSY, RIDING}

const ACTION := &"mount"
## In metres. It comes from this far, and leaves when the player walks this far from it.
const CALL_DISTANCE := 11.0
const WAIT_DISTANCE := 30.0
const ARRIVE_SPEED := 11.0
## To get on and off.
const HOP_TIME := 0.3
const HOP_HEIGHT := 0.5
const FADE_TIME := 0.35
## How far beside the player it stops, and how far beside it the player gets off, in metres.
const BESIDE := 1.0
## The space that it needs: the radius of the body of the player while they ride.
const RADIUS := 0.55
const HINT_TIME := 1.4
## The slower it goes, the faster it turns: this many times when it stands.
const TURN_ON_THE_SPOT := 1.8
## It speeds up and stops slower than a person, in metres per second each second.
const ACCELERATION := 13.0
## It has to go this part of its speed to knock over anybody.
const TRAMPLE_SPEED := 0.6
const TILT_SPEED := 6.0

var player: FieldPlayer3D
var state: State = State.ON_FOOT
## What it looks like, on the map or below the player. Null while it isn't there.
var visual: MountVisual3D
## The map lets it come.
var is_allowed: bool = true
var work: Tween
var hint: FloatingText3D
var hint_tween: Tween
## Up or down with the ground, in radians.
var tilt: float = 0.0
var last_moment: float = -1.0
var foot_radius: float
var foot_acceleration: float

func _init(_player: FieldPlayer3D) -> void:
	player = _player
	name = "Riding"

func _ready() -> void:
	hint = FloatingText3D.new()
	add_child(hint)
	var collision := player.get_node_or_null("Collision") as CollisionShape3D
	if collision:
		# The one of the scene is shared with the next maps.
		collision.shape = collision.shape.duplicate()
	var body := get_shape()
	foot_radius = body.radius if body else 0.35
	foot_acceleration = player.acceleration

func is_on() -> bool:
	return state == State.RIDING

## Coming, or getting on or off.
func is_busy() -> bool:
	return state == State.BUSY

## The one that carries the player now, or null.
func get_mount() -> Mount:
	return GameManager.party.mount if is_on() else null

func get_encounter_rate() -> float:
	return get_mount().encounter_rate if get_mount() else 1.0

func _unhandled_input(event: InputEvent) -> void:
	if not InputMap.has_action(ACTION) or not event.is_action_pressed(ACTION) or not can_change():
		return
	get_viewport().set_input_as_handled()
	if is_on():
		get_off()
	elif GameManager.party.mount:
		call_mount()

func can_change() -> bool:
	return GameManager.can_act and not SceneFlow.is_changing and not is_busy() and not player.is_acting and not player.is_striking

## Whoever arrived riding goes on, if this map lets them.
func start_on_map(_is_allowed: bool) -> void:
	is_allowed = _is_allowed
	if GameManager.party.is_riding and GameManager.party.mount and is_allowed:
		show_visual(player.global_position, player.model.rotation.y)
		sit()
	else:
		GameManager.party.is_riding = false

func _physics_process(_delta: float) -> void:
	if state == State.ON_FOOT and visual and visual.global_position.distance_to(player.global_position) > WAIT_DISTANCE:
		leave()

# --- Coming ---
func call_mount() -> void:
	if not is_allowed:
		say(tr("Not here"))
		return
	var place: Variant = find_place()
	if place == null:
		say(tr("There is no room"))
		return
	state = State.BUSY
	var mount: Mount = GameManager.party.mount
	if mount.call_sound:
		Audio.play_sfx(mount.call_sound)
	player.play(player.idle_animation, 1.0)
	var from: Vector3 = visual.global_position if visual else find_start(place)
	if visual == null or not is_free(visual.global_position, place):
		if visual:
			visual.queue_free()
			from = find_start(place)
		var way: Vector3 = place - from
		show_visual(from, atan2(way.x, way.z) if way.length() > 0.5 else player.model.rotation.y)
		visual.set_fade(0.0)
		create_tween().tween_method(visual.set_fade, 0.0, 1.0, FADE_TIME)
	last_moment = -1.0
	work = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	work.tween_method(come.bind(from, place, visual.rotation.y), 0.0, 1.0, maxf(from.distance_to(place) / ARRIVE_SPEED, FADE_TIME))
	work.tween_callback(func(): visual.play_speed(0.0))
	add_hop(player.global_position, place)
	work.tween_callback(sit)

func come(weight: float, from: Vector3, to: Vector3, first_yaw: float) -> void:
	var point: Vector3 = from.lerp(to, weight)
	visual.global_position = CharacterMover.get_ground(self, point)
	var way := to - from
	way.y = 0.0
	if way.length() > 0.5:
		# It ends looking like the player.
		var ahead := lerp_angle(first_yaw, atan2(way.x, way.z), minf(weight * 4.0, 1.0))
		visual.rotation.y = lerp_angle(ahead, player.model.rotation.y, smoothstep(0.7, 1.0, weight))
		visual.play_speed(ARRIVE_SPEED if weight < 0.85 else visual.walk_animation_speed)
		play_hooves()

## The place beside the player where it stops, or null.
func find_place() -> Variant:
	var ahead := player.get_facing()
	var side := ahead.cross(Vector3.UP)
	var sides: Array[Vector3] = [side, -side, -ahead, ahead]
	if visual:
		# From where it waits.
		sides.sort_custom(func(a: Vector3, b: Vector3):
			return visual.global_position.distance_squared_to(player.global_position + a) < visual.global_position.distance_squared_to(player.global_position + b))
	for direction in sides:
		var place := find_floor(player.global_position + direction * BESIDE)
		if can_stand(place, RADIUS) and is_free(player.global_position, place):
			return place
	return player.global_position if can_stand(player.global_position, RADIUS) else null

## The furthest place from where it can run to the player. It rather comes from behind the camera.
func find_start(place: Vector3) -> Vector3:
	var back := Vector3.BACK.rotated(Vector3.UP, player.get_camera_yaw())
	var best := place
	for angle: float in [0.6, -0.6, 0.0, 1.5, -1.5, 2.4, -2.4]:
		var direction := back.rotated(Vector3.UP, angle)
		var length := 0.0
		var last := place
		while length < CALL_DISTANCE:
			var next := find_floor(last + direction)
			if not is_free(last, next) or player.ground and player.ground.is_deep_at(next):
				break
			last = next
			length += 1.0
		if best.distance_to(place) < last.distance_to(place) - 0.5:
			best = last
	return best

func show_visual(point: Vector3, yaw: float) -> void:
	visual = GameManager.party.mount.visual.instantiate() as MountVisual3D
	visual.top_level = true
	add_child(visual)
	visual.global_position = point
	visual.rotation = Vector3(0.0, yaw, 0.0)
	var shadow := BlobShadow3D.new()
	shadow.radius = 1.05
	shadow.strength = 0.45
	visual.add_child(shadow)
	visual.reset_physics_interpolation()
	tilt = 0.0

# --- Getting on and off ---
## The player jumps from one point to another. The saddle is where [method seat_model] puts them.
func add_hop(from: Vector3, to: Vector3, is_getting_on: bool = true) -> void:
	work.tween_method(func(weight: float):
		player.global_position = from.lerp(to, weight)
		var up := get_seat_height()
		player.model.position.y = up * (weight if is_getting_on else 1.0 - weight) + sin(weight * PI) * HOP_HEIGHT, 0.0, 1.0, HOP_TIME)

## How far the feet of the rider would be above the ground.
func get_seat_height() -> float:
	return visual.get_seat().y - visual.global_position.y - get_hips_height()

func get_hips_height() -> float:
	return player.model.get_hips_height() if player.model is CharacterVisual3D else 0.0

func sit() -> void:
	state = State.RIDING
	GameManager.party.is_riding = true
	set_body(RADIUS, ACCELERATION)
	seat_model()
	follow(0.0)

## Also when another member of the party becomes the leader.
func seat_model() -> void:
	if is_on() and player.model is CharacterVisual3D:
		player.model.set_riding(true)
		place_rider()

## With [param done], something waits until the player stands on the ground.
func get_off(done: Callable = Callable()) -> void:
	var place: Variant = find_way_off()
	if place == null:
		# It makes room by leaving.
		stand_up()
		leave()
		if done:
			done.call()
		return
	var from := player.global_position
	stand_up()
	state = State.BUSY
	visual.play_speed(0.0)
	player.model.position.y = get_seat_height()
	player.play(player.idle_animation, 1.0)
	work = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	add_hop(from, place, false)
	work.tween_callback(func():
		player.model.position.y = 0.0
		state = State.ON_FOOT
		if done:
			done.call())

func find_way_off() -> Variant:
	var ahead := player.get_facing()
	var side := ahead.cross(Vector3.UP)
	for direction: Vector3 in [-side, side, -ahead * 1.3]:
		var place := find_floor(player.global_position + direction * BESIDE)
		if can_stand(place, foot_radius) and is_free(player.global_position, place):
			return place
	return null

func stand_up() -> void:
	state = State.ON_FOOT
	GameManager.party.is_riding = false
	set_body(foot_radius, foot_acceleration)
	player.model.position = Vector3.ZERO
	player.model.rotation.x = 0.0
	if visual:
		visual.rotation.x = 0.0
	player.velocity = Vector3.ZERO
	if player.model is CharacterVisual3D:
		player.model.set_riding(false)

## For the events, which move the player and need them on foot.
func stop_now() -> void:
	if state == State.ON_FOOT:
		return
	if work:
		work.kill()
	stand_up()
	leave()

## Fades out.
func leave() -> void:
	if visual == null:
		return
	var old := visual
	visual = null
	var tween := old.create_tween()
	tween.tween_method(old.set_fade, 1.0, 0.0, FADE_TIME)
	tween.tween_callback(old.queue_free)

## Uses something of the map. Nobody talks from a saddle.
func use(event: MapEvent3D) -> void:
	if is_on() and not event.keeps_mount:
		get_off(func():
			if is_instance_valid(event):
				event.start(player))
	elif not is_busy():
		event.start(player)

# --- Riding ---
## A mount goes where it looks, so it turns in a curve. Returns the velocity that it wants.
func steer(wanted: Vector3, delta: float) -> Vector3:
	if wanted.is_zero_approx():
		return wanted
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	var turn := deg_to_rad(get_mount().turn_speed) * lerpf(TURN_ON_THE_SPOT, 1.0, clampf(speed / get_mount().run_speed, 0.0, 1.0))
	var yaw := rotate_toward(player.model.rotation.y, atan2(wanted.x, wanted.z), turn * delta)
	player.model.rotation.y = yaw
	var ahead := Vector3(sin(yaw), 0.0, cos(yaw))
	return ahead * wanted.length() * clampf(ahead.dot(wanted.normalized()), 0.12, 1.0)

## After the player moved.
func follow(speed: float) -> void:
	visual.global_position = player.global_position + Vector3.UP * player.rise
	tilt = lerpf(tilt, get_slope(), 1.0 - exp(-TILT_SPEED * get_physics_process_delta_time()))
	visual.rotation = Vector3(tilt, player.model.rotation.y, 0.0)
	visual.play_speed(speed)
	play_hooves()
	place_rider()

func place_rider() -> void:
	if visual == null:
		return
	var seat := visual.get_seat() - player.global_position
	player.model.position = seat - Vector3.UP * get_hips_height()
	player.model.rotation.x = tilt * 0.5
	if player.model is CharacterVisual3D and player.model.rider_pose:
		player.model.play(CharacterVisual3D.IDLE)

func get_slope() -> float:
	var ahead := player.get_facing()
	ahead.y = 0.0
	ahead = ahead.normalized() * 0.6
	var front := CharacterMover.get_ground(self, player.global_position + ahead).y
	var back := CharacterMover.get_ground(self, player.global_position - ahead).y
	return clampf(-atan2(front - back, 1.2), -0.5, 0.5)

func play_hooves() -> void:
	var animations := visual.animation_player
	var landings := visual.get_landings()
	if animations == null or landings.is_empty() or animations.current_animation_length <= 0.0:
		last_moment = -1.0
		return
	var moment := animations.current_animation_position / animations.current_animation_length
	if FieldPlayer3D.has_landed(landings, last_moment, moment):
		var sound: SFX = GameManager.party.mount.hoof_sound
		if player.ground and Audio.sounds.wade and player.ground.get_depth_of(visual.global_position) > FieldPlayer3D.WET:
			sound = Audio.sounds.wade
		Audio.play_sfx(sound if sound else player.get_footstep())
	last_moment = moment

## Whether it knocks over these enemies instead of starting a battle.
func can_trample(foe: Encounter3D) -> bool:
	if not is_on() or foe.trample == Encounter3D.Trample.NEVER:
		return false
	if Vector2(player.velocity.x, player.velocity.z).length() < get_mount().run_speed * TRAMPLE_SPEED:
		return false
	return foe.trample == Encounter3D.Trample.ALWAYS or foe.is_weak(get_mount())

# --- The space around ---
func get_shape() -> CapsuleShape3D:
	var collision := player.get_node_or_null("Collision") as CollisionShape3D
	return collision.shape as CapsuleShape3D if collision else null

func set_body(radius: float, acceleration: float) -> void:
	player.acceleration = acceleration
	var body := get_shape()
	if body:
		body.radius = radius

func find_floor(point: Vector3) -> Vector3:
	return CharacterMover.get_ground(self, Vector3(point.x, player.global_position.y, point.z))

## Whether a body with this radius has room, and dry ground on the height of the player.
func can_stand(point: Vector3, radius: float) -> bool:
	if absf(point.y - player.global_position.y) > 0.7 or player.ground and player.ground.is_deep_at(point):
		return false
	var capsule := CapsuleShape3D.new()
	capsule.radius = radius
	capsule.height = 1.7
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	# A bit higher, so it doesn't touch a slope.
	query.transform.origin = point + Vector3.UP * (0.85 + 0.35)
	query.collision_mask = player.collision_mask
	query.exclude = [player.get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

## Nothing of the map is between two points.
func is_free(from: Vector3, to: Vector3) -> bool:
	var up := Vector3.UP * 0.7
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from + up, to + up, 1)).is_empty()

## Tells the player why it doesn't come.
func say(text: String) -> void:
	Audio.play_sfx(Audio.sounds.denied)
	hint.text = text
	hint.position = Vector3.UP * 2.1
	hint.show()
	if hint_tween:
		hint_tween.kill()
	hint_tween = create_tween()
	hint_tween.tween_interval(HINT_TIME)
	hint_tween.tween_callback(hint.hide)
