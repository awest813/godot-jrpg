## The page "Balance": every battle of the game in the order that the party finds them, with how hard each one is.
@tool
extends MarginContainer

const Tools := preload("res://addons/godot_jrpg/editor/ui/tools.gd")
const Runner := preload("res://addons/godot_jrpg/editor/database/balance_runner.gd")

enum Column {NAME, LEVEL, VERDICT, ATTACKING, PLAYING_WELL, TURNS, CHARGED, HP, XP}

const TITLES: PackedStringArray = ["Battle", "Level", "How hard", "Attacking", "Well", "Turns", "Charged", "HP left", "To level"]
const ABOUT: PackedStringArray = ["", "The level that the party will probably have there. Click it to change it.", "At that level.",
		"How many battles a party wins that only attacks.", "And one that uses what it knows.", "When it plays well.",
		"The turns it takes when everybody's charge is full and they know every team attack.",
		"After the worst tenth of the victories, when it plays well.", "How many battles like this one give a level."]

const NAME_WIDTH := 195.0
## "100%" is longer than the title.
const WELL_WIDTH := 60.0
const TYPES: Array[StringName] = [&"BattleSettings", &"EncounterTable"]
## The column whose metadata tells the rows apart.
const ID := Column.LEVEL

var database: Control
var runner: Runner
var summary: Label
var try_button: Button
var all_button: Button
var stop_button: Button
var progress: ProgressBar
var table: Tree
var empty_note: Label
## What can be tried, and what has to be, as [method JRPGBalance.make_request].
var every: Array[Dictionary] = []
var waiting: Array[Dictionary] = []
## The areas that are closed.
var folded: Dictionary[String, bool] = {}
var is_filling: bool = false

func _ready() -> void:
	var scale := EditorInterface.get_editor_scale()
	for side: String in ["left", "right", "top", "bottom"]:
		add_theme_constant_override("margin_" + side, int(16 * scale))
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", int(10 * scale))
	add_child(page)
	var title := Label.new()
	title.text = "Balance"
	title.add_theme_font_override("font", get_theme_font("title", "EditorFonts"))
	title.add_theme_font_size_override("font_size", int(20 * scale))
	page.add_child(title)
	Tools.make_note(page, "Write the level that the party will have in each battle, and let the computer play them. "
			+ "Double-click a battle to see more of it. An area with random battles has a level of its own.")
	var bar := HBoxContainer.new()
	page.add_child(bar)
	try_button = Tools.make_button(bar, "", "Play", func(): database.try_requests(waiting, false), "Only the ones that changed or were never tried.")
	all_button = Tools.make_button(bar, "Try all", "Reload", func(): database.try_requests(every, false), "Also the ones that didn't change.")
	stop_button = Tools.make_button(bar, "Stop", "Stop", func(): runner.cancel(), "Keeps what is ready.")
	progress = ProgressBar.new()
	progress.custom_minimum_size.x = 160 * scale
	progress.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_child(progress)
	summary = Label.new()
	summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	summary.mouse_filter = Control.MOUSE_FILTER_PASS
	bar.add_child(summary)
	table = Tree.new()
	table.columns = TITLES.size()
	table.hide_root = true
	table.column_titles_visible = true
	table.select_mode = Tree.SELECT_ROW
	table.size_flags_vertical = Control.SIZE_EXPAND_FILL
	table.set_column_expand_ratio(Column.NAME, 3)
	table.set_column_custom_minimum_width(Column.NAME, int(NAME_WIDTH * scale))
	table.set_column_custom_minimum_width(Column.PLAYING_WELL, int(WELL_WIDTH * scale))
	for i in TITLES.size():
		table.set_column_title(i, TITLES[i])
		table.set_column_title_tooltip_text(i, ABOUT[i])
		table.set_column_title_alignment(i, HORIZONTAL_ALIGNMENT_LEFT if i in [Column.NAME, Column.VERDICT] else HORIZONTAL_ALIGNMENT_RIGHT)
	table.item_edited.connect(_on_item_edited)
	table.item_activated.connect(_on_item_activated)
	table.item_collapsed.connect(_on_item_collapsed)
	page.add_child(table)
	empty_note = Tools.make_note(page, "There are no battles yet.")
	runner.changed.connect(refresh)

## The files of a class that the game has, or the ones of the demo while it has no battles of its own.
func get_files(type: StringName) -> PackedStringArray:
	var found: Array = database.classes.keys().filter(func(path: String): return JRPGLibrary.is_subclass(database.classes[path], type))
	var has_own: bool = database.classes.keys().any(func(path: String):
		return not database.is_framework(path) and TYPES.any(func(other: StringName): return JRPGLibrary.is_subclass(database.classes[path], other)))
	var files: Array = found.filter(func(path: String): return not database.is_framework(path)) if has_own else found
	files.sort_custom(func(a: String, b: String):
		var levels := [get_level(a), get_level(b)]
		return levels[0] < levels[1] if levels[0] != levels[1] else a.get_file().naturalnocasecmp_to(b.get_file()) < 0)
	return PackedStringArray(files)

