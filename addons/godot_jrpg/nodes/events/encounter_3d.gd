## Enemies that walk around on a map and run after the player. Touching them starts a battle.
##
## Who sees whom decides who acts first: the party if it strikes them ([method FieldPlayer3D.strike]) or reaches
## them from behind before they notice, and the enemies if they catch the player from behind.
class_name Encounter3D extends MapEvent3D

const EDITOR_REQUIRED: PackedStringArray = ["settings"]
## How long the "!" is seen when they notice the player, in seconds.
const ALERT_TIME := 0.9
## The cosine of the angle from which someone is behind.
const BEHIND := 0.4
## What happens when a [Mount] runs into them.
enum Trample {
	## They are knocked over if they are weak: see [member Mount.knocks_below].
	IF_WEAK,
	ALWAYS,
	## A battle starts, like for a boss.
	NEVER,
}

## Knocked over: the time in the air, and the time until they get up, in seconds.
const FALL_TIME := 0.55
const DOWN_TIME := 5.0
## How long the XP for it is seen, in seconds.
const XP_TIME := 1.4
## How much faster than in a battle they fall.
const FALL_SPEED := 1.6
## In metres.
const FALL_LENGTH := 3.2
const FALL_HEIGHT := 1.3
## Between the blow and the battle, in seconds.
const STRIKE_TIME := 0.18
## They still know where the player is this long after losing sight of them, in seconds, and this many times as far.
const MEMORY := 1.5
const ALERT_SIGHT := 1.4
## The height of their eyes, in metres.
const EYES := 1.0
## The speed of a player who runs, for [member hearing].
const LOUD_SPEED := 4.6
## The other ways that they try when something is in front of them, in radians.
const DETOURS: Array[float] = [0.6, 1.2, 1.7]
## How much room they leave to each other, in metres.
const ROOM := 1.3
## The highest step that they walk, in metres, and how fast their feet follow it, in metres per second.
const STEP_HEIGHT := 0.7
const STEP_SPEED := 5.0

@export var settings: BattleSettings
## They are back when the player returns to the map. Otherwise they are gone for the rest of the game.
@export var comes_back: bool = true
@export_group("Movement")
@export var walk_speed: float = 1.1
@export var chase_speed: float = 3.3
## They see the player from this far, if nothing is between them.
@export var sight: float = 7.0
## How wide they see, in degrees. 360 is all around.
@export_range(0.0, 360.0, 5.0) var sight_angle: float = 140.0
## They hear a player who runs from this far, in metres, also behind them. One who walks can go nearer.
@export var hearing: float = 3.0
## They go this far from their place to chase, and a third of it to walk around.
@export var leash: float = 8.0
## How long they leave the player alone after a battle, in seconds.
@export var rest_after_battle: float = 2.5
## They run away from a leader with this level or more. 0 is never.
@export_range(0, 99) var flees_from_level: int = 0
## When the player runs into them on a [Mount].
@export var trample: Trample = Trample.IF_WEAK

var home: Vector3
var goal: Vector3
var pause: float = 0.0
var rest: float = 0.0
var is_beaten: bool = false
## They saw the player.
var is_alert: bool = false
var alert: FloatingText3D
var alert_time: float = 0.0
## Since they last saw the player, in seconds.
var unseen_time: float = 0.0
## The side of their last detour: 1 or -1.
var side: float = 1.0
## The party already got the XP for knocking them over.
var gave_xp: bool = false
var is_struck: bool = false
## A [Mount] knocked them over, and they are still on the ground.
var is_down: bool = false
var falling: Tween
var opening: BattleEngine.Opening = BattleEngine.Opening.NORMAL

func _ready() -> void:
	trigger = Trigger.TOUCH
	after = After.REPEAT if comes_back else After.VANISH
	turns_to_player = false
	keeps_mount = true
	super()
	home = global_position
	goal = home
	add_to_group("foe")
	alert = FloatingText3D.new()
	alert.text = "!"
	alert.font_size = 72
	alert.modulate = Color(1.0, 0.35, 0.25)
	alert.position.y = get_text_height()
	add_child(alert)

## A battle takes the map out of the tree, and here it comes back.
func _enter_tree() -> void:
	rest = rest_after_battle
	# After an escape, standing in front of them starts another one.
	is_touched = false
	is_alert = false

func _physics_process(delta: float) -> void:
	if is_acting or is_down:
		return
	if not GameManager.can_act or SceneFlow.is_changing:
		if visual:
			visual.play(CharacterVisual3D.IDLE)
		return
	rest = maxf(rest - delta, 0.0)
	alert_time -= delta
	alert.visible = alert_time > 0.0
	if rest <= 0.0:
		super(delta)
	# Touching the player can knock them over.
	if not is_down:
		move(delta)

