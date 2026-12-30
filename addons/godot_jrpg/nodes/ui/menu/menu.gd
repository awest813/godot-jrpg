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
@onready var time_label: Label = %Time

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
@export var menu_player_scene: PackedScene

@export var menu_signals: MenuSignals

enum MENU_STATES {MENU, EQUIP, STATUS, SKILLS, CLASS, PANELS}
var menu_state

## More buttons than these need lower ones, or the last ones would be out of the screen.
const MANY_BUTTONS := 11
const LOW_MARGIN := 2.0
## And with more than these, there is nothing between them.
const TOO_MANY_BUTTONS := 13

var menu: Control

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	connect_signals()
	MenuManager.register_menu(self)
	
	menu_state = MENU_STATES.MENU
	instantiate_players()
	fit_buttons()
	show_time()
	show_panel_news()
	first_button.grab_focus()

func _exit_tree():
	MenuManager.unregister_menu(self)

func handle_back() -> bool:
	if menu_state != MENU_STATES.MENU:
		menu_state = MENU_STATES.MENU
		first_button.grab_focus()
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
	GameManager.party.members_changed.connect(instantiate_players)
	visibility_changed.connect(_on_visibility_changed)

func instantiate_players():
	for child in players_container.get_children():
		players_container.remove_child(child)
		child.queue_free()
	# The ones who wait can change their equipment too.
	for player in GameManager.party.get_members():
		var player_instance = menu_player_scene.instantiate()
		player_instance.modulate.a = 0.6 if GameManager.party.reserve.has(player) else 1.0
		var player_face: TextureRect = player_instance.get_node("%Face")
		player_face.texture = player.face
		var player_button: MenuPlayerButton = player_instance.get_child(0)
		player_button.player = player
		players_container.add_child(player_instance)

func fit_buttons() -> void:
	var buttons := first_button.get_parent().get_children().filter(func(button: Control): return button.visible)
	if buttons.size() <= MANY_BUTTONS:
		return
	var margin := LOW_MARGIN
	if buttons.size() > TOO_MANY_BUTTONS:
		margin = LOW_MARGIN / 2.0
		first_button.get_parent().add_theme_constant_override("separation", 0)
	for button: Button in buttons:
		for style_name: StringName in [&"normal", &"hover", &"pressed", &"focus", &"disabled", &"hover_pressed"]:
			var style := button.get_theme_stylebox(style_name).duplicate() as StyleBox
			style.content_margin_top = margin
			style.content_margin_bottom = margin
			button.add_theme_stylebox_override(style_name, style)

## Yellow when someone has points to spend, or something to say.
func show_panel_news() -> void:
	var has_news := GameManager.party.get_members().any(func(player: Player): return player.can_learn_something())
	panels_button.self_modulate = Color(1.0, 0.85, 0.35) if has_news else Color.WHITE
	bonds_button.self_modulate = Color(1.0, 0.85, 0.35) if GameManager.bonds.has_news() else Color.WHITE

## The time, only where it can be seen, and the last meal with the battles that it still helps in.
func show_time() -> void:
	var map := SceneFlow.get_active_scene() as Map3D
	var lines: PackedStringArray = []
	if GameManager.party.meal:
		lines.append("%s (%d)" % [tr(GameManager.party.meal.display_name), GameManager.party.meal_battles])
	if map != null and map.day_look != null:
		lines.append(tr("Day %d") % GameManager.clock.day)
		lines.append(tr(GameManager.clock.get_name()))
	time_label.visible = not lines.is_empty()
	time_label.text = "\n".join(lines)

func go_to_players_menu():
	players_container.get_child(0).get_child(0).grab_focus()

# --- Open functions ---
func open_menu_items():
	menu = menu_items_scene.instantiate()
	get_tree().root.add_child(menu)

func open_menu_skills(player: Player):
	menu = menu_skills_scene.instantiate()
	menu.caster = player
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
		for panel in players_container.get_children():
			(panel.get_child(0) as MenuPlayerButton).refresh()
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
