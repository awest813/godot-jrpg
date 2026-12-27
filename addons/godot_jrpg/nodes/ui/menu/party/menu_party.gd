## Chooses who fights and in which order. The first press takes someone, and the second one puts them in
## another place, which swaps them with whoever is there.
class_name MenuParty extends Control

@export var row_scene: PackedScene

@onready var active_list: VBoxContainer = %Active
@onready var reserve_list: VBoxContainer = %Reserve
@onready var help: Label = %Help

## Who is in each place. An empty place is null. The first ones, up to [member Party.max_active], fight.
var places: Array[Player] = []
var rows: Array[Button] = []
## The place that was taken, or -1.
var taken: int = -1

func _ready() -> void:
	MenuManager.register_menu(self)
	build()
	rows[0].grab_focus()

func _exit_tree() -> void:
	MenuManager.unregister_menu(self)

func handle_back() -> bool:
	if taken < 0:
		return false
	var row := rows[taken]
	taken = -1
	update_rows()
	row.grab_focus()
	return true

func build() -> void:
	for row in rows:
		row.get_parent().remove_child(row)
		row.queue_free()
	rows.clear()
	var party := GameManager.party
	places = party.players.duplicate()
	places.resize(party.max_active)
	places.append_array(party.reserve)
	# A place to send someone to wait.
	places.append(null)
	for i in places.size():
		var row: Button = row_scene.instantiate()
		row.pressed.connect(_on_row_pressed.bind(i))
		(active_list if i < party.max_active else reserve_list).add_child(row)
		rows.append(row)
	for i in rows.size():
		var is_active := i < party.max_active
		var first := 0 if is_active else party.max_active
		var last := party.max_active - 1 if is_active else rows.size() - 1
		rows[i].focus_neighbor_top = rows[maxi(i - 1, first)].get_path()
		rows[i].focus_neighbor_bottom = rows[mini(i + 1, last)].get_path()
		rows[i].focus_neighbor_left = rows[mini(i - first, party.max_active - 1)].get_path()
		rows[i].focus_neighbor_right = rows[mini(party.max_active + i - first, rows.size() - 1)].get_path()
	update_rows()

func update_rows() -> void:
	for i in rows.size():
		var player := places[i]
		rows[i].icon = player.face if player else null
		rows[i].text = "%s   %s %d\n%s %d/%d" % [tr(player.name), tr("Lv."), player.level, tr("HP"), player.current_hp, player.get_max_hp()] \
				if player else "---"
		rows[i].modulate = Color(1.0, 0.85, 0.35) if i == taken else Color.WHITE
	help.text = tr("Who changes places?") if taken < 0 else tr("Where does %s go?") % (tr(places[taken].name))

func _on_row_pressed(index: int) -> void:
	if taken < 0:
		if places[index]:
			taken = index
			update_rows()
		return
	var from := taken
	taken = -1
	var player := places[from]
	places[from] = places[index]
	places[index] = player
	var max_active := GameManager.party.max_active
	var is_someone := func(other: Player): return other != null
	var is_done := GameManager.party.arrange(places.slice(0, max_active).filter(is_someone), places.slice(max_active).filter(is_someone))
	build()
	if not is_done:
		help.text = tr("Someone who can stand has to fight.")
	var place := places.find(player)
	rows[place].grab_focus()
