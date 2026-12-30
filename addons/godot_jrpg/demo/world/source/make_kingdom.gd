## Makes the land of [code]demo/maps/kingdom.tscn[/code] again: the ground, the paint and the pieces. What happens on the
## map is kept. Run [code]make_kingdom.tscn[/code] after changing something here:
## [codeblock]
## godot --headless --path . --scene res://addons/godot_jrpg/demo/world/source/make_kingdom.tscn
## [/codeblock]
extends Node

const MAP := "res://addons/godot_jrpg/demo/maps/kingdom.tscn"
const ID := "uid://by5uu2is2fpwv"
## The [WorldMap] of the game, which gets a new picture.
const WORLD := "res://addons/godot_jrpg/demo/maps/kingdom_map.tres"
const SIZE := 256
## Pixels of the paint in a metre, before it is made bigger.
const DETAIL := 2
const WATER := -0.4

const TOWN := Vector2(-30, 62)
const TOWN_GATE := Vector2(-30, 48)
const PASS := Vector2(30, -92)
const LAKE := Vector2(52, 62)
const LAKE_RADIUS := 17.0
## Low and flat, for who fishes there.
const LAKE_SHORE := Vector2(52, 41)
const WOOD := Vector2(82, 14)
const WOOD_RADIUS := 36.0
const CLEARING := Vector2(86, 12)
## The ones that Brandt planted.
const YOUNG_TREES := Vector2(60, 5)
const PIER := Vector2(-90, 30)
## The one of the river is in the middle of the map, where the main road crosses it.
const BRIDGE := Vector2(0, 4)

const ROAD: PackedVector2Array = [Vector2(-30, 50), Vector2(-27, 36), Vector2(-14, 22), Vector2(0, 14), Vector2(0, -7), Vector2(7, -22), Vector2(19, -40), Vector2(24, -60), Vector2(30, -78), Vector2(30, -100)]
const WOOD_WAY: PackedVector2Array = [Vector2(0, 14), Vector2(18, 21), Vector2(38, 26), Vector2(60, 22), Vector2(74, 13), Vector2(86, 12)]
const PIER_WAY: PackedVector2Array = [Vector2(-14, 22), Vector2(-38, 21), Vector2(-62, 27), Vector2(-88, 30)]
const RIVER: PackedVector2Array = [Vector2(110, -62), Vector2(92, -44), Vector2(62, -26), Vector2(38, -10), Vector2(16, 3), Vector2(0, 4), Vector2(-14, 3), Vector2(-34, -8), Vector2(-60, -10), Vector2(-86, -20), Vector2(-128, -26)]

const PIECES := "res://addons/godot_jrpg/demo/world/pieces/"

var shape := FastNoiseLite.new()
var bumps := FastNoiseLite.new()
var rng := RandomNumberGenerator.new()
var ground: Ground3D
var map: Node
var container: Node3D
## Where the trees are, so they leave room to each other.
var trees: Dictionary[Vector2i, Array] = {}

func _ready() -> void:
	shape.seed = 12
	shape.frequency = 0.016
	bumps.seed = 5
	bumps.frequency = 0.06
	rng.seed = 8
	map = (load(MAP) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_MAIN)
	ground = JRPGGround.find(map)
	make_heights()
	make_paint()
	container = map.get_node_or_null(JRPGPieces.CONTAINER)
	for piece in container.get_children():
		piece.free()
	add_town()
	add_pass()
	add_shore()
	add_clearing()
	add_young_trees()
	add_nature()
	put_on_ground()
	var scene := PackedScene.new()
	scene.pack(map)
	ResourceSaver.save(scene, MAP)
	write_ids()
	JRPGWorld.save_picture(JRPGWorld.draw_picture(map), JRPGWorld.get_picture_path(WORLD))
	print("[Kingdom] %d pieces" % container.get_child_count())
	map.free()
	get_tree().quit()

## Outside of the editor, Godot doesn't write the identifiers of the files.
func write_ids() -> void:
	var text := FileAccess.get_file_as_string(MAP)
	text = text.replace("[gd_scene format=4]", "[gd_scene format=4 uid=\"%s\"]" % ID)
	for found in RegEx.create_from_string("\" path=\"(res://[^\"]+)\"").search_all(text):
		text = text.replace(found.get_string(), "\" uid=\"%s\" path=\"%s\"" % [ResourceUID.path_to_uid(found.get_string(1)), found.get_string(1)])
	FileAccess.open(MAP, FileAccess.WRITE).store_string(text)

