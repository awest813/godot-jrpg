## The place of a battle and everyone in it. [BattleUI] tells it what to show.
##
## To make a new one, inherit [code]battle_stage_3d.tscn[/code] and add the scenery. The two markers are the
## middle of each side, and the battlers line up around them.
class_name BattleStage3D extends Node3D

## Used by a battler without a [member Actor.visual].
@export var fallback_visual: PackedScene
@export var spacing: float = 1.9
## How far back the outer battlers of a side stand.
@export var curve: float = 0.28

@onready var party_center: Marker3D = %PartyCenter
@onready var enemy_center: Marker3D = %EnemyCenter
@onready var camera: BattleCamera3D = %BattleCamera

var views: Dictionary[Battler, BattlerView3D] = {}
var cursors: Array[TargetCursor3D] = []

func setup(players: Array[Player], enemies: Array[Enemy], enemy_settings: Array[EnemySettings]) -> void:
	for i in players.size():
		add_view(players[i], party_center, get_slot(i, players.size()), 1.0)
	for i in enemies.size():
		var slot := get_slot(enemies.size() - 1 - i, enemies.size()) + enemy_settings[i].offset
		add_view(enemies[i], enemy_center, slot, enemy_settings[i].model_scale)
	camera.setup(party_center.global_position, enemy_center.global_position)
	camera.make_current()

## The place of a battler in its side, seen from the marker, which looks to -Z.
func get_slot(index: int, count: int) -> Vector3:
	var x := index - (count - 1) / 2.0
	return Vector3(x * spacing, 0.0, x * x * curve)

func add_view(battler: Battler, center: Marker3D, slot: Vector3, model_scale: float) -> void:
	var view := BattlerView3D.new()
	add_child(view)
	view.global_position = center.to_global(slot)
	# Models look to +Z.
	view.global_rotation.y = center.global_rotation.y + PI
	view.setup(battler, battler.visual if battler.visual else fallback_visual, model_scale)
	views[battler] = view

func get_view(battler: Battler) -> BattlerView3D:
	return views.get(battler)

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
	var target := get_view(action.targets[0])
	camera.show_action(target.global_position if action is BattleActionAttack else view.global_position, get_points(action.targets))
	if action is BattleActionAttack:
		await view.start_attack(target)
	elif action is BattleActionItem:
		await view.start_item(target)
	else:
		await view.start_cast(target)

func finish_action(action: BattleAction) -> void:
	await get_view(action.actor).finish_action()
	camera.show_all()

func play_vfx(vfx: VFX, view: BattlerView3D) -> void:
	if vfx.target_flash:
		view.flash(vfx.target_flash.color)
	if vfx.screen_flash:
		VFXManager.play_screen_flash(vfx.screen_flash)
	if vfx.vfx_node == null:
		return
	var effect := vfx.vfx_node.instantiate()
	add_child(effect)
	effect.global_position = view.get_hit_position()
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
