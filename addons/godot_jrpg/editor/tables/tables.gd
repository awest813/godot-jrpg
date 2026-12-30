## The numbers of many files side by side: which ones each category has, how to read and change them, and the little
## sums that can be written, like [code]+10%[/code]. It doesn't need the editor.
@tool
class_name JRPGTables extends RefCounted

const STATS: PackedStringArray = ["hp", "mp", "attack", "defense", "intelligence", "speed", "accuracy", "evasion", "luck"]
## By class, its columns. The [code]path[/code] is a property, or one of a part ([code]stats/attack[/code]).
## [code]min[/code] and [code]max[/code] limit a number, and [code]is_text[/code] is only to read.
const COLUMNS: Dictionary[StringName, Array] = {
	&"Player": [{path = "player_class", is_text = true}, {path = "level", min = 1, max = 99}, {stats = "stats", min = 0}],
	&"Enemy": [{stats = "stats", min = 0}, {path = "xp", min = 0}, {path = "money", min = 0}, {path = "class_points", min = 0}],
	&"ItemEquippable": [{path = "@kind", is_text = true}, {path = "price", min = 0}, {stats = "stats_modifiers"}],
	&"Item": [{path = "price", min = 0}, {path = "quality", min = 0, max = 20}, {path = "rank", min = 1, max = 10},
			{path = "is_consumable"}, {path = "used_on", is_text = true}, {path = "effects", is_text = true}],
	&"Skill": [{path = "mp_cost", min = 0}, {path = "rank", min = 1, max = 10}, {path = "is_strong"},
			{path = "targets", is_text = true}, {path = "effects", is_text = true}],
}
## Shorter names, for the titles of the columns.
const TITLES: Dictionary[String, String] = {
	"attack": "Atk", "defense": "Def", "intelligence": "Int", "speed": "Spd", "accuracy": "Acc", "evasion": "Eva",
	"class_points": "Class pts", "rank": "Wait", "effects": "What it does",
	"is_strong": "Strong", "@kind": "Kind", "mp_cost": "MP",
}
const HELP := "25 writes a number, +5 adds, x1.2 multiplies, and +10% or -10% change a part of it."

static func has_table(type: StringName) -> bool:
	return COLUMNS.has(type)

## The columns of a category, with the stats already apart. Each one has a [code]title[/code] and an [code]about[/code].
static func get_columns(type: StringName) -> Array[Dictionary]:
	var columns: Array[Dictionary] = []
	for column: Dictionary in COLUMNS.get(type, []):
		for stat: String in STATS if column.has("stats") else PackedStringArray([""]):
			var made := column.duplicate()
			if stat:
				made.path = "%s/%s" % [column.stats, stat]
			var property: String = made.path.get_file()
			made.about = "What it is" if property == "@kind" else JRPGForms.get_label(property)
			made.title = TITLES.get(property, made.about)
			columns.append(made)
	return columns

## A number, a bool, or the text of a column that is only to read.
static func get_value(resource: Resource, column: Dictionary) -> Variant:
	var path: String = column.path
	if path == "@kind":
		return JRPGLibrary.humanize(JRPGLibrary.get_class_of(resource))
	if path == "effects":
		return describe_effects(resource.get("effects"))
	if column.has("is_text"):
		return JRPGLibrary.get_value_text(resource, path) if resource.get(path) != null else ""
	if path.contains("/"):
		var stat := get_stat(resource, path)
		return stat.get("base_value") if stat else 0
	return resource.get(path)

static func get_stat(resource: Resource, path: String) -> Resource:
	var stats := resource.get(path.get_base_dir()) as Resource
	return stats.get(path.get_file()) as Resource if stats else null

## Equal ones in a row are told once: a skill of four blows is "4 x Damage...".
static func describe_effects(list: Resource) -> String:
	var texts: PackedStringArray = []
	var counts: PackedInt32Array = []
	for effect: Resource in list.get("entries") if list else []:
		var text := JRPGLibrary.describe(effect)
		if texts and texts[-1] == text:
			counts[-1] += 1
		else:
			texts.append(text)
			counts.append(1)
	for i in texts.size():
		if counts[i] > 1:
			texts[i] = "%d x %s" % [counts[i], texts[i]]
	return ". ".join(texts)

## How high a value is among the ones of its column, from 0 to 1. The root keeps a boss from hiding the differences
## between the others. Nothing stands out when all are the same.
static func get_height(value: int, lowest: int, highest: int) -> float:
	return sqrt(float(value - lowest) / (highest - lowest)) if highest > lowest else 0.0

## What has to be set to change a value: the [code]object[/code], its [code]property[/code] and the [code]value[/code].
## Stats that are missing are made.
static func get_change(resource: Resource, column: Dictionary, value: Variant) -> Dictionary:
	var path: String = column.path
	if not path.contains("/"):
		return {object = resource, property = path, value = value}
	var stat := get_stat(resource, path)
	if stat:
		return {object = stat, property = "base_value", value = value}
	var made := JRPGLibrary.create_stats([])
	made.get(path.get_file()).set("base_value", value)
	var stats := resource.get(path.get_base_dir()) as Resource
	if stats:
		return {object = stats, property = path.get_file(), value = made.get(path.get_file())}
	return {object = resource, property = path.get_base_dir(), value = made}

## The number that somebody wrote, which can be a change of [param old]. Null if it isn't one. See [constant HELP].
static func calculate(old: int, text: String, column: Dictionary = {}) -> Variant:
	text = text.strip_edges().replace(" ", "").replace(",", ".").to_lower()
	var result := 0.0
	if text.ends_with("%") and text.left(1) in ["+", "-"] and text.trim_suffix("%").is_valid_float():
		result = old * (1.0 + text.trim_suffix("%").to_float() / 100.0)
	elif text.left(1) in ["x", "*"] and text.substr(1).is_valid_float():
		result = old * text.substr(1).to_float()
	elif text.begins_with("+") and text.substr(1).is_valid_float():
		result = old + text.substr(1).to_float()
	elif text.is_valid_float():
		result = text.to_float()
	else:
		return null
	return clampi(roundi(result), column.get("min", -9999), column.get("max", 9999999))

## Whether the first value goes before in a column. Numbers start by the highest, and texts by the A.
static func is_before(a: Variant, b: Variant) -> bool:
	if a is String:
		# What is empty goes last.
		return a.naturalnocasecmp_to(b) < 0 if a != "" and b != "" else a != "" and b == ""
	return int(a) > int(b)
