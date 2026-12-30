## The main menu: what there is to do, the party, and where it is.
class_name Menu extends Control

@onready var players_container: VBoxContainer = %Players
@onready var first_button: Button = %Items
@onready var party_button: Button = %Party
@onready var class_button: Button = %Class
@onready var panels_button: Button = %Panels
@onready var quests_button: Button = %Quests
@onready var monsters_button: Button = %Monsters
@onready var bonds_button: Button = %Bonds
@onready var orders_button: Button = %Orders
@onready var map_button: Button = %Map
@onready var settings_button: Button = %Settings
@onready var exit_button: Button = %Exit
@onready var place_label: Label = %Place
@onready var time_label: Label = %Time
@onready var played_label: Label = %Played
@onready var money_label: Label = %MoneyLabel
@onready var description: Label = %Description

@export var menu_items_scene: PackedScene
@export var menu_skills_scene: PackedScene
@export var menu_equip_scene: PackedScene
@export var menu_status_scene: PackedScene
@export var menu_class_scene: PackedScene
@export var menu_panels_scene: PackedScene
@export var menu_quests_scene: PackedScene
@export var menu_monsters_scene: PackedScene
@export var menu_fish_scene: PackedScene
@export var menu_bonds_scene: PackedScene
@export var menu_save_scene: PackedScene
@export var menu_party_scene: PackedScene
@export var menu_orders_scene: PackedScene
@export var menu_map_scene: PackedScene
@export var menu_settings_scene: PackedScene
@export var menu_player_scene: PackedScene

@export var menu_signals: MenuSignals

enum MENU_STATES {MENU, EQUIP, STATUS, SKILLS, CLASS, PANELS}
var menu_state

const TITLE := "res://addons/godot_jrpg/nodes/ui/title_menu/title_menu.tscn"
const TITLE_FADE_TIME := 1.0
## Something new waits there.
const NEWS_COLOR := Color(1.0, 0.85, 0.35)
## What each button does, by its name.
const DESCRIPTIONS: Dictionary[String, String] = {
	"Items": "Use what the party carries, or look at it.",
	"Skills": "What each one can do. Some of it helps outside of a battle.",
	"Equip": "Change weapons, armor and the rest.",
	"Class": "Change what someone does in a battle.",
	"Panels": "Spend skill points.",
	"Status": "Look at someone closely.",
	"Party": "Change who fights, who waits and who leads.",
	"Orders": "Tell everybody how to fight by themselves.",
	"Quests": "What there is to do, and what is done.",
	"Monsters": "What the party knows about what it met.",
	"Bonds": "The people who matter, and what they like.",
	"Map": "See the land, and go back to a place.",
	"Save": "Keep this moment.",
	"Settings": "Sound, text, camera and windows.",
	"Exit": "Go to the title, or stop playing.",
}

var menu: Control
## Where going back from the members ends.
var last_button: Button

func _ready() -> void:
	connect_signals()
	MenuManager.register_menu(self)
	
	menu_state = MENU_STATES.MENU
	instantiate_players()
	for button: Button in first_button.get_parent().get_children():
		button.focus_entered.connect(describe.bind(button))
	MemberMenu.close_list(first_button.get_parent())
	show_info()
	show_panel_news()
	first_button.grab_focus()

func _exit_tree():
	MenuManager.unregister_menu(self)

func handle_back() -> bool:
	if menu_state != MENU_STATES.MENU:
		menu_state = MENU_STATES.MENU
		last_button.grab_focus()
		return true
	return false

func connect_signals():
	menu_signals.open_menu_status_emitted.connect(_on_status_button_up)
	menu_signals.open_menu_save_emitted.connect(_on_save_button_up)
	menu_signals.open_menu_equip_emitted.connect(_on_equip_button_up)
	menu_signals.open_menu_items_emitted.connect(_on_items_button_up)
	menu_signals.open_menu_skills_emitted.connect(_on_skills_button_up)
	menu_signals.menu_player_selected.connect(_on_player_selected)
	# Alone, there is nobody to change places with.
	party_button.visible = GameManager.party.get_members().size() > 1
	party_button.button_up.connect(_on_party_button_up)
	orders_button.visible = not PartyOrderList.get_for_game().orders.is_empty()
	orders_button.button_up.connect(_on_orders_button_up)
	# Until the story gives another class, there is nothing to choose.
	class_button.visible = GameManager.party.get_members().any(func(player: Player): return player.get_classes().size() > 1)
	class_button.button_up.connect(_on_class_button_up)
	panels_button.visible = GameManager.party.get_members().any(func(player: Player): return player.skill_board != null)
	panels_button.button_up.connect(_on_panels_button_up)
	quests_button.visible = not GameManager.quests.entries.is_empty()
	quests_button.button_up.connect(_on_quests_button_up)
	# One button for both books, which are next to each other.
	monsters_button.visible = MenuMonsters.is_available() or MenuFish.is_available()
	if MenuFish.is_available():
		monsters_button.text = tr("Books") if MenuMonsters.is_available() else tr("Fish")
	monsters_button.button_up.connect(_on_monsters_button_up)
	bonds_button.visible = MenuBonds.is_available()
	bonds_button.button_up.connect(_on_bonds_button_up)
	map_button.visible = MenuMap.is_available()
	map_button.button_up.connect(_on_map_button_up)
	settings_button.button_up.connect(_on_settings_button_up)
	exit_button.button_up.connect(_on_exit_button_up)
	GameManager.party.members_changed.connect(instantiate_players)
	visibility_changed.connect(_on_visibility_changed)