func move(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var speed := walk_speed
	if rest <= 0.0 and player and player.global_position.distance_to(home) < leash and knows_about(player, delta):
		notice()
		goal = player.global_position
		if is_afraid():
			goal = global_position + (global_position - player.global_position).normalized() * 2.0
			if goal.distance_to(home) > leash:
				goal = home
		speed = chase_speed
		pause = 0.0
	else:
		is_alert = false
	if is_alert:
		pass
	elif pause > 0.0:
		pause -= delta
		if pause <= 0.0:
			goal = home + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf() * leash / 3.0
	var way := goal - global_position
	way.y = 0.0
	if pause > 0.0 or way.length() < 0.1:
		if pause <= 0.0:
			pause = randf_range(1.0, 3.0)
		if visual:
			visual.play(CharacterVisual3D.IDLE)
		return
	var length := minf(speed * delta, way.length())
	way = find_way(way.normalized())
	if way == Vector3.ZERO:
		goal = global_position
		if visual:
			visual.play(CharacterVisual3D.IDLE)
		return
	var next := global_position + way * length
	next.y = move_toward(next.y, CharacterMover.get_ground(self, next).y, STEP_SPEED * delta)
	global_position = next
	if visual == null:
		return
	visual.rotation.y = lerp_angle(visual.rotation.y, atan2(way.x, way.z) - global_rotation.y, 1.0 - exp(-8.0 * delta))
	visual.play(CharacterVisual3D.RUN if speed > 2.0 else CharacterVisual3D.WALK, 1.0 if speed > 2.0 else 0.75)

# --- Seeing the player ---
func knows_about(player: Node3D, delta: float) -> bool:
	if can_see(player):
		unseen_time = 0.0
		return true
	unseen_time += delta
	return is_alert and unseen_time < MEMORY and player.global_position.distance_to(global_position) < sight * ALERT_SIGHT

func can_see(player: Node3D) -> bool:
	var way := player.global_position - global_position
	var far := way.length()
	way.y = 0.0
	var is_in_front := get_look().angle_to(way) <= deg_to_rad(sight_angle) / 2.0
	if far >= (sight * (ALERT_SIGHT if is_alert else 1.0) if is_in_front or is_alert else minf(get_hearing(player), sight)):
		return false
	return cast(global_position + Vector3.UP * EYES, player.global_position + Vector3.UP * EYES).is_empty()

func get_hearing(player: Node3D) -> float:
	var speed := Vector2(player.velocity.x, player.velocity.z).length() if player is CharacterBody3D else 0.0
	return hearing * clampf(speed / LOUD_SPEED, 0.3, 1.5)

func get_look() -> Vector3:
	return (visual if visual else self as Node3D).global_basis.z.normalized()

func notice() -> void:
	if not is_alert:
		is_alert = true
		alert_time = ALERT_TIME

func is_afraid() -> bool:
	return flees_from_level > 0 and GameManager.party.players[0].level >= flees_from_level

func can_start() -> bool:
	return super() and not is_down

func start(player: Node3D = null) -> void:
	if can_start() and player is FieldPlayer3D and player.riding.can_trample(self):
		be_trampled(player)
		return
	if can_start():
		opening = get_opening(player)
		is_struck = false
	super(player)

## Who surprises whom when they touch.
func get_opening(player: Node3D) -> BattleEngine.Opening:
	if not player is FieldPlayer3D:
		return BattleEngine.Opening.NORMAL
	var way := global_position - player.global_position
	way.y = 0.0
	way = way.normalized()
	if not is_alert or is_afraid():
		return BattleEngine.Opening.PARTY_FIRST if visual and visual.global_basis.z.normalized().dot(way) > BEHIND else BattleEngine.Opening.NORMAL
	return BattleEngine.Opening.ENEMIES_FIRST if player.get_facing().dot(way) < -BEHIND else BattleEngine.Opening.NORMAL

## The player hits them with the weapon. That surprises them, unless they were already coming from the front.
func be_struck(player: FieldPlayer3D) -> void:
	if not can_start():
		return
	var way := (player.global_position - global_position).normalized()
	var saw_it := is_alert and not is_afraid() and visual and visual.global_basis.z.normalized().dot(way) > BEHIND
	opening = BattleEngine.Opening.NORMAL if saw_it else BattleEngine.Opening.PARTY_FIRST
	is_touched = true
	is_struck = true
	if visual:
		visual.play_once(CharacterVisual3D.HIT)
	Audio.play_sfx(Audio.sounds.hit)
	EventRunner.run_event(self)

# --- Knocked over ---
## Whether the battle gives little to the party of now.
func is_weak(mount: Mount) -> bool:
	return settings != null and settings.get_xp() < GameManager.party.players[0].get_required_xp() * mount.knocks_below

## They fly to the side, and get up after a while.
func be_trampled(player: FieldPlayer3D) -> void:
	is_down = true
	alert.hide()
	var ahead := player.get_facing()
	var way := global_position - player.global_position
	way.y = 0.0
	var side := ahead.cross(Vector3.UP) * (1.0 if way.dot(ahead.cross(Vector3.UP)) >= 0.0 else -1.0)
	var from := global_position
	var to := get_landing(from, (side + ahead * 0.6).normalized())
	Audio.play_sfx(Audio.sounds.hit)
	give_xp(player.riding.get_mount())
	if visual:
		visual.play(CharacterVisual3D.KO, FALL_SPEED, 0.06)
	falling = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	falling.tween_method(fly.bind(from, to), 0.0, 1.0, FALL_TIME)
	falling.tween_interval(DOWN_TIME)
	falling.tween_callback(get_up)

## Once, or knocking over the same ones would be the best way to grow.
func give_xp(mount: Mount) -> void:
	var xp := roundi(settings.get_xp() * mount.xp_rate) if settings and mount else 0
	if xp <= 0 or gave_xp:
		return
	gave_xp = true
	var leader: Player = GameManager.party.players[0]
	var level: int = leader.level
	for member in GameManager.party.get_members():
		if not member.trait_aggregator.has_trait_no_xp():
			member.add_xp(xp)
	var text := FloatingText3D.new()
	text.text = tr("+%d XP") % xp
	if leader.level > level:
		text.text += "\n" + tr("%s reached level %d!") % [leader.name, leader.level]
		Audio.play_jingle(Audio.sounds.level_up)
	get_parent().add_child(text)
	text.global_position = global_position + Vector3.UP * get_text_height()
	text.show()
	var tween := text.create_tween()
	tween.tween_property(text, "position:y", 0.8, XP_TIME).as_relative()
	tween.tween_callback(text.queue_free)

## As far as nothing is in the way.
func get_landing(from: Vector3, direction: Vector3) -> Vector3:
	var ground := Ground3D.find_for(self)
	var length := 0.0
	while length < FALL_LENGTH:
		var next := from + direction * (length + 0.4)
		var start := from + Vector3.UP * 0.5
		if not cast(start, next + Vector3.UP * 0.5 + direction * 0.4).is_empty() or ground and ground.is_deep_at(next):
			break
		length += 0.4
	return CharacterMover.get_ground(self, from + direction * length)

func fly(weight: float, from: Vector3, to: Vector3) -> void:
	global_position = from.lerp(to, weight)
	if visual:
		visual.position.y = sin(weight * PI) * FALL_HEIGHT

func get_up() -> void:
	if visual:
		visual.play_once(CharacterVisual3D.GET_UP if visual.has(CharacterVisual3D.GET_UP) else CharacterVisual3D.IDLE)
	falling = create_tween()
	falling.tween_interval(maxf(visual.get_length(CharacterVisual3D.GET_UP) if visual else 0.0, 0.1))
	falling.tween_callback(func():
		is_down = false
		rest = rest_after_battle
		goal = global_position
		is_alert = false)

# --- The way ---
## The nearest direction without anything in it, a bit away from the other enemies. Zero if there is none.
func find_way(direction: Vector3) -> Vector3:
	var wanted := (direction + get_push()).normalized() if direction + get_push() else direction
	if not is_blocked(wanted):
		return wanted
	# The side of before goes first, so they don't tremble in a corner.
	for sign_: float in [side, -side]:
		for angle in DETOURS:
			var way := wanted.rotated(Vector3.UP, angle * sign_)
			if not is_blocked(way):
				side = sign_
				return way
	return Vector3.ZERO

## Away from the enemies that are too near.
func get_push() -> Vector3:
	var push := Vector3.ZERO
	for foe: Encounter3D in get_tree().get_nodes_in_group("foe"):
		var way := global_position - foe.global_position
		way.y = 0.0
		if foe == self or not foe.is_present or way.length() >= ROOM:
			continue
		if way.length() < 0.05:
			way = Vector3.RIGHT.rotated(Vector3.UP, get_index())
		push += way.normalized() * (ROOM - way.length()) / ROOM * 1.5
	return push

func is_blocked(direction: Vector3) -> bool:
	var next := global_position + direction * 0.7
	var ground := Ground3D.find_for(self)
	if ground and ground.is_deep_at(next):
		return true
	# As wide as their body.
	for offset: float in [0.0, 0.3, -0.3]:
		var from := global_position + Vector3.UP * 0.6 + direction.cross(Vector3.UP) * offset
		if cast(from, from + direction * 0.7):
			return true
	var floor_hit := cast(next + Vector3.UP, next + Vector3.DOWN * 2.0)
	return floor_hit.is_empty() or absf(floor_hit.position.y - global_position.y) > STEP_HEIGHT

func cast(from: Vector3, to: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))

func get_commands() -> CommandList:
	var list := CommandList.new()
	if is_struck:
		list.add_command(CommandWait.create(STRIKE_TIME))
	list.add_command(CommandStartBattle.create(settings, opening))
	list.commands.append_array(super().commands)
	return list

func finish(is_canceled: bool) -> void:
	is_beaten = not is_canceled
	super(is_canceled)
	update_presence()

func should_be_present() -> bool:
	return not is_beaten and super()
