## Uses the menus the way a player does: with their buttons and the cancel key.
extends TestCase

const MAP := "res://addons/godot_jrpg/demo/maps/town.tscn"
const SAVE_DIR := "user://saves/"

var director: Director
var existing_saves: PackedStringArray

func before_each() -> void:
	Engine.time_scale = 20.0
	GameManager.start_new_game()
	skip_opening()
	existing_saves = DirAccess.get_files_at(SAVE_DIR) if DirAccess.dir_exists_absolute(SAVE_DIR) else PackedStringArray()

func after_each() -> void:
	for menu in MenuManager.stack.duplicate():
		if is_instance_valid(menu):
			menu.queue_free()
	if is_instance_valid(director):
		director.queue_free()
		await director.tree_exited
	await get_tree().create_timer(0.1).timeout
	# Never touch the saves that were already there.
	for save in SaveState.get_all_saves():
		if not existing_saves.has(save.name):
			DirAccess.remove_absolute(save.path)
	GameManager.start_new_game()

## The story would start talking when the town opens.
func skip_opening() -> void:
	GameManager.set_switch("%s/Events/Opening" % MAP.get_file().get_basename())

func press_cancel() -> void:
	var event := InputEventAction.new()
	event.action = "cancel"
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await get_tree().create_timer(0.5).timeout

func click(button: Control) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = button.get_global_transform_with_canvas() * (button.size / 2.0)
		event.global_position = event.position
		get_viewport().push_input(event, true)

func open_title() -> TitleMenu:
	director = load("uid://idk622o1a4ry").instantiate()
	add_child(director)
	await wait_until(func(): return director.current_scene is TitleMenu)
	var title := director.current_scene as TitleMenu
	await wait_until(func(): return MenuManager.stack.has(title))
	return title

func open_map() -> void:
	director = load("uid://idk622o1a4ry").instantiate()
	add_child(director)
	await wait_until(func(): return director.current_scene is TitleMenu)
	await wait_until(func(): return not SceneFlow.is_changing)
	director.replace_scene(load(MAP).instantiate())
	await get_tree().create_timer(0.5).timeout

func get_top_menu() -> Control:
	return MenuManager.stack.back() if MenuManager.stack else null

func test_cancel_does_not_close_the_title() -> void:
	var title := await open_title()
	await press_cancel()
	check(is_instance_valid(title) and title.is_inside_tree() and title.visible, "the title is still open")
	check_eq(GameManager.game_state, GameManager.GameStates.TITLE, "state")

func test_cancel_and_second_click_during_the_new_game_fade() -> void:
	var title := await open_title()
	click(title.new_game_button)
	await get_tree().process_frame
	check(get_top_menu() is MenuDifficulty, "it asks how hard it will be")
	await press_cancel()
	check(get_top_menu() == title and title.visible, "cancel goes back")
	click(title.new_game_button)
	await get_tree().create_timer(0.2).timeout
	click(title.menu.list.get_child(2))
	check(UI.is_locked, "the choice starts the game")
	check_eq(GameManager.difficulty.display_name, "Hard", "it is a hard one")
	await press_cancel()
	click(title.new_game_button)
	await wait_until(func(): return GameManager.game_state != GameManager.GameStates.TITLE)
	skip_opening()
	check(await wait_until(func(): return director.current_scene is Map3D), "the map opens")
	var map := director.current_scene
	await get_tree().create_timer(10.0).timeout
	check_eq(director.current_scene, map, "the map is not opened twice")
	check(GameManager.can_act and GameManager.can_open_menu, "the player can act")
	await press_cancel()
	check(get_top_menu() is Menu, "the menu opens")

func test_lock_blocks_every_press() -> void:
	var button := Button.new()
	button.size = Vector2(100, 50)
	add_child(button)
	var presses: Array = []
	button.pressed.connect(func(): presses.append(true))
	UI.set_ui_lock(true)
	click(button)
	check_eq(presses.size(), 0, "presses while locked")
	UI.set_ui_lock(false)
	click(button)
	check_eq(presses.size(), 1, "presses after unlocking")

func test_settings_without_a_scene() -> void:
	var title := await open_title()
	check(title.settings_button.disabled == (title.settings_scene == null), "a button that does nothing is disabled")

## The row of a list with this text.
func find_row(list: Node, text: String) -> Button:
	for row: Button in list.get_children():
		if row.text.begins_with(text):
			return row
	return null