func get_level(path: String) -> int:
	return database.get_resource(path).get("expected_level")

func refresh() -> void:
	if not is_visible_in_tree():
		return
	var chosen: String = table.get_selected().get_metadata(ID) if table.get_selected() else ""
	is_filling = true
	every.clear()
	waiting.clear()
	table.clear()
	var root := table.create_item()
	var times := {}
	var counts := {}
	for path in get_files(&"BattleSettings"):
		var battle: Resource = database.get_resource(path)
		var item := add_row(root, path, path, JRPGCatalog.get_title(battle), battle, "battle")
		show_level(item, battle)
		var numbers := fill_battle(item, battle, get_level(path), times)
		if numbers:
			counts[numbers.verdict] = counts.get(numbers.verdict, 0) + 1
	var areas := get_files(&"EncounterTable")
	if not areas.is_empty():
		add_title(root, "Random battles")
	for path in areas:
		fill_area(root, path, times)
	is_filling = false
	select(chosen)
	var is_empty := root.get_child_count() == 0
	table.visible = not is_empty
	empty_note.visible = is_empty
	show_state(counts)

## [param id] is what tells it from the others: a battle can be in many areas.
func add_row(parent: TreeItem, id: String, path: String, title: String, resource: Resource, icon: String = "") -> TreeItem:
	var item := parent.create_child()
	item.set_metadata(Column.NAME, path)
	item.set_metadata(ID, id)
	item.set_text(Column.NAME, title + (" (*)" if database.is_edited(resource) else ""))
	item.set_text_overrun_behavior(Column.NAME, TextServer.OVERRUN_TRIM_ELLIPSIS)
	if icon:
		item.set_icon(Column.NAME, JRPGCatalog.load_icon(icon))
		item.set_icon_max_width(Column.NAME, int(18 * EditorInterface.get_editor_scale()))
	item.set_tooltip_text(Column.NAME, "%s\n%s" % [JRPGCatalog.get_note(resource), path])
	for i in TITLES.size():
		if not i in [Column.NAME, Column.VERDICT]:
			item.set_text_alignment(i, HORIZONTAL_ALIGNMENT_RIGHT)
	return item

func add_title(parent: TreeItem, text: String) -> void:
	var item := parent.create_child()
	item.set_text(Column.NAME, text)
	item.set_expand_right(Column.NAME, true)
	item.set_custom_font(Column.NAME, get_theme_font("bold", "EditorFonts"))
	for i in TITLES.size():
		item.set_selectable(i, false)

## The level can be changed here.
func show_level(item: TreeItem, resource: Resource) -> void:
	item.set_cell_mode(Column.LEVEL, TreeItem.CELL_MODE_RANGE)
	item.set_range_config(Column.LEVEL, 1, 99, 1)
	item.set_range(Column.LEVEL, resource.get("expected_level"))
	item.set_editable(Column.LEVEL, true)

## Returns the numbers that it shows, or nothing if they aren't of now.
func fill_battle(item: TreeItem, battle: Resource, level: int, times: Dictionary) -> Dictionary:
	if JRPGBalance.get_problem(battle):
		show_verdict(item, "No enemies", "disabled_font_color", JRPGBalance.get_problem(battle))
		return {}
	var request := JRPGBalance.make_request(battle, level)
	var result := runner.get_result(request.key)
	var is_old: bool = JRPGBalance.is_old(request.path, level, result, times) or database.is_edited(battle)
	add_request(every, request)
	if is_old:
		add_request(waiting, request)
	var numbers := JRPGBalance.get_numbers(result)
	show_numbers(item, numbers, JRPGBalance.VERDICTS[numbers.verdict].about if numbers else "")
	if numbers and is_old:
		mark_old(item, numbers)
	return {} if is_old else numbers

## Two areas with the same level share their battles.
func add_request(list: Array, request: Dictionary) -> void:
	if not list.any(func(other: Dictionary): return other.key == request.key):
		list.append(request)

## An area with random battles, and each of them at the level of the area.
func fill_area(root: TreeItem, path: String, times: Dictionary) -> void:
	var area: Resource = database.get_resource(path)
	var item := add_row(root, path, path, JRPGCatalog.get_title(area), area, "encounter_table")
	show_level(item, area)
	var battles := JRPGBalance.get_area_battles(area)
	if battles.is_empty():
		show_verdict(item, "No battles", "disabled_font_color", "Add battles with enemies to this list.")
		return
	var numbers: Array[Dictionary] = []
	for part in battles:
		var battle: Resource = part.battle
		var enemies := JRPGCatalog.get_note(battle)
		var row := add_row(item, path + "|" + battle.resource_path, battle.resource_path, "%d%%  %s" % [roundi(part.share * 100.0), enemies], battle)
		row.set_tooltip_text(Column.NAME, "%s: %s\n%s" % [JRPGCatalog.get_title(battle), enemies,
				"Only if %s." % JRPGLibrary.describe(part.condition) if part.condition else "It comes out %d%% of the times." % roundi(part.share * 100.0)])
		numbers.append(fill_battle(row, battle, get_level(path), times))
	var sum := JRPGBalance.sum_up(battles, numbers)
	var about := ""
	if sum:
		about = "As hard as its hardest battle, %s. The numbers are the average of all of them." % JRPGCatalog.get_title(battles[sum.hardest].battle)
		if sum.verdict in ["hard", "too_hard"]:
			about += "\nThat is a lot for something that happens often, and that nobody chose."
	show_numbers(item, sum, about)
	item.collapsed = folded.has(path)

