## Shows the [MonsterBook]: a page for each enemy that the player met, with its body and what they know about it. The
## strength of one is known after beating it, and the rest when it is seen in a battle.
class_name MenuMonsters extends Control

const DIM := Color(1, 1, 1, 0.6)
const TITLE_COLOR := Color(1.0, 0.86, 0.45)
const UNKNOWN := "???"

@export var row_scene: PackedScene

@onready var title: Label = %Title
@onready var list: VBoxContainer = %List
@onready var view: MonsterView = %View
@onready var name_label: Label = %Name
@onready var details: RichTextLabel = %Details

var book: MonsterBook = GameManager.monster_book
var monsters: MonsterLog = GameManager.monsters
var shown: Enemy

## Before the first battle there is nothing to read.
static func is_available() -> bool:
	return GameManager.monster_book != null and not GameManager.monster_book.get_known(GameManager.monsters).is_empty()

func _ready() -> void:
	MenuManager.register_menu(self)
	var known := book.get_known(monsters)
	title.text = "%s   %d/%d" % [tr(book.display_name), known.size(), book.enemies.size()]
	for i in book.enemies.size():
		var enemy := book.enemies[i]
		var row: Button = row_scene.instantiate()
		var is_known := enemy in known
		row.text = "%03d  %s" % [i + 1, tr(enemy.name) if is_known else UNKNOWN]
		row.modulate.a = 1.0 if is_known else 0.5
		row.get_node("Price").text = tr("New") if is_known and not monsters.find(enemy).is_read else ""
		row.focus_entered.connect(show_page.bind(i, row))
		row.pressed.connect(view.play_gesture)
		list.add_child(row)
	MemberMenu.close_list(list)
	list.get_child(book.enemies.find(known[0]) if known else 0).grab_focus()

func _exit_tree() -> void:
	MenuManager.unregister_menu(self)

## A long page moves with the buttons that change the page elsewhere.
func _unhandled_input(event: InputEvent) -> void:
	if not UI.is_locked and (event.is_action_pressed("previous") or event.is_action_pressed("next")):
		get_viewport().set_input_as_handled()
		var bar := details.get_v_scroll_bar()
		bar.value += bar.page * (0.5 if event.is_action_pressed("next") else -0.5)

func show_page(index: int, row: Button) -> void:
	var enemy := book.enemies[index]
	var entry := monsters.find(enemy)
	shown = enemy if entry else null
	view.show_enemy(shown)
	name_label.text = tr(enemy.name) if entry else UNKNOWN
	details.clear()
	details.scroll_to_line(0)
	if entry == null:
		details.push_color(DIM)
		details.add_text(tr("You haven't met it yet."))
		details.pop()
		return
	entry.is_read = true
	row.get_node("Price").text = ""
	details.add_text(tr(enemy.description))
	details.newline()
	add_line(tr("Beaten"), str(entry.beaten))
	if entry.places:
		add_line(tr("Seen in"), ", ".join(entry.places.map(func(place: String): return tr(place))))
	if entry.beaten:
		show_strength(enemy)
	show_elements(entry)
	if entry.beaten:
		show_loot(enemy)
	else:
		details.newline()
		details.push_color(DIM)
		details.add_text(tr("Beat it to know how strong it is."))
		details.pop()

func show_strength(enemy: Enemy) -> void:
	var body := enemy.create_runtime_copy() as Enemy
	var stats := body.stats
	details.newline()
	details.push_table(2)
	for column in 2:
		details.set_table_column_expand(column, true)
	for pair: Array in [[stats.hp, body.get_max_hp()], [stats.mp, body.get_max_mp()], [stats.attack, body.get_attack()], [stats.defense, body.get_defense()],
			[stats.speed, body.get_speed()], [stats.intelligence, body.get_intelligence()]]:
		details.push_cell()
		add_pair(tr(pair[0].display_name), str(pair[1]))
		details.pop()
	details.pop()
	add_line(tr("Gives"), "%d XP, %d %s" % [enemy.xp, enemy.money, tr(GameManager.money_name)])

func show_elements(entry: MonsterLog.Entry) -> void:
	for value: int in [1, -1]:
		var names: Array = entry.affinities.keys().filter(func(path: String): return entry.affinities[path] == value).map(get_name_of)
		if names:
			add_line(tr("Weak to") if value > 0 else tr("Resists"), ", ".join(names))
	if entry.immunities:
		add_line(tr("Immune to"), ", ".join(entry.immunities.map(get_name_of)))

## What it can leave. A thing that nobody found yet is a question.
func show_loot(enemy: Enemy) -> void:
	var names: Array[String] = []
	for loot in enemy.loot:
		if loot and loot.item:
			names.append(tr(loot.item.display_name) if monsters.has_found(enemy, loot.item) else UNKNOWN)
	if names:
		add_line(tr("Leaves"), ", ".join(names))

func get_name_of(path: String) -> String:
	return tr((load(path) as Resource).get("name"))

func add_line(label: String, text: String) -> void:
	details.newline()
	add_pair(label, text)

func add_pair(label: String, text: String) -> void:
	details.push_color(TITLE_COLOR)
	details.add_text(label + "  ")
	details.pop()
	details.add_text(text)