func open_member_menu(path: String, player: Player) -> MemberMenu:
	var menu: MemberMenu = load(path).instantiate()
	menu.player = player
	get_tree().root.add_child(menu)
	return menu

func test_equip_and_status_menus_change_the_party_in_play() -> void:
	await open_map()
	await press_cancel()
	var menu := get_top_menu() as Menu
	check(menu != null, "the menu opens")
	if menu == null: return
	var player := GameManager.party.players[0]
	var axe: Weapon = load("uid://3k7jlv4t21k8")
	player.change_equipment(WeaponSlot.new(), null)
	GameManager.party.inventory.equippables.clear()
	GameManager.party.inventory.add_item(axe, 1)
	menu.menu_signals.open_menu_equip_emitted.emit()
	menu.menu_signals.menu_player_selected.emit(player)
	var equip := get_top_menu() as MenuEquip
	check(equip != null, "the equip menu opens")
	equip.slot_list.get_child(0).pressed.emit()
	equip.item_list.get_child(0).pressed.emit()
	check_eq(player.equip.weapon.item, axe, "weapon")
	check(not GameManager.party.inventory.equippables.has(axe), "the weapon left the inventory")
	await press_cancel()
	check_eq(get_top_menu(), menu, "top menu after closing equip")
	for open in [menu.menu_signals.open_menu_status_emitted, menu.menu_signals.open_menu_skills_emitted]:
		open.emit()
		menu.menu_signals.menu_player_selected.emit(player)
		check(get_top_menu() != menu, "the submenu opens")
		await press_cancel()
	check_eq(get_top_menu(), menu, "top menu")

func test_equip_menu_shows_the_real_stats() -> void:
	await open_map()
	var player := GameManager.party.players[0]
	var weapon := Weapon.new()
	weapon.display_name = "Test Blade"
	weapon.weapon_type = player.player_class.weapon_types[0]
	weapon.traits = make_stat_trait(player.stats.attack, 25)
	GameManager.party.inventory.add_item(weapon)
	var menu := open_member_menu("uid://b7rec6sbed7vs", player) as MenuEquip
	check_eq(menu.stats_view.values["attack"].text, str(player.get_attack()), "attack")
	check_eq(menu.stats_view.new_values["attack"].text, "", "no preview while choosing the slot")
	menu.slot_list.get_child(0).pressed.emit()
	var before := player.equip.weapon.item
	find_row(menu.item_list, "Test Blade").grab_focus()
	var preview := menu.stats_view.new_values["attack"].text
	check_eq(player.equip.weapon.item, before, "weapon after a preview")
	find_row(menu.item_list, "Test Blade").pressed.emit()
	check_eq(player.equip.weapon.item, weapon, "weapon")
	check_eq(preview, str(player.get_attack()), "previewed attack")
	menu.clear_button.pressed.emit()
	check(player.equip.get_slots().all(func(slot: EquipmentSlot): return slot.item == null), "everything is off")
	check_eq(GameManager.party.inventory.get_amount(weapon), 1, "it went to the inventory")
	var next := InputEventAction.new()
	next.action = "next"
	next.pressed = true
	get_viewport().push_input(next)
	check_eq(menu.player, GameManager.party.players[1], "the next member")

func test_class_menu() -> void:
	await open_map()
	var player := GameManager.party.players[0]
	var mage := GameManager.party.players[2].player_class
	var warden := player.player_class
	player.unlock_class(mage)
	await press_cancel()
	var main := get_top_menu() as Menu
	if main == null: return check(false, "the menu opens")
	check(main.class_button.visible, "there is something to choose")
	main.class_button.button_up.emit()
	main.menu_signals.menu_player_selected.emit(player)
	var menu := get_top_menu() as MenuClass
	if menu == null: return check(false, "the class menu opens")
	menu.second_button.grab_focus()
	menu.second_button.pressed.emit()
	find_row(menu.class_list, mage.name).pressed.emit()
	check_eq(player.second_class, mage, "second class")
	menu.main_button.grab_focus()
	menu.main_button.pressed.emit()
	find_row(menu.class_list, mage.name).pressed.emit()
	check_eq([player.player_class, player.second_class], [mage, warden], "they change places")
	check_eq(player.equip.shield.item, null, "a mage has no shield")

