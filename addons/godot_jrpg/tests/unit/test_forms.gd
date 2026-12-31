## The catalog of the Database and the arrangement of its forms, which only have names of classes and properties.
extends TestCase

func test_catalog() -> void:
	for tab in JRPGCatalog.get_tabs():
		check(JRPGLibrary.get_script_of(tab.type) != null, "%s exists" % tab.type)
		check(JRPGCatalog.load_icon(tab.icon) != null, "%s has an icon" % tab.title)
		check(tab.one and tab.about and tab.folder, "%s is explained" % tab.title)
	check_eq(JRPGCatalog.find_tab(&"Weapon").title, "Equipment", "a class goes where its base is")
	check(JRPGCatalog.find_tab(&"Trait").is_empty(), "a part has no place of its own")

func test_catalog_describes_every_file() -> void:
	var classes := JRPGLibrary.get_file_classes()
	check(classes.size() > 100, "it found the files")
	for path in classes:
		if JRPGCatalog.find_tab(classes[path]):
			var resource := load(path) as Resource
			check(JRPGCatalog.get_title(resource) != "", path)
			check(JRPGCatalog.get_icon(resource) != null, path)
			JRPGCatalog.get_note(resource)
	var battle := load("res://addons/godot_jrpg/demo/battle/road_1.tres") as Resource
	check_eq(JRPGCatalog.get_title(battle), "Road 1", "one without a name takes the one of its file")
	check(JRPGCatalog.get_note(battle).begins_with("Skeleton"), "a battle says who is in it")
	check_eq(JRPGCatalog.count([1], "step"), "1 step", "one")
	check_eq(JRPGCatalog.count(null, "step"), "0 steps", "none")

func test_command_icons() -> void:
	for type in JRPGLibrary.get_concrete_classes(&"Command"):
		var menu: String = JRPGLibrary.get_constant(JRPGLibrary.get_script_of(type), "EDITOR_MENU", "")
		if menu and JRPGLibrary.get_script_of(type).resource_path.begins_with("res://addons/godot_jrpg/resources/"):
			check(JRPGCatalog.COMMAND_ICONS.has(menu.get_slice("/", 0)), "the group of %s has an icon" % type)
	for icon: String in JRPGCatalog.COMMAND_ICONS.values() + JRPGCatalog.EVENT_ICONS.values():
		check(JRPGCatalog.load_icon(icon) != null, icon)

func test_layouts_match_the_classes() -> void:
	for type in JRPGForms.LAYOUTS:
		var seen: Array[String] = []
		for part: Array in JRPGForms.LAYOUTS[type]:
			for property: String in part[1]:
				check(not seen.has(property), "%s.%s is only once" % [type, property])
				seen.append(property)
				# The one of all the equipment also has what only some of them have.
				if type != &"ItemEquippable" or part[0] != "Kind":
					check(not JRPGForms.get_script_property(type, property).is_empty(), "%s.%s exists" % [type, property])
	for type in JRPGForms.HOLDERS:
		check(not JRPGForms.get_script_property(type, JRPGForms.HOLDERS[type]).is_empty(), "%s has what it holds" % type)
	check_eq(JRPGForms.get_layout(load("res://addons/godot_jrpg/demo/items/iron_axe.tres")), JRPGForms.LAYOUTS[&"Weapon"], "the nearest class")

func test_names() -> void:
	check_eq(JRPGForms.get_label("hp_regen"), "HP regen", "a stat")
	check_eq(JRPGForms.get_label("heals_below"), "Heals below", "a sentence")
	check_eq([JRPGForms.get_label("xp_rate"), JRPGForms.get_label("xp_rate", &"Difficulty")], ["XP for knocking over", "XP"], "one of a class")
	check_eq(JRPGForms.get_label("display_name"), "Name", "a better name")
	check_eq(JRPGForms.get_class_title(&"TraitStatusCancel", &"Trait"), "Status cancel", "without the name of its base")
	check_eq(JRPGForms.get_class_group(&"TraitStat"), "Value traits", "its folder")
	check_eq(JRPGForms.get_item_class("24/17:Skill"), &"Skill", "what an array has")
	check(JRPGForms.is_file_class(&"Battler"), "a player or an enemy")
	check(JRPGForms.is_file_class(&"Skill") and not JRPGForms.is_file_class(&"Trait"), "a file, and a part")

func test_explanations() -> void:
	var skill: Skill = load("res://addons/godot_jrpg/demo/skills/fire.tres")
	check(JRPGForms.get_property_about(skill, "rank").begins_with("How long the user waits"), "a property")
	check_eq(JRPGForms.get_property_about(skill, "mp_cost"), "", "one without an explanation")
	check_eq(JRPGCatalog.to_plain("See [member Skill.rank] and [Skill], [b]now[/b]."), "See Skill.rank and Skill, now.", "without marks")
	for type in JRPGLibrary.get_concrete_classes(&"Command"):
		check(JRPGCatalog.get_about(JRPGLibrary.get_script_of(type)) != "", "%s is explained" % type)

func test_effects_and_traits_say_what_they_do() -> void:
	for base: StringName in [&"Effect", &"Trait"]:
		for type in JRPGLibrary.get_concrete_classes(base):
			var script := JRPGLibrary.get_script_of(type)
			var text: String = JRPGLibrary.get_constant(script, "EDITOR_TEXT", "")
			check(text != "", "%s has a text" % type)
			for part in RegEx.create_from_string("\\{(\\w+)\\}").search_all(text):
				check(part.get_string(1) in JRPGLibrary.create(type), "%s.%s exists" % [type, part.get_string(1)])
	var fire: Skill = load("res://addons/godot_jrpg/demo/skills/fire.tres")
	check(JRPGLibrary.describe(fire.effects.entries[0]).ends_with("Fire"), "the damage of a spell says its element")

func test_only_what_matters_is_asked() -> void:
	var moment := BattleMoment.new()
	moment.when = BattleMoment.When.HP
	check(not JRPGForms.is_hidden(moment, "hp") and JRPGForms.is_hidden(moment, "turns"), "its HP")
	moment.when = BattleMoment.When.TURNS
	check(JRPGForms.is_hidden(moment, "hp") and not JRPGForms.is_hidden(moment, "turns"), "its turns")
	moment.when = BattleMoment.When.FALLS
	check(JRPGForms.is_hidden(moment, "skill"), "who fell can't use a skill")
	moment.skill = Skill.new()
	check(not JRPGForms.is_hidden(moment, "skill"), "but a wrong one is shown")
	var choices := JRPGForms.get_choices(moment, "when").split(",")
	check_eq(choices.size(), BattleMoment.When.size(), "every value has words")
	check_eq(choices[2], "When its HP is low:2", "with its number")
	check_eq(JRPGForms.get_choices(moment, "hp"), "", "and nothing for the others")
