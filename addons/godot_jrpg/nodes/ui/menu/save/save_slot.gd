## A saved game in a list: where, who, for how long and when.
class_name SaveSlot extends UIButton

const FACE_SIZE := Vector2(40, 40)
## More faces than these don't fit.
const MOST_FACES := 5

@onready var number_label: Label = %Number
@onready var place_label: Label = %Place
@onready var leader_label: Label = %Leader
@onready var faces: HBoxContainer = %Faces
@onready var played_label: Label = %Played
@onready var date_label: Label = %Date

var path: String = ""

## [param entry] is one of [method SaveState.get_all_saves].
func show_save(number: int, entry: Dictionary) -> void:
	path = entry.path
	var save := SaveState.read(path)
	number_label.text = str(number)
	date_label.text = format_date(entry.time)
	disabled = save == null or not save.is_compatible()
	if disabled:
		modulate.a = 0.5
		place_label.text = tr("This game can't be opened")
		leader_label.text = tr("It is from another version.")
		played_label.text = ""
		return
	place_label.text = tr(save.get_place())
	var players: Array = save.party_data.players
	leader_label.text = "%s   %s %d   %s %d" % [players[0].name, tr("Lv."), players[0].level, tr("Day"), save.day]
	played_label.text = format_time(save.time_played)
	for data: Dictionary in players.slice(0, MOST_FACES):
		# A game may have lost a character since.
		var member := save.load_id(data.id) as Player if SaveState.has_file(data.id) else null
		if member and member.face:
			add_face(member.face)

## For a new file.
func show_new() -> void:
	number_label.text = "+"
	place_label.text = tr("A new file")
	leader_label.hide()
	($Row/Dates as Control).hide()

func add_face(texture: Texture2D) -> void:
	var face := TextureRect.new()
	face.texture = texture
	face.custom_minimum_size = FACE_SIZE
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	faces.add_child(face)

## In hours and minutes.
static func format_time(seconds: int) -> String:
	return "%d:%02d" % [seconds / 3600, seconds / 60 % 60]

static func format_date(time: Dictionary) -> String:
	return "%02d/%02d/%04d %02d:%02d" % [time.day, time.month, time.year, time.hour, time.minute]
