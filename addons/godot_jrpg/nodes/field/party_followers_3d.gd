## The other members of the party, who walk behind the player of a [Map3D]. They follow its steps, so they
## need no paths, and they never block anybody. They disappear while the camera of the scenes is used,
## because an event places its own characters.
class_name PartyFollowers3D extends Node3D

## How far behind the player and how far to the side each one walks, in metres. The middle stays free, so the
## player sees the way. The ones after these repeat them, further back.
const PLACES: Array[Vector2] = [Vector2(0.85, 0.8), Vector2(1.35, -0.8), Vector2(2.2, 0.95), Vector2(2.7, -0.95)]
const NEXT_PLACES := 2.7
const STEP := 0.12
## A longer jump of the player isn't walking.
const TELEPORT := 1.5
const FOLLOW_SPEED := 9.0
const TURN_SPEED := 10.0
const FADE_SPEED := 4.0
## Nearer to the camera than this they are only partly seen, in metres.
const CAMERA_DISTANCE := 2.2
const WALL_MARGIN := 0.35

class Follower:
	var member: Player
	var visual: CharacterVisual3D
	var shadow: BlobShadow3D
	## See [constant PLACES].
	var distance: float
	var side: float
	var fade: float = 0.0
	var is_walking: bool = false

@export var player: FieldPlayer3D
## At most this many follow. The members of the reserve go last.
@export_range(1, 7) var limit: int = 3

var followers: Array[Follower] = []
## Where the player walked, from the oldest point to the newest one.
var trail: Array[Vector3] = []
## They look at the player. See [PartyChat].
var is_talking: bool = false

func _ready() -> void:
	GameManager.party.members_changed.connect(update_members)
	update_members()
	reset_trail()

func update_members() -> void:
	var members: Array[Player] = []
	for member in GameManager.party.get_members():
		if member.visual and member != player.leader and members.size() < limit:
			members.append(member)
	if members == get_members():
		return
	for follower in followers:
		follower.member.equipment_changed.disconnect(_on_equipment_changed)
		follower.visual.queue_free()
	followers.clear()
	for member in members:
		add_follower(member)
	if trail:
		place_all()

func get_members() -> Array[Player]:
	var members: Array[Player] = []
	for follower in followers:
		members.append(follower.member)
	return members

## The model of someone who can be seen now, or null.
func get_visual(member: Player) -> CharacterVisual3D:
	for follower in followers:
		if follower.member == member and follower.visual.visible:
			return follower.visual
	return null

func get_first_visual() -> CharacterVisual3D:
	return followers[0].visual if followers and followers[0].visual.visible else null

func add_follower(member: Player) -> void:
	var follower := Follower.new()
	follower.member = member
	var place := PLACES[followers.size() % PLACES.size()]
	follower.distance = place.x + NEXT_PLACES * floori(float(followers.size()) / PLACES.size())
	follower.side = place.y
	follower.visual = member.visual.instantiate()
	follower.visual.top_level = true
	follower.visual.visible = false
	add_child(follower.visual)
	follower.visual.show_equipment(member.equip)
	follower.shadow = BlobShadow3D.new()
	follower.visual.add_child(follower.shadow)
	followers.append(follower)
	member.equipment_changed.connect(_on_equipment_changed)

func _on_equipment_changed() -> void:
	for follower in followers:
		follower.visual.show_equipment(follower.member.equip)
		# The new things have their own materials.
		follower.visual.set_fade(follower.fade)

# --- The trail ---
## Starts behind the player, up to the first wall.
func reset_trail() -> void:
	var here := player.global_position
	var back := -player.get_facing()
	back.y = 0.0
	var length := get_free_length(here, back.normalized(), get_length())
	trail.clear()
	for i in range(ceili(length / STEP), -1, -1):
		trail.append(CharacterMover.get_ground(self, here + back.normalized() * minf(i * STEP, length)))
	place_all()

func get_length() -> float:
	return followers.back().distance if followers else 0.0