# --- Ground ---
func way_from_roads(point: Vector2) -> float:
	return minf(JRPGGround.get_way_from(point, ROAD), minf(JRPGGround.get_way_from(point, WOOD_WAY), JRPGGround.get_way_from(point, PIER_WAY)))

## How far from the sea, which is in the west and in the south.
func way_from_sea(point: Vector2) -> float:
	var west := point.x + 96.0 + sin(point.y * 0.045) * 9.0 + bumps.get_noise_2dv(point) * 7.0
	var south := 104.0 + sin(point.x * 0.05) * 8.0 + bumps.get_noise_2dv(point) * 7.0 - point.y
	return minf(west, south)

func get_height(point: Vector2) -> float:
	var height := 0.5 + (shape.get_noise_2dv(point) + 0.35) * 5.0 + bumps.get_noise_2dv(point) * 1.1
	# The highlands before the pass, and the mountains around the north and the east.
	height += smoothstep(-48.0, -84.0, point.y) * (3.0 + shape.get_noise_2dv(point * 2.0) * 4.0)
	var mountains := maxf(smoothstep(-92.0, -116.0, point.y), smoothstep(100.0, 122.0, point.x))
	height += mountains * (11.0 + bumps.get_noise_2dv(point) * 9.0)
	height = maxf(height, 0.0)
	height *= smoothstep(2.4, 15.0, way_from_roads(point))
	height *= smoothstep(13.0, 24.0, maxf(absf(point.x - TOWN.x) * 0.9, absf(point.y - TOWN.y)))
	height *= smoothstep(8.0, 18.0, point.distance_to(CLEARING))
	height = lerpf(-1.8, height, smoothstep(1.4, 5.2, JRPGGround.get_way_from(point, RIVER)))
	height = lerpf(0.1, height, smoothstep(4.0, 13.0, point.distance_to(LAKE_SHORE)))
	var from_lake := point.distance_to(LAKE) - LAKE_RADIUS + bumps.get_noise_2dv(point) * 6.0
	height = lerpf(-2.8, height, smoothstep(-4.0, 3.5, from_lake))
	height = lerpf(-4.0, height, smoothstep(-9.0, 7.0, way_from_sea(point)))
	# The bay of the pier, which has water below all of it.
	var bay := smoothstep(PIER.x - 1.5, PIER.x - 4.5, point.x) * (1.0 - smoothstep(6.0, 11.0, absf(point.y - PIER.y)))
	return lerpf(height, minf(height, -2.6), bay)

func make_heights() -> void:
	var heights := PackedFloat32Array()
	for z in SIZE + 1:
		for x in SIZE + 1:
			heights.append(get_height(Vector2(x, z) - Vector2.ONE * SIZE / 2.0))
	JRPGGround.round_heights(heights)
	ground.heights = heights

## Red is the path, green the cobbles and blue the sand.
func make_paint() -> void:
	var picture := Image.create_empty(SIZE * DETAIL, SIZE * DETAIL, false, Image.FORMAT_RGB8)
	for y in picture.get_height():
		for x in picture.get_width():
			var point := (Vector2(x, y) + Vector2.ONE * 0.5) / DETAIL - Vector2.ONE * SIZE / 2.0
			var above := ground.get_height(Vector3(point.x, 0, point.y)) - WATER
			var width := 1.7 + bumps.get_noise_2dv(point * 3.0) * 0.5
			var path := 1.0 - smoothstep(width - 0.4, width + 0.5, way_from_roads(point))
			path = maxf(path, 1.0 - smoothstep(2.5, 4.0, point.distance_to(CLEARING)))
			var beach := 1.0 if way_from_sea(point) < 16.0 else 0.4
			var sand := (1.0 - smoothstep(beach * 0.5, beach, above)) * (1.0 - path)
			var town := 1.0 - smoothstep(12.5, 14.5, maxf(absf(point.x - TOWN.x) * 0.9, absf(point.y - TOWN.y)))
			picture.set_pixel(x, y, Color(path * (1.0 - town), town, sand * (1.0 - town)))
	picture.resize(SIZE * Ground3D.DETAIL, SIZE * Ground3D.DETAIL, Image.INTERPOLATE_BILINEAR)
	ground.paint = Ground3D.pack_picture(picture)

