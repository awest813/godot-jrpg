## The enemies of an [EncounterTable] with [member EncounterTable.is_visible]: they appear around the player, walk there
## and disappear when the player goes away. A [Map3D] makes it.
class_name RoamingEnemies extends Node3D

const SCENE := "res://addons/godot_jrpg/nodes/events/encounter_3d.tscn"
## In seconds.
const INTERVAL := 0.5
const RISE_TIME := 0.5
## In metres from the player: where they appear, and where they are forgotten.
const NEAR := 24.0
const FAR := 42.0
const LOST := 60.0
## They leave this much room to people, chests, exits and each other.
const SPACE := 8.0
## Looking for a free place, each time.
const TRIES := 6
## They don't stand on what is steeper: the height of the normal.
const FLAT := 0.85
const HEIGHT := 40.0

var map: Map3D
var rng := RandomNumberGenerator.new()
var wait: float = INTERVAL
var foes: Array[Encounter3D] = []
## The one that each group came from.
var tables: Dictionary[Encounter3D, EncounterTable] = {}

func _init(_map: Map3D) -> void:
	map = _map
	name = "RoamingEnemies"

func _physics_process(delta: float) -> void:
	if not GameManager.can_act or SceneFlow.is_changing:
		return
	wait -= delta
	if wait > 0.0:
		return
	wait = INTERVAL
	forget()
	var table := map.random_encounters.get_table()
	if table and table.is_visible and foes.size() < get_count(table) and table.get_possible():
		var place: Variant = find_place(table)
		if place != null:
			add_foe(table, place)

## Fewer with something that keeps enemies away. See [TraitEncounterRate].
func get_count(table: EncounterTable) -> int:
	return roundi(table.visible_count * minf(GameManager.party.get_encounter_rate(), 2.0))

## The ones that lost, the ones that are far, and the ones whose hour is over.
func forget() -> void:
	for foe: Encounter3D in foes.duplicate():
		if foe.is_running or foe.is_acting:
			continue
		var distance := foe.global_position.distance_to(map.player.global_position)
		if foe.is_beaten or distance > LOST or distance > NEAR and not is_possible(foe):
			foes.erase(foe)
			tables.erase(foe)
			foe.queue_free()

func is_possible(foe: Encounter3D) -> bool:
	return tables[foe].get_possible().any(func(entry: EncounterEntry): return entry.battle == foe.settings)

func add_foe(table: EncounterTable, place: Vector3) -> Encounter3D:
	var foe := (load(SCENE) as PackedScene).instantiate() as Encounter3D
	foe.settings = table.pick(rng)
	foe.name = "Roaming"
	var enemy := foe.settings.enemies[0].enemy if foe.settings.enemies else null
	if enemy and enemy.visual:
		var visual := enemy.visual.instantiate() as CharacterVisual3D
		visual.name = "Visual"
		visual.rotation.y = rng.randf() * TAU
		foe.add_child(visual)
	foe.position = to_local(place)
	add_child(foe, true)
	foes.append(foe)
	tables[foe] = table
	if foe.visual:
		var full := foe.visual.scale
		foe.visual.scale = full * 0.05
		foe.create_tween().tween_property(foe.visual, "scale", full, RISE_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return foe

## A free place of the same table, more often in front of the player. Null if there was none.
func find_place(table: EncounterTable) -> Variant:
	var from := map.player.global_position
	for i in TRIES:
		var way := map.player.get_facing().rotated(Vector3.UP, rng.randfn(0.0, 1.2))
		var place: Variant = find_floor(from + way * rng.randf_range(NEAR, FAR))
		if place != null and map.random_encounters.get_table_at(place) == table and has_space(place):
			return place
	return null

## On the ground, and not on a roof or in the water.
func find_floor(point: Vector3) -> Variant:
	var ground := Ground3D.find_for(self)
	if ground and not ground.is_inside(ground.to_local(point) * 1.05):
		return null
	var space := get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(point + Vector3.UP * HEIGHT, point + Vector3.DOWN * HEIGHT, 1))
	if hit.is_empty() or hit.normal.y < FLAT or ground and (hit.collider != ground or ground.get_depth_of(hit.position) > 0.0):
		return null
	var around := PhysicsShapeQueryParameters3D.new()
	around.shape = SphereShape3D.new()
	around.shape.radius = 0.8
	around.transform.origin = hit.position + Vector3.UP * 1.3
	around.collision_mask = 1
	return hit.position if space.intersect_shape(around, 1).is_empty() else null

func has_space(point: Vector3) -> bool:
	return get_tree().get_nodes_in_group("event").all(func(event: Node3D): return event.global_position.distance_to(point) > SPACE)