## How far something can go from a point without going through a wall.
func get_free_length(from: Vector3, direction: Vector3, distance: float) -> float:
	var start := from + Vector3.UP * 0.7
	var query := PhysicsRayQueryParameters3D.create(start, start + direction * (distance + WALL_MARGIN), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return maxf(start.distance_to(hit.position) - WALL_MARGIN, 0.0) if hit else distance

func extend_trail() -> void:
	var here := player.global_position
	var distance: float = trail.back().distance_to(here)
	if distance > TELEPORT:
		reset_trail()
	elif distance >= STEP:
		trail.append(here)
		while trail.size() * STEP > get_length() + 1.0 and trail.size() > 2:
			trail.pop_front()

## The place of a follower and the direction of the steps there. Its [code]length[/code] is less than what was
## asked when the player hasn't walked that far.
func get_place(distance: float, side: float) -> Dictionary:
	var point := player.global_position
	var way := player.get_facing()
	var walked := 0.0
	for i in range(trail.size() - 1, -1, -1):
		var length := point.distance_to(trail[i])
		if length > 0.001:
			way = (point - trail[i]) / length
		if walked + length >= distance:
			point = point.lerp(trail[i], (distance - walked) / length)
			walked = distance
			break
		walked += length
		point = trail[i]
	way.y = 0.0
	var across := way.normalized().cross(Vector3.UP) * signf(side)
	var free := get_free_length(point, across, absf(side)) if across else 0.0
	var ground := Ground3D.find_for(self)
	if ground and ground.is_deep_at(point + across * free):
		# The player walked there, so the middle is dry.
		free = 0.0
	return {point = point + across * free, way = way.normalized(), length = walked}

# --- Moving ---
func _physics_process(delta: float) -> void:
	extend_trail()
	for follower in followers:
		move(follower, get_place(follower.distance, follower.side), delta)

func place_all() -> void:
	for follower in followers:
		var place := get_place(follower.distance, follower.side)
		var visual := follower.visual
		visual.global_position = CharacterMover.get_ground(self, place.point)
		if place.way:
			visual.global_rotation.y = atan2(place.way.x, place.way.z)
		visual.reset_physics_interpolation()

func move(follower: Follower, place: Dictionary, delta: float) -> void:
	var visual := follower.visual
	var before := visual.global_position
	var goal := before.lerp(place.point, 1.0 - exp(-FOLLOW_SPEED * delta))
	goal.y = move_toward(before.y, CharacterMover.get_ground(self, goal).y, CharacterMover.STEP_SPEED * delta)
	visual.global_position = goal
	var way := Vector2(goal.x - before.x, goal.z - before.z)
	var speed := way.length() / delta
	if speed > 0.3:
		visual.global_rotation.y = lerp_angle(visual.global_rotation.y, atan2(way.x, way.y), 1.0 - exp(-TURN_SPEED * delta))
	visual.look_at_node(player if is_talking else null)
	if speed < 0.3:
		# Only once, because they can make a gesture while they talk.
		if follower.is_walking:
			visual.play(CharacterVisual3D.IDLE)
	elif speed < (player.walk_speed + player.run_speed) / 2.0:
		visual.play(CharacterVisual3D.WALK, speed / CharacterMover.WALK_SPEED)
	else:
		visual.play(CharacterVisual3D.RUN, speed / CharacterMover.RUN_SPEED)
	follower.is_walking = speed >= 0.3
	show_faded(follower, move_toward(follower.fade, get_fade(follower, place.length), FADE_SPEED * delta))

func show_faded(follower: Follower, fade: float) -> void:
	if fade == follower.fade:
		return
	follower.fade = fade
	follower.visual.visible = fade > 0.0
	follower.visual.set_fade(fade)
	follower.shadow.strength = 0.7 * fade

## Hidden during the scenes, while the player rides and inside the player, and partly seen in front of the camera.
func get_fade(follower: Follower, length: float) -> float:
	var map := get_parent() as Map3D
	if length < follower.distance * 0.6 or player.riding.is_on() or map and map.scene_camera.is_active:
		return 0.0
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return 1.0
	var near := camera.global_position.distance_to(follower.visual.global_position + Vector3.UP)
	return clampf(remap(near, CAMERA_DISTANCE * 0.5, CAMERA_DISTANCE, 0.0, 1.0), 0.0, 1.0)
