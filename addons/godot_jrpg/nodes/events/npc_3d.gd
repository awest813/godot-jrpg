## Someone who lives on a map. They can walk around, make gestures, look at the player, say something when the
## player passes by, and show that they have news. What they do when the player talks to them are the
## [member MapEvent3D.commands].
##
## Use [code]npc_3d.tscn[/code], with a [CharacterVisual3D] below it.
class_name NPC3D extends MapEvent3D

enum Movement {
	## Stays in its place.
	STILL,
	## Walks around its place, up to [member distance].
	WANDER,
	## Goes to each marker of [member route], and starts over after the last one.
	ROUTE,
}

## Who walks stops when the player is this near, in metres, to be easy to talk to.
const COMPANY := 1.7
## Who is pushed for a moment steps aside, so nobody closes a street.
const PUSH_DISTANCE := 1.15
const PUSH_TIME := 0.35
const STEP_ASIDE := 1.3
const TURN_SPEED := 8.0
## After this long behind something, they go to the next place, in seconds.
const PATIENCE := 2.5
const REMARK_TIME := 3.5
## Between two remarks, in seconds.
const REMARK_PAUSE := 10.0
const MARK := "!"
## With its type, because the editor only knows the value of a constant.
const NOTHING: PackedStringArray = []
const MARK_COLOR := Color(1.0, 0.82, 0.25)

@export_group("Movement")
@export var movement: Movement = Movement.STILL
## Who goes faster than 3 runs.
@export var walk_speed: float = 1.2
## For [constant WANDER], in metres.
@export var distance: float = 3.0
## For [constant ROUTE]. They go in a straight line, so put a marker on each corner.
@export var route: Array[Marker3D] = []
## How long they stand in each place, in seconds.
@export var pause_min: float = 1.5
@export var pause_max: float = 5.0
@export_group("Day")
## Where they are at each hour, and what they do. Without any, they are always here. With one or more, each
## lasts until the next one, and the last one of the day until the first one of the next day.
@export var routines: Array[NPCRoutine] = []
@export_group("Life")
## Animations of the model that they play now and then while they stand.
@export var gestures: Array[StringName] = []
## Seconds between two gestures, more or less.
@export var gesture_pause: float = 7.0
## They look at the player from this far, in metres. 0 is never.
@export var notice_distance: float = 3.5
## Said over the head, one each time that the player passes by.
@export_multiline var remarks: PackedStringArray = NOTHING
@export var remark_distance: float = 4.0
## While it is true, a mark over the head tells that there is something new to hear.
@export var news: Condition

@export_group("Bond")
## The hero can get closer to them. Use the command "Spend time with someone" to talk about it.
@export var bond: Bond
@export_group("Pockets")
## What a thief of the party can take, each one once in the whole game. The chance is the one from the front and by day.
## See [Pickpocket].
@export var pockets: Array[Loot] = []
## What they say when they notice it.
@export_multiline var caught_text: String = "Hey! Get your hand out of there!"
## What happens after that, if something does.
@export var caught_commands: CommandList

var home: Vector3
## Where the person stands in the map.
var own_place: Transform3D
var routine: NPCRoutine
## What is left to walk to the place of [member routine].
var way: Array[Vector3] = []
## Behind a door.
var is_inside: bool = false
var goal: Vector3
var next_point: int = 0
var pause: float = 0.0
var is_walking: bool = false
var is_stepping_aside: bool = false
var blocked_time: float = 0.0
var pushed_time: float = 0.0
var gesture_wait: float = 0.0
var remark_wait: float = 0.0
var next_remark: int = 0
## The player was already there, so the next remark waits until they come back.
var is_player_near: bool = false
var own_bodies: Array[RID] = []
var mark: FloatingText3D
var remark: FloatingText3D

func _ready() -> void:
	super()
	home = global_position
	goal = home
	pause = randf_range(0.0, pause_max)
	gesture_wait = randf_range(0.3, 1.0) * gesture_pause
	for body: CollisionObject3D in find_children("*", "CollisionObject3D", true, false):
		own_bodies.append(body.get_rid())
	mark = FloatingText3D.new()
	mark.text = MARK
	mark.modulate = MARK_COLOR
	mark.font_size = 120
	mark.outline_size = 16
	add_child(mark)
	remark = FloatingText3D.new()
	# Right in front of the camera it would fill the screen.
	remark.visibility_range_begin = 3.0
	add_child(remark)
	for text: FloatingText3D in [mark, remark]:
		text.position.y = get_text_height()
	own_place = visual.global_transform if visual else global_transform
	if routines:
		GameManager.clock.hour_changed.connect(update_routine)
		GameManager.clock.jumped.connect(update_routine.bind(true))
		update_routine(true)

