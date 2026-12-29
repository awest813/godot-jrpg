## The place of a battle and everyone in it. [BattleUI] tells it what to show.
##
## To make a new one, inherit [code]battle_stage_3d.tscn[/code] and add the scenery. The two markers are the
## middle of each side, and the battlers line up around them.
class_name BattleStage3D extends Node3D

## How long the camera shows who does a strong move, in seconds.
const GATHER_TIME := 0.9

## Used by a battler without a [member Actor.visual].
@export var fallback_visual: PackedScene
## The light of the hour when the battle starts. Empty has always the same one.
@export var day_look: DayLook
@export var spacing: float = 1.9
## How far back the outer battlers of a side stand.
@export var curve: float = 0.28

@onready var party_center: Marker3D = %PartyCenter
@onready var enemy_center: Marker3D = %EnemyCenter
@onready var camera: BattleCamera3D = %BattleCamera

var views: Dictionary[Battler, BattlerView3D] = {}
var is_surprised: bool = false
var cursors: Array[TargetCursor3D] = []

func _ready() -> void:
	if day_look:
		add_child(DayLight3D.new(day_look, self))

func setup(players: Array[Player], enemies: Array[Enemy], enemy_settings: Array[EnemySettings]) -> void:
	for i in players.size():
		add_view(players[i], party_center, BattleFormation.get_slot(i, players.size(), spacing, curve), 1.0)
	for i in enemies.size():
		var slot := BattleFormation.get_enemy_slot(i, enemies.size(), spacing, curve) + enemy_settings[i].offset
		add_view(enemies[i], enemy_center, slot, enemy_settings[i].model_scale)
	camera.setup(party_center.global_position, enemy_center.global_position)
	camera.make_current()

func add_view(battler: Battler, center: Marker3D, slot: Vector3, model_scale: float) -> BattlerView3D:
	var view := BattlerView3D.new()
	add_child(view)
	view.global_position = center.to_global(slot)
	# Models look to +Z.
	view.global_rotation.y = center.global_rotation.y + PI
	view.setup(battler, battler.visual if battler.visual else fallback_visual, model_scale)
	views[battler] = view
	return view

## Someone who comes in the middle of the battle. Returns when they are in their place.
func add_enemy(enemy: Enemy, entry: EnemySettings) -> void:
	var view := add_view(enemy, enemy_center, find_free_slot(entry.model_scale) + entry.offset, entry.model_scale)
	camera.show_all()
	if view.visual.has(CharacterVisual3D.ENTRANCE):
		await view.wait(view.play_entrance())
	else:
		await view.arrive()

## The nearest place to the middle of the enemies where nobody stands.
func find_free_slot(model_scale: float) -> Vector3:
	var taken := views.values().filter(func(view: BattlerView3D): return view.battler is Enemy and not view.is_down)
	var slot := Vector3.ZERO
	for i in 14:
		@warning_ignore("integer_division")
		var x := (i + 1) / 2 * (0.5 if i % 2 else -0.5)
		slot = Vector3(x * spacing, 0.0, x * x * curve)
		var point := enemy_center.to_global(slot)
		if taken.all(func(view: BattlerView3D): return view.home.distance_to(point) > spacing * (view.visual.scale.x + model_scale) * 0.45):
			break
	return slot

## Someone talks. The camera only moves when it is someone else.
func show_speaker(battler: Battler, animation: StringName) -> void:
	var view := get_view(battler)
	if view == null:
		return
	camera.show_caster(view.global_position, battler is Enemy, view.get_height())
	if view.visual.has(animation):
		view.visual.play_once(animation, view.get_pose())

func get_view(battler: Battler) -> BattlerView3D:
	return views.get(battler)

func get_views(battlers: Array[Battler]) -> Array[BattlerView3D]:
	var found: Array[BattlerView3D] = []
	for battler in battlers:
		found.append(views[battler])
	return found

func get_points(battlers: Array[Battler]) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for battler in battlers:
		points.append(views[battler].global_position)
	return points

## Where something of the stage is seen on the screen.
func get_screen_position(point: Vector3) -> Vector2:
	return camera.unproject_position(point)

# --- Choosing ---
func set_targets(battlers: Array[Battler]) -> void:
	while cursors.size() < battlers.size():
		cursors.append(TargetCursor3D.new())
		add_child(cursors.back())
	for i in cursors.size():
		cursors[i].visible = i < battlers.size()
		cursors[i].view = views[battlers[i]] if i < battlers.size() else null
	if battlers:
		camera.show_targets(get_points(battlers), battlers[0] is Enemy)

## The battler at a point of the screen, or null.
func find_battler(screen_position: Vector2) -> Battler:
	var found: Battler = null
	var nearest: float = INF
	for battler in views:
		var view := views[battler]
		if not view.visible or camera.is_position_behind(view.global_position):
			continue
		var top := get_screen_position(view.get_top_position())
		var bottom := get_screen_position(view.global_position)
		var area := Rect2(top.x, top.y, 0.0, bottom.y - top.y).grow_individual((bottom.y - top.y) * 0.35, 4.0, (bottom.y - top.y) * 0.35, 4.0)
		var distance := area.get_center().distance_to(screen_position)
		if area.has_point(screen_position) and distance < nearest:
			nearest = distance
			found = battler
	return found