func show_numbers(item: TreeItem, numbers: Dictionary, about: String) -> void:
	if numbers.is_empty():
		show_verdict(item, "Not tried", "disabled_font_color", "")
		return
	show_verdict(item, JRPGBalance.VERDICTS[numbers.verdict].title, JRPGBalance.VERDICTS[numbers.verdict].color, about)
	item.set_text(Column.ATTACKING, "%d%%" % roundi(numbers.attacking))
	item.set_text(Column.PLAYING_WELL, "%d%%" % roundi(numbers.playing_well))
	item.set_text(Column.TURNS, str(roundi(numbers.turns)))
	var turns := roundi(numbers.charged)
	item.set_text(Column.CHARGED, "%d turn%s" % [turns, "" if turns == 1 else "s"])
	if numbers.finisher and numbers.verdict != "easy":
		item.set_custom_color(Column.CHARGED, get_theme_color("warning_color", "Editor"))
		item.set_tooltip_text(Column.CHARGED, "It is over in one turn, mostly with %s." % numbers.finisher)
	item.set_text(Column.HP, "%d%%" % roundi(numbers.worst_hp * 100.0) if numbers.playing_well > 0 else "-")
	item.set_text(Column.XP, str(ceili(numbers.needed_xp / float(numbers.xp))) if numbers.xp > 0 else "-")

## The numbers are of before.
func mark_old(item: TreeItem, numbers: Dictionary) -> void:
	item.set_text(Column.VERDICT, "Changed")
	for i in range(Column.VERDICT, TITLES.size()):
		item.set_custom_color(i, get_theme_color("disabled_font_color", "Editor"))
		item.set_tooltip_text(i, "Something changed since it was tried. It was %s." % JRPGBalance.VERDICTS[numbers.verdict].title.to_lower())

func select(id: String) -> void:
	if id == "":
		return
	var item := table.get_root().get_first_child()
	while item:
		if item.get_metadata(ID) == id:
			item.select(Column.NAME)
			return
		item = item.get_next_in_tree()

func show_verdict(item: TreeItem, text: String, color: String, tooltip: String) -> void:
	item.set_text(Column.VERDICT, text)
	item.set_custom_color(Column.VERDICT, get_theme_color(color, "Editor"))
	item.set_tooltip_text(Column.VERDICT, tooltip)

func show_state(counts: Dictionary) -> void:
	var is_running := runner.is_running()
	try_button.visible = not is_running and not waiting.is_empty()
	try_button.text = "Try %d battle%s" % [waiting.size(), "" if waiting.size() == 1 else "s"]
	all_button.visible = not is_running and waiting.size() < every.size()
	stop_button.visible = is_running
	progress.visible = is_running
	progress.max_value = runner.total
	progress.value = runner.done
	summary.remove_theme_color_override("font_color")
	if is_running:
		summary.text = "%d of %d" % [runner.done, runner.total]
	elif runner.problem:
		summary.text = runner.problem
		summary.add_theme_color_override("font_color", get_theme_color("warning_color", "Editor"))
	else:
		var parts: PackedStringArray = []
		for verdict in JRPGBalance.VERDICTS:
			if counts.has(verdict):
				parts.append("%d %s" % [counts[verdict], JRPGBalance.VERDICTS[verdict].title.to_lower()])
		summary.text = ", ".join(parts)
	summary.tooltip_text = summary.text

func _on_item_edited() -> void:
	if is_filling:
		return
	var item := table.get_edited()
	database.set_expected_level(database.get_resource(item.get_metadata(0)), int(item.get_range(Column.LEVEL)))
	# The table can't be made again while it tells about a change.
	refresh.call_deferred()

func _on_item_activated() -> void:
	var item := table.get_selected()
	if item == null or table.get_selected_column() == Column.LEVEL and item.is_editable(Column.LEVEL):
		return
	var path: String = item.get_metadata(Column.NAME)
	if JRPGLibrary.is_a(database.get_resource(path), &"EncounterTable"):
		database.open_path(path)
	else:
		database.open_report(path)

func _on_item_collapsed(item: TreeItem) -> void:
	if is_filling:
		return
	if item.collapsed:
		folded[item.get_metadata(Column.NAME)] = true
	else:
		folded.erase(item.get_metadata(Column.NAME))