## A battle takes the map out of the tree, and here it comes back.
func _enter_tree() -> void:
	if is_node_ready() and routines:
		update_routine()

func _physics_process(delta: float) -> void:
	super(delta)
	var player := get_tree().get_first_node_in_group("player") as FieldPlayer3D
	var far := player.global_position.distance_to(global_position) if player else INF
	if visual:
		visual.look_at_node(player if far < notice_distance and not is_acting else null)
	update_texts(far, delta)
	if is_acting:
		is_walking = false
		return
	if is_running or not GameManager.can_act or SceneFlow.is_changing:
		stand()
		return
	if movement != Movement.STILL or way or is_stepping_aside:
		move(player, far, delta)
	if not is_walking:
		wait_for_gesture(delta)

# --- Walking ---
func move(player: FieldPlayer3D, far: float, delta: float) -> void:
	pushed_time = pushed_time + delta if is_pushed_by(player, far) else 0.0
	if pushed_time > PUSH_TIME and not is_stepping_aside:
		step_aside(player)
	if far < COMPANY and not is_stepping_aside:
		stand()
		return
	if pause > 0.0:
		pause -= delta
		stand()
		if pause <= 0.0:
			choose_goal()
		return
	var path := goal - global_position
	path.y = 0.0
	if path.length() < 0.1:
		arrive()
		return
	# Who has somewhere to be goes through what doesn't move away.
	if not can_go(path.normalized()) and not (way and blocked_time > PATIENCE):
		stand()
		blocked_time += delta
		if is_stepping_aside or not way and (movement == Movement.WANDER or blocked_time > PATIENCE):
			arrive()
		return
	if not way:
		blocked_time = 0.0
	is_walking = true
	var step := path.normalized() * minf(walk_speed * delta, path.length())
	global_position = CharacterMover.get_ground(self, global_position + step)
	if visual:
		stop_turning()
		visual.global_rotation.y = lerp_angle(visual.global_rotation.y, atan2(path.x, path.z), 1.0 - exp(-TURN_SPEED * delta))
		home_rotation = visual.rotation.y
		CharacterMover.play_steps(visual, walk_speed)

func stand() -> void:
	if is_walking and visual:
		visual.play(CharacterVisual3D.IDLE)
	is_walking = false

func arrive() -> void:
	stand()
	blocked_time = 0.0
	if is_stepping_aside:
		is_stepping_aside = false
		pause = 1.0
	elif way:
		way.pop_front()
		if way:
			goal = way[0]
		else:
			settle()
	else:
		pause = maxf(randf_range(pause_min, pause_max), 0.05)
		next_point += 1

func choose_goal() -> void:
	if way:
		goal = way[0]
	elif movement == Movement.WANDER:
		goal = home + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * sqrt(randf()) * distance
	elif route:
		var point := route[next_point % route.size()]
		goal = point.global_position if point else global_position

func is_pushed_by(player: FieldPlayer3D, far: float) -> bool:
	return player != null and far < PUSH_DISTANCE and player.wanted_velocity != Vector3.ZERO \
			and player.wanted_velocity.normalized().dot((global_position - player.global_position).normalized()) > 0.5

## To the side with more room, away from where the player goes.
func step_aside(player: FieldPlayer3D) -> void:
	var side := player.wanted_velocity.normalized().cross(Vector3.UP)
	if side.dot(global_position - player.global_position) < 0.0:
		side = -side
	if not can_go(side):
		side = -side
	goal = global_position + side * STEP_ASIDE
	pause = 0.0
	is_stepping_aside = true

