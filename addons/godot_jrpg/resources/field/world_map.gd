## The map that the player opens to see where they are, and to go back to a town that they know. It shows one [Map3D],
## the outdoors, with the places that can be entered from there.
##
## The Database draws its picture and finds its places. See [ProjectOptions] for the one of the game.
class_name WorldMap extends Resource

const EDITOR_REQUIRED: PackedStringArray = ["map", "picture"]

@export var display_name: String
## The [Map3D] that it shows.
@export_file_path("*.tscn") var map: String
@export var picture: Texture2D
## What the picture shows, in metres: X and Z of the map.
@export var area: Rect2 = Rect2(-128, -128, 256, 256)
@export var places: Array[WorldPlace] = []
## The player can choose a place where the party was, and appear there. A map can forbid it: see
## [member Map3D.allows_travel].
@export var allows_travel: bool = true
## They can only do it while this is true, like after learning a spell. Empty is always.
@export var travel_condition: Condition

func is_map(path: String) -> bool:
	return path != "" and ResourceUID.ensure_path(map) == path

## Where a map is, or null.
func find_place(path: String) -> WorldPlace:
	for place in places:
		if place and place.has_map(path):
			return place
	return null

## Whether it shows where the party is when it is in this map.
func shows(path: String) -> bool:
	return is_map(path) or find_place(path) != null

func get_known_places() -> Array[WorldPlace]:
	return places.filter(func(place: WorldPlace): return place and place.is_known())

## From 0 to 1 in the picture.
func to_picture(point: Vector2) -> Vector2:
	return (point - area.position) / area.size

func can_travel_from(from: Map3D) -> bool:
	return allows_travel and from != null and from.allows_travel and (travel_condition == null or travel_condition.is_met())

func can_travel_to(place: WorldPlace, from: Map3D) -> bool:
	return can_travel_from(from) and place.can_be_reached() and not place.has_map(from.scene_file_path)

## The same with a spell or a thing, which the player can also use where [member allows_travel] is off.
func can_fly_from(from: Map3D, flight: EffectTravel) -> bool:
	return from != null and from.allows_flight and (flight.works_inside or from.allows_travel)

## Whoever is inside of a dungeon can also go to its entrance.
func can_fly_to(place: WorldPlace, from: Map3D, flight: EffectTravel) -> bool:
	return can_fly_from(from, flight) and place.can_be_reached() and (not from.allows_travel or not place.has_map(from.scene_file_path))

## The quests whose next step is in each place.
func get_quests(log_of_game: QuestLog) -> Dictionary[WorldPlace, Array]:
	var found: Dictionary[WorldPlace, Array] = {}
	for quest in log_of_game.get_quests(true):
		var step := quest.steps[log_of_game.entries[quest].step] if quest.steps else null
		var place := find_place(ResourceUID.ensure_path(step.map)) if step and step.map else null
		if place and place.is_known():
			found.get_or_add(place, []).append(quest)
	return found
