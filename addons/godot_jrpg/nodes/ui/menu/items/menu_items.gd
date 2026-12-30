## Shows what the party carries, and uses it on the members.
class_name MenuItems extends Control

enum States {FILTER, LIST, MEMBER}
enum Filters {ITEMS, EQUIPMENT, KEY}

@export var row_scene: PackedScene
@export var member_scene: PackedScene

@onready var filter_buttons: Array[Button] = [%Items, %Equipment, %Key]
@onready var sort_button: Button = %Sort
@onready var list: VBoxContainer = %List
@onready var description: Label = %Description
@onready var details: Label = %Details
@onready var member_list: VBoxContainer = %Members

var party: Party = GameManager.party
var state: States = States.FILTER
var filter: Filters = Filters.ITEMS
## What the rows of the list are.
var things: Array[Stuff] = []
## What is being used.
var chosen: Item

func _ready() -> void:
	MenuManager.register_menu(self)
	for i in filter_buttons.size():
		filter_buttons[i].focus_entered.connect(_on_filter_focused.bind(i))
		filter_buttons[i].pressed.connect(go_to_list)
	sort_button.pressed.connect(_on_sort_pressed)
	fill_members()
	fill_list()
	if things:
		go_to_list()
	else:
		filter_buttons[filter].grab_focus()

func _exit_tree() -> void:
	MenuManager.unregister_menu(self)

func handle_back() -> bool:
	match state:
		States.MEMBER:
			go_to_list(chosen)
			return true
		States.LIST:
			go_to_filters()
			return true
	return false

func _unhandled_input(event: InputEvent) -> void:
	if UI.is_locked or state == States.MEMBER:
		return
	for action: String in ["previous", "next"]:
		if event.is_action_pressed(action):
			get_viewport().set_input_as_handled()
			filter = posmod(filter + (1 if action == "next" else -1), Filters.size()) as Filters
			go_to_filters()

# --- States ---
func go_to_filters() -> void:
	state = States.FILTER
	filter_buttons[filter].grab_focus()

## Focuses the row of [param stuff], or the first one.
func go_to_list(stuff: Stuff = null) -> void:
	if things.is_empty():
		go_to_filters()
		return
	state = States.LIST
	list.get_child(maxi(things.find(stuff), 0)).grab_focus()

func go_to_members(item: Item) -> void:
	chosen = item
	state = States.MEMBER
	member_list.get_child(0).grab_focus()

# --- List ---
func is_shown(stuff: Stuff) -> bool:
	match filter:
		Filters.KEY:
			return stuff.is_key
		Filters.EQUIPMENT:
			return stuff is ItemEquippable and not stuff.is_key
	return stuff is Item and not stuff.is_key

func fill_list() -> void:
	MemberMenu.clear(list)
	things.clear()
	for stuff: Stuff in party.inventory.items.keys() + party.inventory.equippables.keys():
		if is_shown(stuff):
			things.append(stuff)
	for i in filter_buttons.size():
		filter_buttons[i].modulate = Color(1.0, 0.85, 0.35) if i == filter else Color.WHITE
	for stuff in things:
		var row: Button = row_scene.instantiate()
		row.text = tr(stuff.display_name)
		row.icon = stuff.icon
		row.get_node("Price").text = "x%d" % party.inventory.get_amount(stuff)
		row.modulate.a = 1.0 if not stuff is Item or can_use(stuff) else 0.6
		row.pressed.connect(_on_row_pressed.bind(stuff))
		row.focus_entered.connect(_on_row_focused.bind(stuff))
		list.add_child(row)
	MemberMenu.close_list(list)

## Whether an item can be used here, and not only in a battle.
func can_use(item: Item) -> bool:
	return item.used_on != Item.USED_ON.BATTLE and item.effects != null and not item.effects.entries.is_empty()

