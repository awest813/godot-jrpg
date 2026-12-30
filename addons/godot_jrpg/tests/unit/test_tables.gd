## The tables of the Database, without the editor.
extends TestCase

const DEMO := "res://addons/godot_jrpg/demo/"

func find_column(type: StringName, title: String) -> Dictionary:
	for column in JRPGTables.get_columns(type):
		if column.title == title:
			return column
	return {}

func test_every_table_reads_every_file() -> void:
	var classes := JRPGLibrary.get_file_classes()
	for type in JRPGTables.COLUMNS:
		check(not JRPGCatalog.find_tab(type).is_empty(), "%s is a category" % type)
		for path in classes:
			if JRPGLibrary.is_subclass(classes[path], type):
				for column in JRPGTables.get_columns(type):
					check(JRPGTables.get_value(load(path), column) != null, "%s of %s" % [column.path, path])

func test_reading_and_changing() -> void:
	var enemy := JRPGLibrary.duplicate_resource(load(DEMO + "actors/enemies/skeleton.tres"))
	var attack := find_column(&"Enemy", "Atk")
	check_eq(JRPGTables.get_value(enemy, attack), enemy.stats.attack.base_value, "a stat")
	var change := JRPGTables.get_change(enemy, attack, 77)
	change.object.set(change.property, change.value)
	check_eq(enemy.stats.attack.base_value, 77, "is changed")
	enemy.stats.attack = null
	check_eq(JRPGTables.get_value(enemy, attack), 0, "a missing one is 0")
	change = JRPGTables.get_change(enemy, attack, 5)
	change.object.set(change.property, change.value)
	check_eq(enemy.stats.attack.base_value, 5, "and is made")
	var weapon := Weapon.new()
	change = JRPGTables.get_change(weapon, find_column(&"ItemEquippable", "Atk"), 3)
	change.object.set(change.property, change.value)
	check_eq(weapon.stats_modifiers.attack.base_value, 3, "also without any stats")
	check_eq(JRPGTables.get_value(weapon, find_column(&"ItemEquippable", "Kind")), "Weapon", "what it is")

func test_effects_in_words() -> void:
	var text: String = JRPGTables.describe_effects(load(DEMO + "skills/hundred_cuts.tres").effects)
	check(text.begins_with("4 x Damage"), "equal blows are told once: " + text)
	check_eq(JRPGTables.describe_effects(null), "", "nothing")

func test_little_sums() -> void:
	for entry: Array in [["25", 25], [" +5 ", 105], ["-5", -5], ["x1.2", 120], ["*0,5", 50], ["+10%", 110], ["-10 %", 90]]:
		check_eq(JRPGTables.calculate(100, entry[0]), entry[1], entry[0])
	for text: String in ["", "a lot", "10%", "x", "+"]:
		check_eq(JRPGTables.calculate(100, text), null, "not a number: " + text)
	check_eq(JRPGTables.calculate(5, "40", {min = 1, max = 10}), 10, "not above the highest")
	check_eq(JRPGTables.calculate(5, "-3", {min = 0}), 0, "nor below the lowest")

func test_order() -> void:
	check(JRPGTables.is_before(5, 3) and not JRPGTables.is_before(3, 3), "the highest number first")
	check(JRPGTables.is_before("Axe", "Bow") and JRPGTables.is_before("Bow", "") and not JRPGTables.is_before("", "Bow"), "texts by the A")

func test_random_battles_in_words() -> void:
	var entries: Array = load(DEMO + "battle/downs.tres").entries
	check(JRPGForms.get_item_title(entries, 0).begins_with("43%  Grass 1: Skeleton"), JRPGForms.get_item_title(entries, 0))
	check(JRPGForms.get_item_title(entries, 2).contains("if it is from 20:00"), JRPGForms.get_item_title(entries, 2))
	check_eq(JRPGForms.get_item_title([EncounterEntry.new()], 0), "(no battle yet)", "an empty one")

func test_what_stands_out() -> void:
	check_eq(JRPGTables.get_height(10, 10, 10), 0.0, "nothing when all are the same")
	check_eq(JRPGTables.get_height(0, 0, 1200), 0.0, "the lowest")
	check_eq(JRPGTables.get_height(1200, 0, 1200), 1.0, "the highest")
	check(JRPGTables.get_height(170, 60, 1200) > 0.25, "a boss doesn't hide the others")
