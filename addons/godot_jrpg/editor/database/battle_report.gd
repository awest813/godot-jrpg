## How hard a battle is: the verdict, the numbers behind it at three levels, and what to look at.
@tool
extends VBoxContainer

const Tools := preload("res://addons/godot_jrpg/editor/ui/tools.gd")
const Runner := preload("res://addons/godot_jrpg/editor/database/balance_runner.gd")
const COLUMNS: PackedStringArray = ["", "Won", "Turns", "HP left", "In a bad one", "Fell"]
## What the columns are, for the tooltips.
const ABOUT: PackedStringArray = ["The level of the party, and how it plays.", "How many of the battles.", "On average.",
		"Of the whole party, after winning.", "After the worst tenth of the victories.", "How many members in each victory."]

## The height of a line of the table.
const LINE := 23.0
const WON_WIDTH := 62.0

var runner: Runner
var settings: Resource
var title: Label
var about: Label
var old_label: Label
var table: Tree
var advice: Label
var note: Label

func _ready() -> void:
	var scale := EditorInterface.get_editor_scale()
	add_theme_constant_override("separation", int(8 * scale))
	title = Label.new()
	title.add_theme_font_override("font", get_theme_font("title", "EditorFonts"))
	title.add_theme_font_size_override("font_size", int(20 * scale))
	add_child(title)
	about = Label.new()
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(about)
	old_label = Label.new()
	old_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	old_label.add_theme_color_override("font_color", get_theme_color("warning_color", "Editor"))
	add_child(old_label)
	table = Tree.new()
	table.columns = COLUMNS.size()
	table.hide_root = true
	table.column_titles_visible = true
	table.hide_folding = true
	table.select_mode = Tree.SELECT_ROW
	for i in COLUMNS.size():
		table.set_column_title(i, COLUMNS[i])
		table.set_column_title_tooltip_text(i, ABOUT[i])
		table.set_column_title_alignment(i, HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT)
	table.set_column_expand(0, false)
	# "100%" is longer than the title.
	table.set_column_custom_minimum_width(1, int(WON_WIDTH * scale))
	table.set_column_custom_minimum_width(0, int(130 * scale))
	add_child(table)
	advice = Label.new()
	advice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(advice)
	note = Tools.make_note(self, "Each line is 100 battles of the starting party, raised to that level, with the things it starts with. "
			+ "It chooses alone and uses no items, so a person does a bit better. "
			+ "Fully charged is how it goes for who saved the charge of everybody, and knows every team attack of the game.")
	runner.changed.connect(refresh)

func edit(_settings: Resource) -> void:
	settings = _settings
	refresh()

func refresh() -> void:
	if settings == null:
		return
	var path := settings.resource_path
	var level: int = settings.get("expected_level")
	var result := runner.get_result(path)
	var verdict := JRPGBalance.get_verdict(result)
	var problem := JRPGBalance.get_problem(settings)
	var is_trying := runner.is_running() and runner.asked.any(func(request: Dictionary): return request.path == path)
	var has_result := verdict != "" and problem == ""
	for part: Control in [table, advice, note]:
		part.visible = has_result
	title.remove_theme_color_override("font_color")
	if has_result:
		title.text = "%s at level %d" % [JRPGBalance.VERDICTS[verdict].title, int(result.level)]
		title.add_theme_color_override("font_color", get_theme_color(JRPGBalance.VERDICTS[verdict].color, "Editor"))
		about.text = JRPGBalance.VERDICTS[verdict].about
		fill_table(result)
		advice.text = "\n".join(Array(JRPGBalance.get_advice(result)).map(func(line: String): return "•  " + line))
	else:
		title.text = "Can't be tried" if problem else "Not tried yet"
		about.text = problem if problem else "Choose the level that the party will have there, and press Simulate."
	old_label.text = ""
	if is_trying:
		old_label.text = "Trying it now..."
	elif runner.problem:
		old_label.text = runner.problem
	elif has_result and JRPGBalance.is_old(path, level, result):
		old_label.text = "Something changed since then. Press Simulate to try it again."
	old_label.visible = old_label.text != ""

func fill_table(result: Dictionary) -> void:
	table.clear()
	var root := table.create_item()
	var header: TreeItem = null
	var lines := 0
	for row: Dictionary in result.rows:
		if header == null or header.get_metadata(0) != int(row.level):
			header = root.create_child()
			lines += 1
			header.set_metadata(0, int(row.level))
			header.set_text(0, "Level %d" % int(row.level))
			header.set_custom_font(0, get_theme_font("bold", "EditorFonts"))
			for i in COLUMNS.size():
				header.set_selectable(i, false)
		var item := header.create_child()
		lines += 1
		item.set_text(0, row.style)
		item.set_text(1, "%d%%" % JRPGBalance.get_win_rate(row))
		item.set_text(2, str(roundi(row.turns)))
		if row.wins:
			item.set_text(3, "%d%%" % roundi(row.hp * 100.0))
			item.set_text(4, "%d%%" % roundi(row.worst_hp * 100.0))
			item.set_text(5, "%.1f" % row.fallen if row.fallen >= 0.05 else "-")
		else:
			for i in [3, 4, 5]:
				item.set_text(i, "-")
		for i in range(1, COLUMNS.size()):
			item.set_text_alignment(i, HORIZONTAL_ALIGNMENT_RIGHT)
		if int(row.level) != int(result.level):
			for i in COLUMNS.size():
				item.set_custom_color(i, get_theme_color("disabled_font_color", "Editor"))
	table.custom_minimum_size.y = (LINE * lines + 52.0) * EditorInterface.get_editor_scale()