# --- Pieces ---
func add(path: String, at: Vector2, degrees: float = 0.0, size: float = 1.0, height: float = 0.0) -> Node3D:
	JRPGProjectSetup.add_piece(map, container, path, Vector3(at.x, height, at.y), degrees)
	var piece := container.get_child(-1) as Node3D
	piece.name = path.get_file().get_basename().to_pascal_case()
	piece.scale = Vector3.ONE * size
	return piece

## Brackenford from outside: its walls, the roofs behind them and the gate.
func add_town() -> void:
	add("walls_and_fences/stone_doorway.glb", TOWN_GATE)
	for side: float in [-1.0, 1.0]:
		for i in 3:
			add("walls_and_fences/stone_wall.glb", TOWN_GATE + Vector2(side * (4.0 + i * 4.0), 0))
			add("walls_and_fences/stone_wall.glb", TOWN_GATE + Vector2(side * (4.0 + i * 4.0), 28))
		for i in 7:
			add("walls_and_fences/stone_wall.glb", TOWN_GATE + Vector2(side * 14.0, 2.0 + i * 4.0), 90.0)
	add("walls_and_fences/stone_wall.glb", TOWN_GATE + Vector2(0, 28))
	add("buildings/big_house.glb", TOWN + Vector2(-6, -5), 8.0)
	add("buildings/house.glb", TOWN + Vector2(8, -6), -90.0)
	add("buildings/house.glb", TOWN + Vector2(-8, 6), 90.0)
	add("buildings/small_house.glb", TOWN + Vector2(7, 6), 180.0)
	add("buildings/tower.glb", TOWN + Vector2(0, 9.5))
	add("things/signpost.glb", Vector2(-17.5, 20.5), 30.0)

func add_pass() -> void:
	add("walls_and_fences/stone_doorway.glb", PASS)
	for side: float in [-1.0, 1.0]:
		add("walls_and_fences/stone_wall.glb", PASS + Vector2(side * 4.0, 0))
		add("walls_and_fences/stone_wall.glb", PASS + Vector2(side * 8.0, 0))
		add("ruins/pillar.glb", PASS + Vector2(side * 2.9, 4.0))
	add("ruins/broken_pillar.glb", PASS + Vector2(-4.0, 10.0))
	add("ruins/rubble.glb", PASS + Vector2(4.6, 8.0), 40.0)

func add_shore() -> void:
	add("on_the_water/stone_bridge.glb", BRIDGE, 0.0, 1.0, WATER)
	add("on_the_water/pier_steps.glb", PIER + Vector2(-1, 0), 90.0, 1.0, WATER)
	for i in 3:
		add("on_the_water/pier.glb", PIER + Vector2(-4.0 - i * 4.0, 0), 90.0, 1.0, WATER)
	add("on_the_water/boat.glb", PIER + Vector2(-9.0, 2.6), 82.0, 1.0, WATER)
	add("buildings/small_house.glb", PIER + Vector2(9.0, 8.5), 180.0)
	add("things/barrels.glb", PIER + Vector2(4.5, 5.0), 20.0)
	add("things/crate.glb", PIER + Vector2(3.0, -3.0), 35.0)
	for at: Vector2 in [Vector2(-6, 6), Vector2(3, 9), Vector2(-10, -3)]:
		add("on_the_water/lily_pads.glb", LAKE + at, at.x * 20.0, 1.0, WATER)

func add_clearing() -> void:
	add("things/fallen_log.glb" if ResourceLoader.exists(PIECES + "things/fallen_log.glb") else "nature/fallen_log.glb", CLEARING + Vector2(-3.4, 2.6), 60.0)
	add("nature/stump.glb", CLEARING + Vector2(3.4, 3.0))
	add("ruins/pillar.glb", CLEARING + Vector2(-5.0, -6.0))
	add("ruins/broken_pillar.glb", CLEARING + Vector2(5.0, -6.0))

