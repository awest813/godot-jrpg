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
	check(UI.is_locked, "the click starts the game")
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
	check(get_top_menu() is MenuEquip, "the equip menu opens")
	menu.menu_signals.weapon_equipped_button_up.emit(null)
	menu.menu_signals.weapon_equip_button_up.emit(axe)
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
	weapon.traits = make_stat_trait(player.stats.attack, 25)
	var menu: MenuEquip = load("uid://b7rec6sbed7vs").instantiate()
	menu.player = player
	get_tree().root.add_child(menu)
	var row := menu.stats_container.get_node("AttackContainer")
	check_eq(row.get_node("AttackValue").text, str(player.get_attack()), "attack")
	check(not row.get_node("NewValue").visible, "no preview while choosing the slot")
	menu.menu_signals.weapon_equip_button_entered.emit(weapon)
	var before := player.equip.weapon.item
	check(row.get_node("NewValue").visible, "the preview is visible")
	var preview: String = row.get_node("NewValue").text
	check_eq(player.equip.weapon.item, before, "weapon after a preview")
	player.change_equipment(WeaponSlot.new(), weapon)
	check_eq(preview, str(player.get_attack()), "previewed attack")

func test_menus_fit_the_screen() -> void:
	await open_map()
	GameManager.save_game("")
	var screen := get_viewport().get_visible_rect()
	for menu: Control in [load("uid://qjstunvul8a5").instantiate(), load("res://addons/godot_jrpg/nodes/ui/settings/menu_settings.tscn").instantiate(), load("uid://b7rec6sbed7vs").instantiate()]:
		if menu is MenuEquip:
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
	GameManager.party.inventory.items.clear()
	GameManager.party.inventory.add_item(potion, 2)
	player.current_hp = 1
	menu.menu_signals.open_menu_items_emitted.emit()
	for amount in [1, 0]:
		menu.menu_signals.item_clicked.emit(potion)
		menu.menu_signals.menu_items_player_selected.emit(player)
		check_eq(GameManager.party.inventory.items.get(potion, 0), amount, "potions left")
	check(player.current_hp > 1, "the player was healed")
	await get_tree().create_timer(0.5).timeout

func test_save_and_load_menus() -> void:
	await open_map()
	GameManager.party.money = 1234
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