func test_orders_menu() -> void:
	var menu := (load("res://addons/godot_jrpg/nodes/ui/menu/orders/menu_orders.tscn") as PackedScene).instantiate() as MenuOrders
	get_tree().root.add_child(menu)
	var members := GameManager.party.get_members()
	var orders := PartyOrderList.get_for_game().orders
	check_eq(menu.list.get_child_count(), members.size() + 1, "everybody and each one")
	await press_ui("ui_right")
	check(members.all(func(member: Player): return member.order == orders[0]), "all of them")
	check_eq(menu.help.text, orders[0].description, "what it means")
	await press_ui("ui_down")
	await press_ui("ui_left")
	check_eq(members[0].order, null, "one back to choosing")
	check_eq(members[1].order, orders[0], "and the others not")
	check_eq((menu.list.get_child(0).get_node("%Order") as Label).text, "---", "they are different")

func test_quest_log() -> void:
	await open_map()
	await press_cancel()
	var main := get_top_menu() as Menu
	check(not main.quests_button.visible, "there are no quests yet")
	main.queue_free()
	await main.tree_exited
	var hunt: Quest = load("res://addons/godot_jrpg/demo/quests/quiet_nights.tres")
	var story: Quest = load("res://addons/godot_jrpg/demo/quests/kings_rest.tres")
	GameManager.quests.start(hunt)
	GameManager.quests.start(story)
	await press_cancel()
	main = get_top_menu() as Menu
	check(main.quests_button.visible, "now there are")
	main.quests_button.button_up.emit()
	var menu := get_top_menu() as MenuQuests
	if menu == null: return check(false, "the log opens")
	check_eq(menu.quests, [story, hunt] as Array[Quest], "the story goes first")
	check(menu.list.get_child(0).has_focus(), "the first one has the focus")
	menu.list.get_child(1).grab_focus()
	var text := menu.details.get_parsed_text()
	check(text.contains("0/5") and text.contains("Quiet Charm"), "the count and the reward")
	check(not text.contains(hunt.steps[1].text), "what comes later isn't told")
	await press_cancel()
	menu.filter_buttons[1].grab_focus()
	check(menu.quests.is_empty(), "nothing has ended")
	await press_cancel()
	check_eq(get_top_menu(), main, "back in the main menu")

func test_menus_fit_the_screen() -> void:
	await open_map()
	for quest: String in ["kings_rest", "quiet_nights"]:
		GameManager.quests.start(load("res://addons/godot_jrpg/demo/quests/%s.tres" % quest))
	GameManager.save_game("")
	# With every button of the main menu.
	GameManager.party.players[0].unlock_class(load("res://addons/godot_jrpg/demo/actors/classes/mage.tres"))
	var screen := get_viewport().get_visible_rect()
	for menu: Control in [load("uid://bnxih5di4foi1").instantiate(), load("uid://bmenuordersab").instantiate(), load("uid://qjstunvul8a5").instantiate(), load("res://addons/godot_jrpg/nodes/ui/settings/menu_settings.tscn").instantiate(), load("uid://b7rec6sbed7vs").instantiate(),
			load("res://addons/godot_jrpg/nodes/ui/menu/quests/menu_quests.tscn").instantiate(), load("uid://bf2h4f7idv1x").instantiate(), load("res://addons/godot_jrpg/nodes/ui/menu/panels/menu_panels.tscn").instantiate(), load("uid://c7cp17ambp815").instantiate(), load("uid://de6e343s07542").instantiate()]:
		if menu is MemberMenu:
			menu.player = GameManager.party.players[0]
		get_tree().root.add_child(menu)
		await get_tree().create_timer(0.5).timeout
		var to_screen := menu.get_viewport_transform()
		for button: Control in menu.find_children("*", "Button", true, false):
			var center: Vector2 = to_screen * (button.get_global_transform() * (button.size / 2.0))
			if button.is_visible_in_tree():
				check(screen.has_point(center), "%s in %s is on the screen" % [button.name, menu.name])
		menu.queue_free()
		await menu.tree_exited

func test_items_menu_uses_the_item() -> void:
	await open_map()
	await press_cancel()
	var menu := get_top_menu() as Menu
	if menu == null: return check(false, "the menu opens")
	var potion: Item = load("uid://xkd2u2br7fvp")
	var player := GameManager.party.players[1]
	var inventory := GameManager.party.inventory
	inventory.items.clear()
	inventory.add_item(potion, 2)
	player.fill_up()
	menu.menu_signals.open_menu_items_emitted.emit()
	var items := get_top_menu() as MenuItems
	items.list.get_child(0).pressed.emit()
	items.member_list.get_child(1).pressed.emit()
	check_eq(inventory.get_amount(potion), 2, "nobody wastes a potion")
	for amount in [1, 0]:
		player.current_hp = 1
		items.member_list.get_child(1).pressed.emit()
		check_eq(inventory.get_amount(potion), amount, "potions left")
	check(player.current_hp > 1, "the player was healed")
	check(items.things.is_empty(), "nothing is left")
	await get_tree().create_timer(0.5).timeout

