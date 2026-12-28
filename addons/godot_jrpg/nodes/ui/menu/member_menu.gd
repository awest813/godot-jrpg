## A menu about one member of the party. [code]previous[/code] and [code]next[/code] go to the others.
@abstract class_name MemberMenu extends Control

@export var player: Player

func _ready() -> void:
	MenuManager.register_menu(self)
	refresh()

func _exit_tree() -> void:
	MenuManager.unregister_menu(self)

func _unhandled_input(event: InputEvent) -> void:
	if UI.is_locked:
		return
	for action: String in ["previous", "next"]:
		if event.is_action_pressed(action):
			get_viewport().set_input_as_handled()
			change_member(1 if action == "next" else -1)

func change_member(step: int) -> void:
	var members := GameManager.party.get_members()
	if members.size() > 1:
		player = members[posmod(members.find(player) + step, members.size())]
		refresh()

## Shows everything about [member player] again, with the focus where the menu starts.
@abstract func refresh() -> void

## The name, the class and the level.
func get_header() -> String:
	var class_text := ", " + tr(player.player_class.name) if player.player_class else ""
	return "%s%s   %s %d" % [tr(player.name), class_text, tr("Lv."), player.level]

## Leaves a list empty, at once.
static func clear(list: Node) -> void:
	for row in list.get_children():
		list.remove_child(row)
		row.queue_free()

## Up and down stay in the list, and left and right don't leave it.
static func close_list(list: Node) -> void:
	var rows := list.get_children().filter(func(row: Control): return row.visible)
	for i in rows.size():
		var row := rows[i] as Control
		row.focus_neighbor_top = rows[maxi(i - 1, 0)].get_path()
		row.focus_neighbor_bottom = rows[mini(i + 1, rows.size() - 1)].get_path()
		row.focus_neighbor_left = row.get_path()
		row.focus_neighbor_right = row.get_path()
