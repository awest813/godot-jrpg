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
## Between the blow and the battle, in seconds.
const STRIKE_TIME := 0.18

@export var settings: BattleSettings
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
## They run away from a leader with this level or more. 0 is never.
@export_range(0, 99) var flees_from_level: int = 0

var home: Vector3
var goal: Vector3
var pause: float = 0.0
var rest: float = 0.0
var is_beaten: bool = false
## They saw the player.
var is_alert: bool = false
var alert: FloatingText3D
var alert_time: float = 0.0
var is_struck: bool = false
var opening: BattleEngine.Opening = BattleEngine.Opening.NORMAL

func _ready() -> void:
	trigger = Trigger.TOUCH
	after = After.REPEAT if comes_back else After.VANISH
	turns_to_player = false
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
	if is_acting:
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
	move(delta)

func move(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var speed := walk_speed
	if rest <= 0.0 and player and player.global_position.distance_to(global_position) < sight \
			and player.global_position.distance_to(home) < leash:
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
		visual.play(CharacterVisual3D.IDLE)
		return
	var step := way.normalized() * minf(speed * delta, way.length())
	if is_blocked(way.normalized()):
		goal = global_position
		return
	global_position = CharacterMover.get_ground(self, global_position + step)
	visual.rotation.y = lerp_angle(visual.rotation.y, atan2(way.x, way.z) - global_rotation.y, 1.0 - exp(-8.0 * delta))
	visual.play(CharacterVisual3D.RUN if speed > 2.0 else CharacterVisual3D.WALK, 1.0 if speed > 2.0 else 0.75)

func notice() -> void:
	if not is_alert:
		is_alert = true
		alert_time = ALERT_TIME

func is_afraid() -> bool:
	return flees_from_level > 0 and GameManager.party.players[0].level >= flees_from_level

func start(player: Node3D = null) -> void:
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

func is_blocked(direction: Vector3) -> bool:
	var from := global_position + Vector3.UP * 0.5
	var ground := Ground3D.find_for(self)
	return not cast(from, from + direction * 0.7).is_empty() or ground and ground.is_deep_at(global_position + direction * 0.7)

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