func test_items_menu_has_parts() -> void:
	await open_map()
	var inventory := GameManager.party.inventory
	var axe: Weapon = load("uid://3k7jlv4t21k8")
	var letter := Item.new()
	letter.display_name = "Letter"
	letter.is_key = true
	inventory.add_item(axe)
	inventory.add_item(letter)
	var menu: MenuItems = load("uid://c7cp17ambp815").instantiate()
	get_tree().root.add_child(menu)
	check(menu.things.size() > 0 and not menu.things.has(letter) and not menu.things.has(axe), "the first part has the items")
	menu.filter_buttons[MenuItems.Filters.EQUIPMENT].grab_focus()
	check_eq(menu.things, [axe] as Array[Stuff], "equipment")
	menu.list.get_child(0).grab_focus()
	check(menu.details.text.contains(GameManager.party.players[0].name), "it says what changes for each one")
	menu.filter_buttons[MenuItems.Filters.KEY].grab_focus()
	check_eq(menu.things, [letter] as Array[Stuff], "key things")

func test_save_and_load_menus() -> void:
	await open_map()
	GameManager.party.money = 1234
	GameManager.clock.set_time(22.5, 3)
	await press_cancel()
	var menu := get_top_menu() as Menu
	if menu == null: return check(false, "the menu opens")
	var count := SaveState.get_all_saves().size()
	menu.menu_signals.open_menu_save_emitted.emit()
	(get_top_menu() as MenuSave)._on_new_file_button_pressed()
	check_eq(SaveState.get_all_saves().size(), count + 1, "saves")
	var path := ""
	for save in SaveState.get_all_saves():
		if not existing_saves.has(save.name):
			path = save.path
	await press_cancel()
	await press_cancel()
	check(MenuManager.stack.is_empty(), "the menus closed")
	director.queue_free()
	await director.tree_exited
	GameManager.start_new_game()

	var title := await open_title()
	title.load_game_button.pressed.emit()
	var load_menu := get_top_menu() as MenuLoad
	check(load_menu != null, "the load menu opens")
	if load_menu == null: return
	load_menu._on_load_selected(path)
	await press_cancel()
	check(await wait_until(func(): return director.current_scene is Map3D), "the map opens")
	await get_tree().create_timer(6.0).timeout
	check_eq(GameManager.party.money, 1234, "money")
	check_eq([GameManager.clock.day, GameManager.clock.get_name()], [3, "Night"], "the time")
	check(MenuManager.stack.is_empty(), "no menu is left open")
	check(GameManager.can_act and GameManager.can_open_menu, "the player can act")

func test_load_menu_disables_saves_it_can_not_open() -> void:
	var old := SaveState.new()
	old.current_scene_path = "res://addons/godot_jrpg/demo/maps/town.tscn"
	old.write_save(old.get_next_save_path())
	await open_title()
	var load_menu: MenuLoad = load("uid://bv1preurt15al").instantiate()
	get_tree().root.add_child(load_menu)
	var newest := load_menu.options_list.get_child(0)
	var button: Button = newest if newest is Button else newest.find_child("*Button*", true, false)
	check(button.disabled, "the button of an old save is disabled")

func test_panels_menu() -> void:
	await open_map()
	var player := GameManager.party.players[0]
	await press_cancel()
	var main := get_top_menu() as Menu
	if main == null: return check(false, "the menu opens")
	check(main.panels_button.visible, "there are boards")
	main.panels_button.button_up.emit()
	main.menu_signals.menu_player_selected.emit(player)
	var menu := get_top_menu() as MenuPanels
	if menu == null: return check(false, "the menu opens")
	var points := player.get_skill_points()
	var first := menu.view.current
	check(first.is_start and menu.view.has_focus(), "the start")
	press_ui("ui_accept")
	check(player.has_panel(first), "learned")
	check_eq(player.get_skill_points(), points - first.cost, "paid")
	press_ui("ui_right")
	check(menu.view.current != first, "the cursor moves")
	player.level = 1
	player.bonus_skill_points = -99
	press_ui("ui_accept")
	check_eq(player.learned_panels.size(), 1, "too expensive")
	player.bonus_skill_points = 0
	menu.change_member(1)
	check(menu.player != player and menu.view.player == menu.player, "the next one")
	var context := CommandContext.new(null, director.current_scene)
	CommandForgetPanels.new().execute(context)
	check_eq(player.get_skill_points(), points, "the points come back")

