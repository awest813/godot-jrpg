## The small map in a corner of the screen, while the player walks: what is around, the exits, who has something new to
## say, and where the quests go on. Each [Map3D] has one, and the player can turn it off in the settings.
class_name CornerMap extends Control

enum Mode {OFF, NORTH_UP, TURNING}

const SHADER := preload("res://addons/godot_jrpg/nodes/ui/corner_map/corner_map.gdshader")
## From the middle to the border, in metres. It sees further in a wide land, and on a [Mount].
const REACH := 20.0
const LAND_REACH := 34.0
const RIDING := 1.4
const FADE_SPEED := 5.0
## Between two looks at who is there, in seconds.
const INTERVAL := 0.25
const MARK := 4.5
const PERSON_COLOR := Color(1.0, 0.98, 0.9)
const NEWS_COLOR := Color(1.0, 0.82, 0.25)
## Paper over a picture taken from above, so that it looks drawn.
const OLD := 0.22
## And how much brighter it is.
const LIGHT := 1.6

var map: Map3D
var picture_camera: MapCamera
## What the picture shows, in metres.
var area: Rect2
var reach: float = REACH
var wait: float = 0.0
## The angle of the camera, or 0 when the north is up.
var turn: float = 0.0
var time: float = 0.0
var ground := ColorRect.new()
var exits: Array[MapExit3D] = []
## Who can be talked to, and the boards with requests.
var people: Array[MapEvent3D] = []
## Of the [WorldMap], when the map is the one that it shows.
var places: Array[WorldPlace] = []
## Where the next steps of the quests are, in metres.
var goals: Array[Vector2] = []

func _ready() -> void:
	hide()
	set_process(false)

## The map calls it when the player is there.
func start(_map: Map3D) -> void:
	map = _map
	GameSettings.load_file()
	reach = get_reach()
	modulate.a = 0.0
	var look := ShaderMaterial.new()
	look.shader = SHADER
	ground.material = look
	ground.show_behind_parent = true
	ground.mouse_filter = MOUSE_FILTER_IGNORE
	ground.set_anchors_preset(PRESET_FULL_RECT)
	add_child(ground)
	find_picture()
	set_process(true)

## The one of the map, or the one of the [WorldMap], or else a new one from above.
func find_picture() -> void:
	var picture := map.map_picture
	area = map.map_picture_area
	var world: WorldMap = GameManager.world_map
	if picture == null and is_land() and world.picture:
		picture = world.picture
		area = world.area
	elif picture == null:
		picture_camera = MapCamera.new(map)
		map.add_child(picture_camera)
		area = picture_camera.area
		picture = picture_camera.get_texture()
		set_look("old", OLD)
		set_look("light", LIGHT)
	set_look("picture", picture)
	set_look("has_picture", true)

func set_look(property: StringName, value: Variant) -> void:
	(ground.material as ShaderMaterial).set_shader_parameter(property, value)

func is_land() -> bool:
	return GameManager.world_map != null and GameManager.world_map.is_map(map.scene_file_path)

func get_reach() -> float:
	return (LAND_REACH if is_land() else REACH) * (RIDING if map.player.riding.is_on() else 1.0)

func should_show() -> bool:
	return GameSettings.corner_map != Mode.OFF and GameManager.game_state == GameManager.GameStates.MAP and GameManager.can_act \
			and not SceneFlow.is_changing and MenuManager.stack.is_empty()

func _process(delta: float) -> void:
	modulate.a = move_toward(modulate.a, 1.0 if should_show() else 0.0, delta * FADE_SPEED)
	visible = modulate.a > 0.0
	if not visible:
		wait = 0.0
		return
	time += delta
	wait -= delta
	if wait <= 0.0:
		wait = INTERVAL
		look_around()
	reach = lerpf(reach, get_reach(), 1.0 - exp(-delta * 4.0))
	turn = map.get_viewport().get_camera_3d().global_rotation.y if GameSettings.corner_map == Mode.TURNING and map.get_viewport().get_camera_3d() else 0.0
	set_look("middle", (get_middle() - area.position) / area.size)
	set_look("reach", Vector2.ONE * reach / area.size)
	set_look("turn", turn)
	queue_redraw()