## False if there is a wall, somebody, deep water, or no floor of about the same height.
func can_go(direction: Vector3) -> bool:
	var from := global_position + Vector3.UP * 0.5
	var query := PhysicsRayQueryParameters3D.create(from, from + direction * 0.8, 1 | CHARACTER_LAYER)
	query.exclude = own_bodies
	if get_world_3d().direct_space_state.intersect_ray(query):
		return false
	var ahead := from + direction * 0.5
	var floor_query := PhysicsRayQueryParameters3D.create(ahead + Vector3.UP * 0.5, ahead + Vector3.DOWN * 1.1, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(floor_query)
	if hit.is_empty() or absf(hit.position.y - global_position.y) >= 0.45:
		return false
	var ground := Ground3D.find_for(self)
	return ground == null or not ground.is_deep_at(hit.position)

# --- The day ---
## The last one that started. Before the first one of the day, it is still the last one of the day before.
func get_routine() -> NPCRoutine:
	var hour: int = GameManager.clock.get_hour()
	var found: NPCRoutine = null
	var last: NPCRoutine = null
	for candidate in routines:
		if candidate == null:
			continue
		if candidate.from_hour <= hour and (found == null or candidate.from_hour > found.from_hour):
			found = candidate
		if last == null or candidate.from_hour > last.from_hour:
			last = candidate
	return found if found else last

## Walks to the place of the hour, or is there [param at_once].
func update_routine(at_once: bool = false) -> void:
	var next := get_routine()
	# Nobody leaves in the middle of a conversation: see [method finish].
	if not is_inside_tree() or is_running or next == null or next == routine and not (at_once and way):
		return
	routine = next
	way = get_way()
	pause = 0.0
	blocked_time = 0.0
	is_stepping_aside = false
	if at_once:
		global_position = way[-1]
		way.clear()
		settle()
		return
	is_inside = false
	update_presence()
	goal = way[0]

func get_way() -> Array[Vector3]:
	var points: Array[Vector3] = []
	for title in routine.way:
		var marker := find_marker(title)
		if marker:
			points.append(marker.global_position)
	if points.is_empty():
		points.append(own_place.origin)
	return points

func find_marker(title: String) -> Node3D:
	var map := get_parent()
	while map and not map is Map3D and map.get_parent():
		map = map.get_parent()
	return map.find_child(title, true, false) as Node3D

## They are in the place of the routine.
func settle() -> void:
	home = global_position
	next_point = 0
	movement = routine.movement
	pause = randf_range(pause_min, pause_max)
	is_inside = routine.is_inside
	update_presence()
	if visual == null:
		return
	var marker := find_marker(routine.way[-1]) if routine.way else null
	var front := -marker.global_basis.z if marker else own_place.basis.z
	home_rotation = atan2(front.x, front.z) - global_rotation.y
	if is_present:
		turn_visual(home_rotation)

func should_be_present() -> bool:
	return not is_inside and super()

# --- Standing ---
func wait_for_gesture(delta: float) -> void:
	if gestures.is_empty() or visual == null:
		return
	gesture_wait -= delta
	if gesture_wait <= 0.0:
		gesture_wait = visual.play_once(gestures.pick_random()) + gesture_pause * randf_range(0.6, 1.4)

# --- Over the head ---
func update_texts(far: float, delta: float) -> void:
	remark_wait -= delta
	var is_free: bool = GameManager.can_act and not SceneFlow.is_changing
	if far > remark_distance:
		is_player_near = false
	elif is_free and not is_player_near and remarks and remark_wait <= 0.0:
		is_player_near = true
		remark.text = remarks[next_remark % remarks.size()]
		next_remark += 1
		remark_wait = REMARK_TIME + REMARK_PAUSE
	remark.visible = is_free and not is_pointed and remark_wait > REMARK_PAUSE
	mark.visible = is_free and not is_pointed and not remark.visible and (news != null and news.is_met() or bond != null and GameManager.bonds.is_ready(bond))

func has_news() -> bool:
	return news != null and news.is_met()

# --- Pockets ---
## What nobody took yet.
func get_pockets() -> Array[Loot]:
	return pockets.filter(func(loot: Loot): return loot and loot.item and not GameManager.get_switch(get_pocket_switch(loot)))

func get_pocket_switch(loot: Loot) -> String:
	return "%s/pocket_%d" % [get_self_switch(), pockets.find(loot)]

func empty_pocket(loot: Loot) -> void:
	GameManager.set_switch(get_pocket_switch(loot))

## The variable has the day when they stop being careful.
func notice_thief() -> void:
	GameManager.set_variable(get_self_switch() + "/careful_until", GameManager.clock.day + 1)

func can_be_robbed() -> bool:
	return can_start() and not get_pockets().is_empty() and GameManager.party.find_thief() != null \
			and GameManager.clock.day >= GameManager.get_variable(get_self_switch() + "/careful_until")

## Someone of the party puts their hand in the pockets.
func rob(player: Node3D) -> void:
	if can_be_robbed():
		var attempt := Pickpocket.new(self, GameManager.party.find_thief(), player)
		EventRunner.run_event(self, attempt.run)

## Their name, if the dialogues know them by the one of their node.
func get_speaker_name() -> String:
	return String(name) if GameManager.cast and GameManager.cast.find(name) else ""

func get_prompt() -> String:
	var text := super()
	if text and can_be_robbed():
		text += "\n%s: %s" % [ButtonNames.get_for(Pickpocket.ACTION), tr("Steal")]
	return text

func finish(is_canceled: bool) -> void:
	super(is_canceled)
	# What they said is more than a remark.
	remark_wait = REMARK_PAUSE
	# The hour could change meanwhile.
	if routines:
		update_routine()