func press_ui(action: String) -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		get_viewport().push_input(event)

func test_the_monster_book() -> void:
	check(not MenuMonsters.is_available(), "nothing to read before the first battle")
	var book := GameManager.monster_book
	var thief := book.enemies[1]
	GameManager.monsters.add_battle([thief] as Array[Enemy], "The Old Road", false)
	check(MenuMonsters.is_available(), "and then there is")
	var menu := (load("res://addons/godot_jrpg/nodes/ui/menu/monsters/menu_monsters.tscn") as PackedScene).instantiate() as MenuMonsters
	get_tree().root.add_child(menu)
	check_eq(menu.list.get_child_count(), book.enemies.size(), "a row for each one")
	check(menu.list.get_child(1).has_focus(), "it opens where there is something")
	check(menu.list.get_child(0).text.ends_with("???") and menu.list.get_child(1).text.ends_with(thief.name), "names")
	var text := menu.details.get_parsed_text()
	check(text.contains("The Old Road") and not text.contains("Attack"), "it isn't beaten")
	check(menu.view.visual != null, "its body")
	check(not menu.list.get_child(1).has_theme_color_override("font_color"), "read, so it isn't new")
	menu.list.get_child(1).pressed.emit()
	check(menu.view.gesture >= 0, "it moves")
	menu.list.get_child(0).grab_focus()
	check(menu.shown == null and menu.view.visual == null, "a page without anything")
	GameManager.monsters.add_battle([thief] as Array[Enemy], "The Old Road", true)
	GameManager.monsters.learn_affinity(thief, load("res://addons/godot_jrpg/resources/elements/fire.tres"), 1)
	GameManager.monsters.learn_loot(thief, thief.loot[0].item)
	menu.list.get_child(1).grab_focus()
	text = menu.details.get_parsed_text()
	for part: String in ["Attack  %d" % thief.get_attack(), "Weak to  Fire", thief.loot[0].item.display_name + ", ???"]:
		check(text.contains(part), part)
	await press_cancel()
	check(not is_instance_valid(menu) or menu.is_queued_for_deletion(), "it closes")

func test_the_menu_fits_with_every_button() -> void:
	await open_map()
	var menu := (load("res://addons/godot_jrpg/nodes/ui/menu/menu.tscn") as PackedScene).instantiate() as Menu
	get_tree().root.add_child(menu)
	for button: Control in menu.first_button.get_parent().get_children():
		button.show()
	menu.fit_buttons()
	await get_tree().create_timer(0.2).timeout
	var last := menu.first_button.get_parent().get_child(-1) as Control
	check(last.get_global_rect().end.y <= 352.0, "the last one is on the screen: %.0f" % last.get_global_rect().end.y)

func test_the_bonds() -> void:
	await open_map()
	var bonds: BondLog = GameManager.bonds
	var menu := (load("res://addons/godot_jrpg/nodes/ui/menu/bonds/menu_bonds.tscn") as PackedScene).instantiate() as MenuBonds
	bonds.add_points("lyra", 6)
	bonds.raise("lyra")
	bonds.give(bonds.find_bond("lyra"), load("res://addons/godot_jrpg/demo/items/wildflowers.tres"), 1)
	get_tree().root.add_child(menu)
	check_eq(menu.list.get_child_count(), 3, "the three members, and nobody else yet")
	check_eq([menu.name_label.text, menu.state_label.text], ["Lyra", "Friend"], "the first one")
	check_near(menu.hearts.value, 1.8, "one heart, and a part of the next one", 0.01)
	var text := menu.details.get_parsed_text()
	check(text.contains("Loves  Wildflowers") and text.contains("Likes  ???, ???"), "what they said about the gifts")
	menu.list.get_child(1).grab_focus()
	check_eq(menu.name_label.text, "Brandt", "the next one")
	await press_cancel()
	check(not is_instance_valid(menu) or menu.is_queued_for_deletion(), "it closes")