func instantiate_players():
	for child in players_container.get_children():
		players_container.remove_child(child)
		child.queue_free()
	# The ones who wait can change their equipment too.
	for player in GameManager.party.get_members():
		var card := menu_player_scene.instantiate() as MenuPlayerButton
		card.player = player
		card.is_waiting = GameManager.party.reserve.has(player)
		players_container.add_child(card)
	MemberMenu.close_list(players_container)

## Yellow when someone has points to spend, or something to say.
func show_panel_news() -> void:
	var has_news := GameManager.party.get_members().any(func(player: Player): return player.can_learn_something())
	panels_button.self_modulate = NEWS_COLOR if has_news else Color.WHITE
	bonds_button.self_modulate = NEWS_COLOR if GameManager.bonds.has_news() else Color.WHITE

## Where and when it is, how long it was played and the money. The time of the day is only for the maps that show it.
func show_info() -> void:
	var map := SceneFlow.get_active_scene() as Map3D
	place_label.text = tr(map.get_place_name()) if map else ""
	time_label.visible = map != null and map.day_look != null
	time_label.text = "%s, %s" % [tr("Day %d") % GameManager.clock.day, tr(GameManager.clock.get_name())]
	played_label.text = SaveSlot.format_time(GameManager.time_played)
	money_label.text = str(GameManager.party.money)

## With the last meal, while nothing else is said.
func describe(button: Button) -> void:
	description.text = tr(DESCRIPTIONS.get(String(button.name), ""))
	last_button = button

func describe_choice() -> void:
	var meal: Dish = GameManager.party.meal
	description.text = tr("Who?") if meal == null else tr("Who?   (%s helps for %d more battles)") % [tr(meal.display_name), GameManager.party.meal_battles]

func go_to_players_menu():
	(players_container.get_child(0) as Control).grab_focus()
	describe_choice()

# --- Open functions ---
func open_menu_items():
	menu = menu_items_scene.instantiate()
	get_tree().root.add_child(menu)

func open_menu_skills(player: Player):
	menu = menu_skills_scene.instantiate()
	menu.player = player
	get_tree().root.add_child(menu)

func open_menu_equip(player: Player):
	menu = menu_equip_scene.instantiate()
	menu.player = player
	get_tree().root.add_child(menu)

func open_menu_status(player: Player):
	menu = menu_status_scene.instantiate()
	menu.player = player
	get_tree().root.add_child(menu)

func open_menu_class(player: Player):
	menu = menu_class_scene.instantiate()
	menu.player = player
	get_tree().root.add_child(menu)

func open_menu_panels(player: Player):
	menu = menu_panels_scene.instantiate()
	menu.player = player
	get_tree().root.add_child(menu)

func open_menu_quests():
	menu = menu_quests_scene.instantiate()
	get_tree().root.add_child(menu)

func open_menu_monsters():
	menu = (menu_monsters_scene if MenuMonsters.is_available() else menu_fish_scene).instantiate()
	get_tree().root.add_child(menu)

func open_menu_bonds():
	menu = menu_bonds_scene.instantiate()
	get_tree().root.add_child(menu)

func open_menu_save():
	menu = menu_save_scene.instantiate()
	get_tree().root.add_child(menu)

func open_menu_party():
	menu = menu_party_scene.instantiate()
	get_tree().root.add_child(menu)

func open_menu_orders():
	menu = menu_orders_scene.instantiate()
	get_tree().root.add_child(menu)

func open_menu_map():
	menu = menu_map_scene.instantiate()
	get_tree().root.add_child(menu)

# --- Connected functions ---
## Another menu closed, and it could have healed someone.
func _on_visibility_changed():
	if is_visible_in_tree():
		for card: MenuPlayerButton in players_container.get_children():
			card.refresh()
		show_info()
		show_panel_news()

func _on_party_button_up():
	open_menu_party()

func _on_orders_button_up():
	open_menu_orders()

func _on_items_button_up():
	open_menu_items()
	
func _on_skills_button_up():
	menu_state = MENU_STATES.SKILLS
	go_to_players_menu()
	
func _on_equip_button_up():
	menu_state = MENU_STATES.EQUIP
	go_to_players_menu()
	
func _on_status_button_up():
	menu_state = MENU_STATES.STATUS
	go_to_players_menu()
	
func _on_class_button_up():
	menu_state = MENU_STATES.CLASS
	go_to_players_menu()

func _on_panels_button_up():
	menu_state = MENU_STATES.PANELS
	go_to_players_menu()

func _on_quests_button_up():
	open_menu_quests()

func _on_monsters_button_up():
	open_menu_monsters()

func _on_bonds_button_up():
	open_menu_bonds()

func _on_map_button_up():
	open_menu_map()

func _on_save_button_up():
	open_menu_save()

func _on_settings_button_up():
	menu = menu_settings_scene.instantiate()
	get_tree().root.add_child(menu)

func _on_exit_button_up():
	match await MenuAsk.ask("What isn't saved will be lost.", ["Keep playing", "Go to the title", "Close the game"]):
		1:
			MenuManager.close_all()
			SceneFlow.change_scene(load(TITLE), TITLE_FADE_TIME)
		2:
			get_tree().quit()

func _on_player_selected(player: Player):
	if menu_state == MENU_STATES.EQUIP:
		open_menu_equip(player)
	elif menu_state == MENU_STATES.STATUS:
		open_menu_status(player)
	elif menu_state == MENU_STATES.SKILLS:
		open_menu_skills(player)
	elif menu_state == MENU_STATES.CLASS:
		open_menu_class(player)
	elif menu_state == MENU_STATES.PANELS and player.skill_board:
		open_menu_panels(player)
