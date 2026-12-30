## Shows the [WorldMap]: where the party is, the places they know and where the quests go on. From here they can go back
## to a place where they were.
class_name MenuMap extends Control

const NEWS_COLOR := Color(1.0, 0.86, 0.45)

@export var row_scene: PackedScene

@onready var title: Label = %Title
@onready var view: WorldMapView = %View
@onready var list: VBoxContainer = %List
@onready var details: RichTextLabel = %Details

var world: WorldMap = GameManager.world_map
var map: Map3D
var places: Array[WorldPlace] = []
## The place where the player pressed once. The second time, the party goes.
var asked: WorldPlace
var is_leaving: bool = false

## Only where the map of the world shows the party.
static func is_available() -> bool:
	var scene := SceneFlow.get_active_scene() as Map3D
	return scene != null and GameManager.world_map != null and GameManager.world_map.shows(scene.scene_file_path)

func _ready() -> void:
	map = SceneFlow.get_active_scene() as Map3D
	MenuManager.register_menu(self)
	title.text = tr(world.display_name)
	view.show_world(world, map)
	places = view.places.filter(func(place: WorldPlace): return place.kind != WorldPlace.Kind.REGION)
	for place in places:
		var row: Button = row_scene.instantiate()
		row.text = tr(place.display_name)
		row.modulate.a = 1.0 if place.map == "" or place.is_visited() else 0.6
		row.get_node("Price").text = "★" if view.quests.has(place) else ""
		row.focus_entered.connect(show_place.bind(place))
		row.pressed.connect(_on_place_pressed.bind(place))
		list.add_child(row)
	MemberMenu.close_list(list)
	if places:
		list.get_child(maxi(places.find(world.find_place(map.scene_file_path)), 0)).grab_focus()
	else:
		grab_focus()

func _exit_tree() -> void:
	MenuManager.unregister_menu(self)

func handle_back() -> bool:
	if asked == null:
		return is_leaving
	show_place(asked)
	return true

## The button that opened it closes it too.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("map") and not UI.is_locked and not is_leaving:
		get_viewport().set_input_as_handled()
		queue_free()

func show_place(place: WorldPlace) -> void:
	asked = null
	view.chosen = place
	details.clear()
	details.add_text(tr(place.description))
	for quest: Quest in view.quests.get(place, []):
		var entry: QuestLog.Entry = GameManager.quests.entries[quest]
		add_line("★ " + quest.steps[entry.step].get_text(entry.defeated), NEWS_COLOR)
	if place.has_map(map.scene_file_path):
		add_line(tr("You are here."), Color(1, 1, 1, 0.6))
	elif world.can_travel_to(place, map):
		add_line(tr("Press to go there."), Color(0.7, 0.9, 1.0))
	elif place.map and not place.is_visited():
		add_line(tr("You haven't been there yet."), Color(1, 1, 1, 0.6))

func add_line(text: String, color: Color) -> void:
	if details.get_parsed_text():
		details.newline()
	details.push_color(color)
	details.add_text(text)
	details.pop()

func _on_place_pressed(place: WorldPlace) -> void:
	if is_leaving:
		return
	if not world.can_travel_to(place, map):
		Audio.play_sfx(Audio.sounds.cancel)
	elif asked != place:
		asked = place
		details.clear()
		add_line(tr("Go to %s? Press again.") % tr(place.display_name), NEWS_COLOR)
	else:
		is_leaving = true
		MenuManager.close_all()
		SceneFlow.travel.call_deferred(world, place)