func show_details(stuff: Stuff) -> void:
	description.text = tr(stuff.description)
	details.text = ""
	if stuff is ItemEquippable:
		var lines: PackedStringArray = [StatsView.describe(stuff)]
		for member in party.get_members():
			lines.append("%s: %s" % [tr(member.name), compare(member, stuff)])
		details.text = "\n".join(lines)
	elif stuff.used_on == Item.USED_ON.BATTLE:
		details.text = tr("Only in battle.")
	elif MenuMixing.describe(stuff):
		details.text = MenuMixing.describe(stuff)
	member_list.visible = stuff is Item and can_use(stuff) and EffectTravel.find_in(stuff.effects) == null

## What changes for a member who wears it.
static func compare(member: Player, item: ItemEquippable) -> String:
	if member.equip.get_slot_for(item).item == item:
		return TranslationServer.translate("wears it")
	if not member.can_equip(item):
		return TranslationServer.translate("can't use it")
	var changes := StatsView.compare(member, member.preview_equipment(member.equip.get_slot_for(item), item))
	return changes if changes else String(TranslationServer.translate("no change"))

# --- Members ---
func fill_members() -> void:
	MemberMenu.clear(member_list)
	for member in party.get_members():
		var row: Button = member_scene.instantiate()
		row.custom_minimum_size.y = 40
		row.icon = member.face
		row.pressed.connect(_on_member_pressed.bind(member))
		member_list.add_child(row)
	MemberMenu.close_list(member_list)
	update_members()

func update_members() -> void:
	var members := party.get_members()
	for i in members.size():
		var member := members[i]
		(member_list.get_child(i) as Button).text = "%s  %s\n%s %d/%d  %s %d/%d" % [tr(member.name),
				", ".join(member.status.map(func(status: Status): return tr(status.name))),
				tr("HP"), member.current_hp, member.get_max_hp(), tr("MP"), member.current_mp, member.get_max_mp()]

## Returns false, using nothing, if it would do nothing.
func use(item: Item, targets: Array[Player]) -> bool:
	var helped := targets.filter(item.is_useful)
	if helped.is_empty():
		description.text = tr("It would do nothing now.")
		Audio.play_sfx(Audio.sounds.denied)
		return false
	for target: Player in helped:
		item.apply_effects(target)
	Audio.play_sfx(item.vfx.sound if item.vfx and item.vfx.sound else Audio.sounds.heal)
	item.consume(party.inventory)
	update_members()
	return true

# --- Signals ---
func _on_filter_focused(index: int) -> void:
	state = States.FILTER
	filter = index as Filters
	fill_list()
	description.text = "" if things else tr("There is nothing here.")
	details.text = ""
	member_list.visible = filter != Filters.EQUIPMENT

func _on_sort_pressed() -> void:
	party.inventory.sort()
	fill_list()

func _on_row_focused(stuff: Stuff) -> void:
	state = States.LIST
	show_details(stuff)

func _on_row_pressed(stuff: Stuff) -> void:
	if not stuff is Item or not can_use(stuff):
		return
	var flight := EffectTravel.find_in(stuff.effects)
	if flight:
		var problem := MenuMap.get_problem(flight)
		if problem:
			details.text = problem
			Audio.play_sfx(Audio.sounds.denied)
		else:
			MenuMap.open_to_fly(flight, stuff.consume.bind(party.inventory))
		return
	if stuff.targets and stuff.targets.scope == Target.Scope.ALL:
		if use(stuff, party.get_members()):
			var index := things.find(stuff)
			fill_list()
			go_to_list(stuff if things.has(stuff) else things[mini(index, things.size() - 1)] if things else null)
	else:
		go_to_members(stuff)

func _on_member_pressed(member: Player) -> void:
	if chosen == null or state != States.MEMBER or not use(chosen, [member]):
		return
	if party.inventory.get_amount(chosen) > 0:
		# Someone else may need another one.
		var index := things.find(chosen)
		list.get_child(index).get_node("Price").text = "x%d" % party.inventory.get_amount(chosen)
	else:
		chosen = null
		fill_list()
		go_to_list()
