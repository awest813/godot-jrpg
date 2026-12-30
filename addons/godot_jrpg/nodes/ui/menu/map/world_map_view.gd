## The picture of a [WorldMap] with its places, the party and the quests.
class_name WorldMapView extends Control

const MARK := 6.5
const NAME_SIZE := 11
const REGION_SIZE := 10
const REGION_COLOR := Color(1.0, 0.97, 0.88, 0.85)
const CHOSEN_COLOR := Color(1.0, 0.86, 0.45)

var world: WorldMap
var places: Array[WorldPlace] = []
var quests: Dictionary[WorldPlace, Array] = {}
var chosen: WorldPlace
## From 0 to 1 in the picture.
var party_place: Vector2
var party_angle: float = 0.0
## False in a map that has no place on it.
var shows_party: bool = true
var time: float = 0.0

func _process(delta: float) -> void:
	time += delta
	queue_redraw()

func show_world(_world: WorldMap, map: Map3D) -> void:
	world = _world
	places = world.get_known_places()
	quests = world.get_quests(GameManager.quests)
	if world.is_map(map.scene_file_path):
		party_place = world.to_picture(Vector2(map.player.global_position.x, map.player.global_position.z))
		party_angle = map.player.model.global_rotation.y
	else:
		var place := world.find_place(map.scene_file_path)
		shows_party = place != null
		if place:
			party_place = world.to_picture(place.position)

## As big as it can be, without changing its shape.
func get_picture_area() -> Rect2:
	var shape := world.area.size
	var scale_to_fit := minf(size.x / shape.x, size.y / shape.y)
	return Rect2((size - shape * scale_to_fit) / 2.0, shape * scale_to_fit)

func _draw() -> void:
	if world == null:
		return
	var area := get_picture_area()
	var font := get_theme_default_font()
	if world.picture:
		draw_texture_rect(world.picture, area, false)
	draw_rect(area, WorldMapPainter.INK, false, 2.0)
	for place in places:
		if place.kind == WorldPlace.Kind.REGION:
			WorldMapPainter.draw_text(self, font, tr(place.display_name), get_point(area, place), REGION_SIZE, REGION_COLOR, 3)
	for place in places:
		if place.kind != WorldPlace.Kind.REGION and place != chosen:
			draw_place(area, place, font)
	if chosen and places.has(chosen):
		draw_place(area, chosen, font)
	var pulse := 0.5 + 0.5 * sin(time * 5.0)
	if shows_party:
		WorldMapPainter.draw_arrow(self, area.position + party_place * area.size, party_angle, 6.0 + pulse)

func get_point(area: Rect2, place: WorldPlace) -> Vector2:
	return area.position + world.to_picture(place.position) * area.size

func draw_place(area: Rect2, place: WorldPlace, font: Font) -> void:
	var point := get_point(area, place)
	var is_chosen := place == chosen
	if is_chosen:
		draw_circle(point, MARK * 1.9 + sin(time * 5.0), Color(CHOSEN_COLOR, 0.4), true, -1.0, true)
	WorldMapPainter.draw_mark(self, place.kind, point, MARK * (1.2 if is_chosen else 1.0), 1.0 if place.map == "" or place.is_visited() else 0.6)
	if is_chosen:
		# Inside of the picture, also at its borders.
		var half := font.get_string_size(tr(place.display_name), HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE).x / 2.0 + 4.0
		var at := Vector2(clampf(point.x, area.position.x + half, maxf(area.end.x - half, area.position.x + half)), point.y - MARK * 2.0)
		if at.y - NAME_SIZE < area.position.y:
			at.y = point.y + MARK * 2.0 + NAME_SIZE
		WorldMapPainter.draw_text(self, font, tr(place.display_name), at, NAME_SIZE, CHOSEN_COLOR)
	if quests.has(place):
		WorldMapPainter.draw_star(self, point + Vector2(MARK, -MARK) * 1.1, 6.0)