func add_young_trees() -> void:
	for at: Vector3 in [Vector3(-2.6, -0.4, 0.3), Vector3(-1.3, -1.7, 0.24), Vector3(0.4, -1.9, 0.33), Vector3(2.1, -1.2, 0.27), Vector3(3.0, 0.5, 0.31), Vector3(-0.6, -3.8, 0.36), Vector3(1.8, -3.6, 0.3)]:
		add("nature/tree.glb", YOUNG_TREES + Vector2(at.x, at.y), at.x * 70.0, at.z)
	# The water for them.
	add("things/barrel.glb", YOUNG_TREES + Vector2(-3.4, 1.8))

func add_nature() -> void:
	for i in 9000:
		var point := Vector2(rng.randf_range(-122, 122), rng.randf_range(-122, 122))
		var height := ground.get_height(Vector3(point.x, 0, point.y))
		var slope := get_slope(point)
		if height < WATER + 0.35 or slope > 0.75 or way_from_roads(point) < 3.4 or point.distance_to(CLEARING) < 10.0 or point.distance_to(YOUNG_TREES) < 6.0 or point.distance_to(LAKE_SHORE) < 5.0 \
				or absf(point.x - TOWN.x) < 18.0 and absf(point.y - TOWN.y) < 18.0 or point.distance_to(PIER + Vector2(8, 6)) < 9.0 \
				or JRPGGround.get_way_from(point, RIVER) < 4.4:
			continue
		var is_shore := way_from_sea(point) < 13.0
		var in_wood := point.distance_to(WOOD) < WOOD_RADIUS + bumps.get_noise_2dv(point) * 14.0
		var groves := shape.get_noise_2dv(point * 2.4 + Vector2(300, 0))
		var turn := rng.randf() * 360.0
		if is_shore:
			if rng.randf() < 0.05:
				add("nature/%s.glb" % ["rock", "big_rock", "pebbles"][rng.randi() % 3], point, turn)
		elif height > 4.5 or point.y < -62.0:
			if rng.randf() < 0.3 and has_room(point, 4.5):
				add("nature/%s.glb" % ["tall_pine", "small_pine", "tall_pine", "rock", "big_rock"][rng.randi() % 5], point, turn, rng.randf_range(0.85, 1.25))
		elif in_wood:
			if has_room(point, 3.6):
				add("nature/%s.glb" % ["tree", "big_tree", "tree", "tall_pine", "bush"][rng.randi() % 5], point, turn, rng.randf_range(0.85, 1.25))
		elif groves > 0.28:
			if has_room(point, 4.2):
				add("nature/%s.glb" % ["tree", "tree", "big_tree", "big_bush"][rng.randi() % 4], point, turn, rng.randf_range(0.85, 1.2))
		elif rng.randf() < 0.22:
			add("nature/%s.glb" % ["grass", "tall_grass", "flowers", "grass", "grass", "bush", "rock"][rng.randi() % 7], point, turn, rng.randf_range(0.9, 1.3))

## The height that is won in a metre.
func get_slope(point: Vector2) -> float:
	var at := Vector3(point.x, 0, point.y)
	return Vector2(ground.get_height(at + Vector3.RIGHT) - ground.get_height(at + Vector3.LEFT), ground.get_height(at + Vector3.BACK) - ground.get_height(at + Vector3.FORWARD)).length() / 2.0

func has_room(point: Vector2, distance: float) -> bool:
	var cell := Vector2i((point / 8.0).floor())
	for x in range(-1, 2):
		for y in range(-1, 2):
			for other: Vector2 in trees.get(cell + Vector2i(x, y), []):
				if other.distance_to(point) < distance:
					return false
	trees.get_or_add(cell, []).append(point)
	return true

## Whatever floats already has the height of the water.
func put_on_ground() -> void:
	for piece: Node3D in container.get_children():
		if not JRPGPieces.is_on_water(piece.scene_file_path):
			var low := 0.0 if piece.scene_file_path.contains("/walls_and_fences/") or piece.scene_file_path.contains("/buildings/") else 0.05 * piece.scale.y
			piece.position.y = snappedf(ground.get_height(piece.position) - low, 0.01)
		piece.position = piece.position.snappedf(0.01)
	for path: String in ["Events", "Spawns"]:
		for node: Node3D in map.get_node(path).get_children():
			if not node.is_in_group("floats") and not node.has_meta("height"):
				node.position.y = snappedf(ground.get_height(node.position), 0.01)
