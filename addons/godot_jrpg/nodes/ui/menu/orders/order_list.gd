## What each member of the party was told to do in the battles, in rows that change with a press, or with left and
## right. The menu and the battles use it.
class_name OrderList extends VBoxContainer

## What the focused order means.
signal described(text: String)
signal order_changed(member: Player)

const MANUAL := "You choose"
const MANUAL_DESCRIPTION := "You choose everything they do."
const ORDER_COLOR := Color(1.0, 0.86, 0.45)

@export var row_scene: PackedScene
## 0 is the one of the theme.
@export var font_size: int = 0

var options: PartyOrderList
var members: Array[Player] = []

static func get_order_name(order: PartyOrder) -> String:
	return order.display_name if order else MANUAL

## The first row changes everybody. [param chosen] gets the cursor.
func open(_members: Array[Player], chosen: Player = null) -> void:
	options = PartyOrderList.get_for_game()
	members = _members
	MemberMenu.clear(self)
	if members.size() > 1:
		add_row(members)
	for member in members:
		add_row([member])
	MemberMenu.close_list(self)
	show_orders()
	get_child(maxi(members.find(chosen), 0) + (1 if members.size() > 1 and chosen else 0)).grab_focus()

func add_row(who: Array[Player]) -> void:
	var row := row_scene.instantiate() as Button
	row.set_meta(&"who", who)
	add_child(row)
	if font_size:
		row.add_theme_font_size_override("font_size", font_size)
		(row.get_node("%Order") as Label).add_theme_font_size_override("font_size", font_size)
	row.pressed.connect(change.bind(who, 1))
	row.gui_input.connect(_on_row_input.bind(who))
	row.focus_entered.connect(describe.bind(who))

func change(who: Array[Player], step: int) -> void:
	var order := options.get_next(who[0].order, step)
	for member in who:
		member.order = order
		order_changed.emit(member)
	show_orders()
	describe(who)

func show_orders() -> void:
	for row in get_children():
		var who: Array[Player] = row.get_meta(&"who")
		var is_same := who.all(func(member: Player): return member.order == who[0].order)
		row.text = tr(who[0].name) if who.size() == 1 else tr("Everybody")
		(row.get_node("%Order") as Label).text = tr(get_order_name(who[0].order)) if is_same else "---"

func describe(who: Array[Player]) -> void:
	var order := who[0].order
	described.emit(tr(order.description if order else MANUAL_DESCRIPTION))

func _on_row_input(event: InputEvent, who: Array[Player]) -> void:
	for action: String in ["ui_left", "ui_right"]:
		if event.is_action_pressed(action):
			accept_event()
			Audio.play_sfx(Audio.sounds.cursor)
			change(who, 1 if action == "ui_right" else -1)