# --- Actions ---
## Plays an action until the moment of its effect.
func start_action(action: BattleAction) -> void:
	var view := get_view(action.actor)
	if action is BattleActionDefend:
		view.set_defending(true)
		return
	if action is BattleActionFocus:
		camera.show_action(view.global_position, get_points(action.targets))
		await view.gather_focus()
		return
	if action is BattleActionEscape:
		return
	var skill: Skill = action.skill if action is BattleActionSkill else null
	var targets := get_views(action.targets)
	var points := get_points(action.targets)
	if skill and skill.is_strong:
		camera.show_caster(view.global_position, action.actor is Enemy)
		camera.cut()
		await view.gather(GATHER_TIME)
	if action is BattleActionAttack or skill and skill.is_melee:
		camera.show_melee(points, action.targets[0] is Enemy)
		if skill and skill.is_strong:
			camera.cut()
		await view.start_attack(targets, skill.animation if skill else view.get_attack())
		return
	var is_great := skill and skill.animation == CharacterVisual3D.CAST_LONG
	if is_great:
		camera.show_caster(view.global_position, action.actor is Enemy)
		camera.cut()
	else:
		camera.show_action(view.global_position, points)
	if action is BattleActionItem:
		await view.start_item(targets[0])
	else:
		await view.start_cast(targets[0], skill.animation)
	if is_great:
		camera.show_targets(points, action.targets[0] is Enemy)
		camera.cut()

func finish_action(action: BattleAction) -> void:
	await get_view(action.actor).finish_action()
	camera.show_all()

## Sends the projectile of an effect from the actor to each target. Returns when they arrive.
func throw_projectiles(vfx: VFX, from: BattlerView3D, targets: Array[BattlerView3D]) -> void:
	targets = targets.filter(func(target: BattlerView3D): return target != from)
	if vfx.projectile == null or targets.is_empty():
		return
	var points: Array[Vector3] = []
	points.assign(targets.map(func(target: BattlerView3D): return target.global_position))
	camera.show_targets(points, targets[0].battler is Enemy)
	var tween := create_tween().set_parallel()
	for target in targets:
		var projectile := vfx.projectile.instantiate() as Node3D
		add_child(projectile)
		var start := from.get_hit_position() + from.global_basis.z * (from.get_radius() + 0.3)
		var goal := target.get_hit_position()
		projectile.look_at_from_position(start, goal)
		var time := start.distance_to(goal) / vfx.projectile_speed
		tween.tween_property(projectile, "global_position", goal, time)
		tween.tween_callback(projectile.queue_free).set_delay(time)
	await tween.finished

## [param member] runs in while [param old] runs out.
func swap(old: Battler, member: Battler) -> void:
	var old_view := views[old]
	views.erase(old)
	var view := BattlerView3D.new()
	add_child(view)
	view.global_transform = Transform3D(Basis(Vector3.UP, old_view.home_rotation), old_view.home)
	view.setup(member, member.visual if member.visual else fallback_visual)
	views[member] = view
	camera.show_all()
	leave(old_view)
	await view.arrive()

func leave(view: BattlerView3D) -> void:
	await view.flee()
	view.queue_free()

## What is seen while the screen opens: the camera goes over the enemies, and the party isn't there yet. If the
## party was surprised, it is, and it looks the other way.
func play_opening(opening: BattleEngine.Opening = BattleEngine.Opening.NORMAL) -> void:
	is_surprised = opening == BattleEngine.Opening.ENEMIES_FIRST
	var enemies: Array[Battler] = []
	for battler in views:
		if battler is Enemy:
			enemies.append(battler)
			views[battler].play_entrance()
		elif is_surprised:
			views[battler].global_rotation.y += PI
		else:
			views[battler].hide()
	camera.play_opening(get_points(enemies))

## The party takes its place.
func finish_opening() -> void:
	camera.show_all()
	var party: Array[BattlerView3D] = []
	party.assign(views.values().filter(func(view: BattlerView3D): return view.battler is Player))
	for view in party:
		if is_surprised:
			view.turn_home()
		else:
			view.show()
			view.arrive()
	if party:
		await party[0].wait(BattlerView3D.ARRIVE_TIME)

## A blow: both stop for an instant.
func play_impact(actor: BattlerView3D, target: BattlerView3D, is_critical: bool) -> void:
	target.play_hit(2.5 if is_critical else 1.0)
	target.freeze(0.14 if is_critical else 0.06)
	if actor and actor != target:
		actor.freeze(0.14 if is_critical else 0.06)
	camera.shake(0.12 if is_critical else 0.04)
	if is_critical:
		camera.punch(9.0)

func play_vfx(vfx: VFX, view: BattlerView3D) -> void:
	if vfx.target_flash:
		view.flash(vfx.target_flash.color)
	if vfx.screen_flash:
		VFXManager.play_screen_flash(vfx.screen_flash)
	if vfx.vfx_node == null:
		return
	var effect := vfx.vfx_node.instantiate()
	add_child(effect)
	# In front of the body, not inside it.
	var point := view.get_hit_position()
	effect.global_position = point + point.direction_to(camera.global_position) * view.get_radius()
	var lifetime := 0.1
	for particles: GPUParticles3D in effect.find_children("*", "GPUParticles3D", true, false):
		particles.emitting = true
		lifetime = maxf(lifetime, particles.lifetime)
	var tween := effect.create_tween()
	tween.tween_interval(lifetime + 0.2)
	tween.tween_callback(effect.queue_free)

func celebrate(players: Array[Battler]) -> void:
	for player in players:
		views[player].celebrate()
	camera.show_victory(get_points(players))
