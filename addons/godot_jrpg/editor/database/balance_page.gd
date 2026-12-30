## The page "Balance": every battle of the game in the order that the party finds them, with how hard each one is.
@tool
extends MarginContainer

const Tools := preload("res://addons/godot_jrpg/editor/ui/tools.gd")
const Runner := preload("res://addons/godot_jrpg/editor/database/balance_runner.gd")

enum Column {NAME, LEVEL, VERDICT, ATTACKING, PLAYING_WELL, TURNS, CHARGED, HP, XP}

const TITLES: PackedStringArray = ["Battle", "Level", "How hard", "Attacking", "Playing well", "Turns", "Charged", "HP left", "For a level"]
const ABOUT: PackedStringArray = ["", "The level that the party will probably have there. Click it to change it.", "At that level.",
		"How many battles a party wins that only attacks.", "And one that uses what it knows.", "When it plays well.",
		"The turns it takes when everybody's charge is full and they know every team attack.",
		"After the worst tenth of the victories, when it plays well.", "How many battles like this one give a level."]

const NAME_WIDTH := 110.0

var database: Control
var runner: Runner
var summary: Label
var try_button: Button
var all_button: Button
var stop_button: Button
var progress: ProgressBar
var table: Tree
var empty_note: Label
## The files of the table, and which of them have to be tried.
var paths: PackedStringArray = []
var waiting: PackedStringArray = []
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
			+ "Double-click a battle to see more of it.")
	var bar := HBoxContainer.new()
	page.add_child(bar)
	try_button = Tools.make_button(bar, "", "Play", func(): try_battles(waiting), "Only the ones that changed or were never tried.")
	all_button = Tools.make_button(bar, "Try all", "Reload", func(): try_battles(paths), "Also the ones that didn't change.")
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
	for i in TITLES.size():
		table.set_column_title(i, TITLES[i])
		table.set_column_title_tooltip_text(i, ABOUT[i])
		table.set_column_title_alignment(i, HORIZONTAL_ALIGNMENT_LEFT if i in [Column.NAME, Column.VERDICT] else HORIZONTAL_ALIGNMENT_RIGHT)
	table.item_edited.connect(_on_item_edited)
	table.item_activated.connect(_on_item_activated)
	page.add_child(table)
	empty_note = Tools.make_note(page, "There are no battles yet.")
	runner.changed.connect(refresh)

## The battles of the game, or the ones of the demo while it has none.
func get_battles() -> PackedStringArray:
	var found: Array = database.classes.keys().filter(func(path: String): return JRPGLibrary.is_subclass(database.classes[path], &"BattleSettings"))
	var own := found.filter(func(path: String): return not database.is_framework(path))
	var battles: Array = own if own else found
	battles.sort_custom(func(a: String, b: String):
		var levels := [get_level(a), get_level(b)]
		return levels[0] < levels[1] if levels[0] != levels[1] else a.get_file().naturalnocasecmp_to(b.get_file()) < 0)
	return PackedStringArray(battles)

func get_level(path: String) -> int:
	return database.get_resource(path).get("expected_level")

func refresh() -> void:
	if not is_visible_in_tree():
		return
	var chosen: String = table.get_selected().get_metadata(0) if table.get_selected() else ""
	is_filling = true
	paths = get_battles()
	waiting.clear()
	table.clear()
	var root := table.create_item()
	var times := {}
	var counts := {}
	for path in paths:
		var item := root.create_child()
		var verdict := fill_row(item, path, times)
		if verdict:
			counts[verdict] = counts.get(verdict, 0) + 1
		if path == chosen:
			item.select(0)
	is_filling = false
	table.visible = not paths.is_empty()
	empty_note.visible = paths.is_empty()
	show_state(counts)

