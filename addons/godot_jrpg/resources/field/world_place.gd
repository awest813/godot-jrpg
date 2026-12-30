## Something with a name on a [WorldMap]: a town, a cave, a region.
class_name WorldPlace extends Resource

const EDITOR_TEXT := "{display_name}"

enum Kind {
	TOWN,
	DUNGEON,
	CAMP,
	## A way to somewhere else, like a pass.
	GATE,
	## Anything else worth a mark.
	POINT,
	## Only its name is written, over the land.
	REGION,
}

@export var display_name: String
@export_multiline var description: String
@export var kind: Kind = Kind.TOWN
## In metres, X and Z of the world map.
@export var position: Vector2
## The map that is entered there. Empty is a place of the world map itself.
@export_file_path("*.tscn") var map: String
## More maps that are inside of it, like the houses of a town. In them, the player is shown here.
@export var inner_maps: PackedStringArray = []
@export_group("Travel")
## The player can come here from far away, once the party was in it.
@export var can_travel_here: bool = true
## The [Marker3D] of the world map where they arrive. Empty is the one of who leaves the map, like "FromCave".
@export var arrival: StringName
@export_group("Secret")
## It isn't on the map until the party was there.
@export var is_secret: bool = false
## It is only on the map while this is true. Empty is always.
@export var condition: Condition

## The switch that remembers that the party was in a map.
static func get_visit_switch(map_path: String) -> String:
	return "%s/visited" % map_path.get_file().get_basename()

func has_map(path: String) -> bool:
	return path != "" and (ResourceUID.ensure_path(map) == path or Array(inner_maps).any(func(inner: String): return ResourceUID.ensure_path(inner) == path))

func is_visited() -> bool:
	return map != "" and GameManager.get_switch(get_visit_switch(ResourceUID.ensure_path(map)))

func is_known() -> bool:
	return (not is_secret or is_visited()) and (condition == null or condition.is_met())

## Whether the party can come here from far away now.
func can_be_reached() -> bool:
	return can_travel_here and is_known() and is_visited()

func get_arrival() -> StringName:
	return arrival if arrival else MapExit3D.get_arrival_name(ResourceUID.ensure_path(map))