func get_middle() -> Vector2:
	return get_place(map.player)

static func get_place(node: Node3D) -> Vector2:
	return Vector2(node.global_position.x, node.global_position.z)

## In this control. [param stays] keeps what is further away at the border.
func to_corner(point: Vector2, stays: bool = false) -> Vector2:
	var way := (point - get_middle()).rotated(turn) / reach
	return size / 2.0 + (way.limit_length(0.78) if stays else way) * size.x / 2.0

func is_near(point: Vector2) -> bool:
	return point.distance_to(get_middle()) < reach * 0.92

# --- What there is ---
func look_around() -> void:
	exits.clear()
	people.clear()
	for event in get_tree().get_nodes_in_group("event"):
		if not map.is_ancestor_of(event) or not event.is_present:
			continue
		if event is MapExit3D:
			exits.append(event)
		elif event is NPC3D or event is NoticeBoard3D:
			people.append(event)
	places.clear()
	if is_land():
		places = GameManager.world_map.get_known_places().filter(func(place: WorldPlace): return place.map == "" and place.kind != WorldPlace.Kind.REGION)
	goals.clear()
	for quest in GameManager.quests.get_quests(true):
		var goal: Variant = find_goal(GameManager.quests.get_step(quest))
		if goal != null and not goals.has(goal):
			goals.append(goal)

## Where a step of a quest is, in metres, or the way that leads there. Null if nobody knows.
func find_goal(step: QuestStep) -> Variant:
	if step == null or step.map == "":
		return null
	var target := ResourceUID.ensure_path(step.map)
	if target == map.scene_file_path:
		var node := map.find_child(step.goal, true, false) as Node3D if step.goal else null
		return get_place(node) if node and node.is_visible_in_tree() else null
	var world: WorldMap = GameManager.world_map
	var way := find_exit(target)
	if way == null and world:
		var place: WorldPlace = world.find_place(target)
		if is_land() and place and place.is_known():
			return place.position
		way = find_exit(ResourceUID.ensure_path(world.map))
	if way == null and exits.size() == 1:
		way = exits[0]
	return get_place(way) if way else null

func find_exit(target: String) -> MapExit3D:
	for way in exits:
		if ResourceUID.ensure_path(way.target_map) == target:
			return way
	return null

## The mark of the place that an exit leads to.
func get_exit_kind(way: MapExit3D) -> WorldPlace.Kind:
	var place: WorldPlace = GameManager.world_map.find_place(ResourceUID.ensure_path(way.target_map)) if GameManager.world_map else null
	return place.kind if place and place.is_known() else WorldPlace.Kind.GATE

static func has_news(person: MapEvent3D) -> bool:
	return person.has_news()

# --- Drawing ---
func _draw() -> void:
	var font := get_theme_default_font()
	for place in places:
		if is_near(place.position):
			WorldMapPainter.draw_mark(self, place.kind, to_corner(place.position), MARK)
	for way in exits:
		if is_instance_valid(way) and is_near(get_place(way)):
			WorldMapPainter.draw_mark(self, get_exit_kind(way), to_corner(get_place(way)), MARK)
	for person in people:
		if not is_instance_valid(person) or not is_near(get_place(person)):
			continue
		var at := to_corner(get_place(person))
		if has_news(person):
			draw_circle(at, 5.0, WorldMapPainter.INK, true, -1.0, true)
			WorldMapPainter.draw_text(self, font, "!", at + Vector2(0.0, 4.5), 12, NEWS_COLOR, 2)
		else:
			draw_circle(at, 2.8, WorldMapPainter.INK, true, -1.0, true)
			draw_circle(at, 1.9, PERSON_COLOR, true, -1.0, true)
	WorldMapPainter.draw_arrow(self, size / 2.0, map.player.model.global_rotation.y - turn, 4.5)
	WorldMapPainter.draw_text(self, font, tr("N"), size / 2.0 + Vector2.UP.rotated(turn) * size.x / 2.0 + Vector2(0.0, 4.0), 10, Color.WHITE)
	for goal in goals:
		WorldMapPainter.draw_star(self, to_corner(goal, true), 5.5 + 0.7 * sin(time * 4.0))