## Returns the verdict that it shows, or empty.
func fill_row(item: TreeItem, path: String, times: Dictionary) -> String:
	var battle: Resource = database.get_resource(path)
	var level := get_level(path)
	item.set_metadata(0, path)
	item.set_text(Column.NAME, JRPGCatalog.get_title(battle) + (" (*)" if database.is_edited(battle) else ""))
	item.set_icon(Column.NAME, JRPGCatalog.load_icon("battle"))
	item.set_icon_max_width(Column.NAME, int(18 * EditorInterface.get_editor_scale()))
	item.set_tooltip_text(Column.NAME, "%s\n%s" % [JRPGCatalog.get_note(battle), path])
	item.set_cell_mode(Column.LEVEL, TreeItem.CELL_MODE_RANGE)
	item.set_range_config(Column.LEVEL, 1, 99, 1)
	item.set_range(Column.LEVEL, level)
	item.set_editable(Column.LEVEL, true)
	for i in TITLES.size():
		if not i in [Column.NAME, Column.VERDICT]:
			item.set_text_alignment(i, HORIZONTAL_ALIGNMENT_RIGHT)
	if JRPGBalance.get_problem(battle):
		show_verdict(item, "No enemies", "disabled_font_color", JRPGBalance.get_problem(battle))
		return ""
	var result := runner.get_result(path)
	var verdict := JRPGBalance.get_verdict(result)
	var is_old := JRPGBalance.is_old(path, level, result, times)
	if is_old or database.is_edited(battle):
		waiting.append(path)
	if verdict == "":
		show_verdict(item, "Not tried", "disabled_font_color", "")
		return ""
	var rows := JRPGBalance.get_rows(result)
	show_verdict(item, JRPGBalance.VERDICTS[verdict].title, JRPGBalance.VERDICTS[verdict].color, JRPGBalance.VERDICTS[verdict].about)
	item.set_text(Column.ATTACKING, "%d%%" % JRPGBalance.get_win_rate(rows[JRPGBalance.Style.ATTACKING]))
	item.set_text(Column.PLAYING_WELL, "%d%%" % JRPGBalance.get_win_rate(rows[JRPGBalance.Style.PLAYING_WELL]))
	item.set_text(Column.TURNS, str(roundi(rows[JRPGBalance.Style.PLAYING_WELL].turns)))
	item.set_text(Column.HP, "%d%%" % roundi(rows[JRPGBalance.Style.PLAYING_WELL].worst_hp * 100.0) if rows[JRPGBalance.Style.PLAYING_WELL].wins else "-")
	var charged: Dictionary = rows[JRPGBalance.Style.CHARGED]
	var turns := roundi(charged.turns)
	item.set_text(Column.CHARGED, "%d turn%s" % [turns, "" if turns == 1 else "s"])
	if JRPGBalance.is_quick(result) and verdict != "easy":
		item.set_custom_color(Column.CHARGED, get_theme_color("warning_color", "Editor"))
		item.set_tooltip_text(Column.CHARGED, "It is over in one turn, mostly with %s." % charged.finisher)
	var battles := JRPGBalance.get_battles_for_level(result)
	item.set_text(Column.XP, str(battles) if battles else "-")
	if not waiting.has(path):
		return verdict
	# The numbers are of before.
	item.set_text(Column.VERDICT, "Changed")
	for i in range(Column.VERDICT, TITLES.size()):
		item.set_custom_color(i, get_theme_color("disabled_font_color", "Editor"))
		item.set_tooltip_text(i, "Something changed since it was tried. It was %s." % JRPGBalance.VERDICTS[verdict].title.to_lower())
	return ""

func show_verdict(item: TreeItem, text: String, color: String, tooltip: String) -> void:
	item.set_text(Column.VERDICT, text)
	item.set_custom_color(Column.VERDICT, get_theme_color(color, "Editor"))
	item.set_tooltip_text(Column.VERDICT, tooltip)

func show_state(counts: Dictionary) -> void:
	var is_running := runner.is_running()
	try_button.visible = not is_running and not waiting.is_empty()
	try_button.text = "Try %d battle%s" % [waiting.size(), "" if waiting.size() == 1 else "s"]
	all_button.visible = not is_running and waiting.size() < paths.size()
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

func try_battles(chosen: PackedStringArray) -> void:
	database.try_battles(chosen, false)

func _on_item_edited() -> void:
	if is_filling:
		return
	var item := table.get_edited()
	database.set_expected_level(database.get_resource(item.get_metadata(0)), int(item.get_range(Column.LEVEL)))
	# The table can't be made again while it tells about a change.
	refresh.call_deferred()

func _on_item_activated() -> void:
	if table.get_selected() and table.get_selected_column() != Column.LEVEL:
		database.open_report(table.get_selected().get_metadata(0))
