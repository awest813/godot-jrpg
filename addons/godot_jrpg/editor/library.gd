## What the editor tools know about the game data: which classes there are, where the files are, how to
## call each thing and how to make a new one.
##
## In the editor, scripts that are not [code]@tool[/code] can't run: their objects keep the exported
## values, and nothing else works. So this only reads properties and constants of scripts, and also works
## in the running game, where the tests use it.
@tool
class_name JRPGLibrary extends RefCounted

## Folders that the tools don't look into, besides the hidden ones and those with a .gdignore.
const DEMO := "res://addons/godot_jrpg/demo/"
## Empty things from before the demo was a game.
const OLD_THINGS := "res://addons/godot_jrpg/demo/stuff/"
const IGNORED_FOLDERS_SETTING := "godot_jrpg/editor/ignored_folders"
const DEFAULT_IGNORED_FOLDERS: PackedStringArray = ["res://addons/godot_jrpg/tests"]
const TEXT_FILES: PackedStringArray = ["tscn", "tres", "gd", "dialogue", "godot", "cfg"]

# --- Classes ---
## The class_name of the object's script, or of the nearest base that has one. Empty if there is none.
static func get_class_of(object: Object) -> StringName:
	var script := object.get_script() as Script if object else null
	while script:
		if script.get_global_name():
			return script.get_global_name()
		script = script.get_base_script()
	return &""

static func is_a(object: Object, type: StringName) -> bool:
	return is_subclass(get_class_of(object), type)

## Also true when both are the same.
static func is_subclass(type: StringName, base: StringName) -> bool:
	var classes := get_classes()
	while classes.has(type):
		if type == base:
			return true
		type = classes[type].base
	return type == base and type != &""

## By name: base, path of the script and whether it is abstract.
static func get_classes() -> Dictionary[StringName, Dictionary]:
	var classes: Dictionary[StringName, Dictionary] = {}
	for entry in ProjectSettings.get_global_class_list():
		classes[entry.class] = entry
	return classes

## The classes that can be created, sorted by name.
static func get_concrete_classes(base: StringName) -> Array[StringName]:
	var found: Array[StringName] = []
	var classes := get_classes()
	for type in classes:
		if not classes[type].is_abstract and is_subclass(type, base):
			found.append(type)
	found.sort_custom(func(a: StringName, b: StringName): return String(a) < String(b))
	return found

static func get_script_of(type: StringName) -> Script:
	var classes := get_classes()
	return load(classes[type].path) if classes.has(type) else null

## A constant of the script or of its bases.
static func get_constant(script: Script, constant: String, default: Variant = null) -> Variant:
	while script:
		var constants := script.get_script_constant_map()
		if constants.has(constant):
			return constants[constant]
		script = script.get_base_script()
	return default

# --- Files ---
## Every file of the project with one of these extensions.
static func find_files(extensions: PackedStringArray, folder: String = "res://") -> PackedStringArray:
	var found: PackedStringArray = []
	var ignored: PackedStringArray = ProjectSettings.get_setting(IGNORED_FOLDERS_SETTING, DEFAULT_IGNORED_FOLDERS)
	if ignored.has(folder.trim_suffix("/")) or FileAccess.file_exists(folder.path_join(".gdignore")):
		return found
	for file in DirAccess.get_files_at(folder):
		if extensions.has(file.get_extension()):
			found.append(folder.path_join(file))
	for child in DirAccess.get_directories_at(folder):
		# Other plugins have their own resources.
		if not child.begins_with(".") and not (folder == "res://addons" and child != "godot_jrpg"):
			found.append_array(find_files(extensions, folder.path_join(child)))
	return found

## The files that hold a resource of the class, or of one that extends it. It only reads their first line.
static func find_resources(type: StringName) -> PackedStringArray:
	var found: PackedStringArray = []
	for path in find_files(["tres"]):
		if is_subclass(get_class_of_file(path), type):
			found.append(path)
	return found

## The class of every resource file of the game, in one look. The ones of Godot are not there.
static func get_file_classes() -> Dictionary[String, StringName]:
	var found: Dictionary[String, StringName] = {}
	for path in find_files(["tres"]):
		var type := get_class_of_file(path)
		if type:
			found[path] = type
	return found

## The enemies of the battles, in the order of their files, for the [MonsterBook] of a file. The battles of the demo only
## matter to the book of the demo.
static func find_enemies_of_battles(book_path: String) -> Array[Resource]:
	var found: Array[Resource] = []
	for path in find_resources(&"BattleSettings"):
		if is_from_addon(path) != is_from_addon(book_path):
			continue
		var battle := load(path) as Resource
		var entries: Array = battle.get("enemies").duplicate()
		for moment: Resource in battle.get("moments"):
			if moment:
				entries.append_array(moment.get("arrivals"))
		for entry: Resource in entries:
			var enemy: Resource = entry.get("enemy") if entry else null
			if enemy and enemy not in found:
				found.append(enemy)
	return found

static func get_class_of_file(path: String) -> StringName:
	var file := FileAccess.open(path, FileAccess.READ)
	return StringName(file.get_line().get_slice("script_class=\"", 1).get_slice("\"", 0)) if file else &""

## The scenes whose root has a script of the class. Inherited scenes count too.
static func find_scenes(type: StringName) -> PackedStringArray:
	var found: PackedStringArray = []
	for path in find_files(["tscn"]):
		if is_subclass(get_class_of_scene(path), type):
			found.append(path)
	return found

## Reads the class of the root from the text of the scene, without loading its meshes and textures.
static func get_class_of_scene(path: String) -> StringName:
	var text := FileAccess.get_file_as_string(path)
	var start := text.find("\n[node ")
	if start < 0:
		return &""
	var end := text.find("\n[node ", start + 1)
	var root := text.substr(start, end - start if end > 0 else -1)
	var is_instance := not root.contains("\nscript = ExtResource(")
	var id := root.get_slice("instance=ExtResource(\"" if is_instance else "\nscript = ExtResource(\"", 1).get_slice("\"", 0)
	for line in text.left(start).split("\n"):
		if line.begins_with("[ext_resource") and line.contains(" id=\"%s\"" % id):
			var target := line.get_slice(" path=\"", 1).get_slice("\"", 0)
			if is_instance:
				return get_class_of_scene(target) if target.get_extension() == "tscn" else &""
			for type in ProjectSettings.get_global_class_list():
				if type.path == target:
					return type.class
	return &""

## The files that mention this one, by its path or its UID.
static func find_users(path: String) -> PackedStringArray:
	var names: PackedStringArray = [path]
	var id := ResourceLoader.get_resource_uid(path)
	if id != ResourceUID.INVALID_ID:
		names.append(ResourceUID.id_to_text(id))
	var users: PackedStringArray = []
	for file in find_files(TEXT_FILES):
		if file == path:
			continue
		var text := FileAccess.get_file_as_string(file)
		for mention in names:
			# With the quote, "axe.tres" doesn't match "axe.tres.import" or a longer UID.
			if text.contains(mention + "\"") or text.contains(mention + "'"):
				users.append(file)
				break
	return users

## A path in the folder that no file has yet.
static func get_free_path(folder: String, title: String, extension: String = "tres") -> String:
	var base := title.strip_edges().to_snake_case().validate_filename().replace(" ", "_").replace("'", "")
	if base == "":
		base = "new"
	var path := folder.path_join("%s.%s" % [base, extension])
	var number: int = 2
	while FileAccess.file_exists(path):
		path = folder.path_join("%s_%d.%s" % [base, number, extension])
		number += 1
	return path

# --- Texts ---
## Like [code]in[/code], which doesn't see the empty properties of scripts that can't run in the editor.
static func has_property(object: Object, property: StringName) -> bool:
	return object != null and object.get_property_list().any(func(entry: Dictionary): return entry.name == property)

## The property that holds the name shown to the player, or an empty text.
static func get_title_property(object: Object) -> StringName:
	for property: StringName in [&"display_name", &"name"]:
		if object.get(property) is String:
			return property
	return &""

## How to call something in a list: its description, its name or its file.
static func get_title(value: Variant) -> String:
	if value is Object:
		if not is_instance_valid(value):
			return ""
		if get_constant(value.get_script(), "EDITOR_TEXT"):
			return describe(value)
		var property := get_title_property(value)
		if property and value.get(property):
			return value.get(property)
		if value is Resource and value.resource_path and not value.resource_path.contains("::"):
			return value.resource_path.get_file().get_basename()
		return humanize(get_class_of(value))
	if value is Array:
		return ", ".join(value.map(get_title))
	if value is bool:
		return "on" if value else "off"
	if value is float:
		return String.num(value, 2).trim_suffix(".0")
	if value is String and (value.begins_with("res://") or value.begins_with("uid://")):
		return ResourceUID.ensure_path(value).get_file().get_basename()
	return str(value)

## Fills the constant [code]EDITOR_TEXT[/code] of the object's script. See [Command].
static func describe(object: Object) -> String:
	if object == null:
		return "(empty)"
	var text: String = get_constant(object.get_script(), "EDITOR_TEXT", "")
	if text == "":
		return humanize(String(get_class_of(object)).trim_prefix("Command"))
	var optional := RegEx.create_from_string("\\[([^\\]]*?\\{(\\w+)\\}[^\\]]*)\\]")
	for part in optional.search_all(text):
		text = text.replace(part.get_string(), part.get_string(1) if object.get(part.get_string(2)) else "")
	var result := ""
	var last: int = 0
	for part in RegEx.create_from_string("\\{(\\w+)\\}").search_all(text):
		result += text.substr(last, part.get_start() - last) + get_value_text(object, part.get_string(1))
		last = part.get_end()
	return (result + text.substr(last)).strip_edges().replace("\n", " ")

## A property as a text: enums by name, and what is missing as a question mark.
static func get_value_text(object: Object, property: String) -> String:
	var value: Variant = object.get(property)
	if value is int:
		for entry in object.get_property_list():
			if entry.name == property and entry.hint == PROPERTY_HINT_ENUM:
				for option: String in entry.hint_string.split(","):
					if option.get_slice(":", 1).to_int() == value:
						return option.get_slice(":", 0).to_lower()
	if value == null or value is String and value == "" or value is Array and value.is_empty():
		return "?"
	return get_title(value)

static func humanize(type: String) -> String:
	return type.to_snake_case().replace("_", " ").capitalize() if type else ""

static func get_icon(object: Object) -> Texture2D:
	for property: String in ["icon", "face"]:
		if object and object.get(property) is Texture2D:
			return object.get(property)
	return null

# --- Lists of commands ---
## The lists inside a command, like the two of [CommandIf]. Each one has a title, and the object and the
## property where it is, which can still be empty. A list saved as a file isn't a part of the command.
static func get_branches(command: Object) -> Array[Dictionary]:
	var branches: Array[Dictionary] = []
	if command == null:
		return branches
	for entry in command.get_property_list():
		if not entry.usage & PROPERTY_USAGE_STORAGE:
			continue
		if entry.type == TYPE_OBJECT and entry.hint_string == "CommandList":
			var list := command.get(entry.name) as Resource
			if get_constant(command.get_script(), "SHARED_LIST") != entry.name and (list == null or is_local(list)):
				branches.append({title = humanize(entry.name), owner = command, property = entry.name})
		elif entry.type == TYPE_ARRAY:
			for item: Variant in command.get(entry.name):
				# The commands of a choice, but not those of a condition or an enemy.
				if item is Resource and has_property(item, "commands"):
					branches.append({title = get_title(item), owner = item, property = "commands"})
	return branches

## Whether the resource is saved inside something else, instead of having its own file.
static func is_local(resource: Resource) -> bool:
	return resource.resource_path == "" or resource.resource_path.contains("::")

# --- New things ---
## Makes a resource of the class. It also works with scripts that can't run in the editor.
static func create(type: StringName) -> Resource:
	var script := get_script_of(type)
	if script == null:
		return null
	var resource: Resource = ClassDB.instantiate(script.get_instance_base_type())
	resource.set_script(script)
	return resource

## Tells the new parts of a file which file they are in. Without a path the editor thinks that they belong to the open
## scene: changing them would mark it as unsaved, and be undone with it.
static func name_parts(resource: Resource) -> void:
	var path := resource.resource_path.get_slice("::", 0)
	if path.get_extension() == "tres":
		name_parts_in(resource, path, [])

static func name_parts_in(value: Variant, path: String, seen: Array[Resource]) -> void:
	if value is Array:
		for item: Variant in value:
			name_parts_in(item, path, seen)
	elif value is Dictionary:
		name_parts_in(value.keys(), path, seen)
		name_parts_in(value.values(), path, seen)
	elif value is Resource and not value is Script and not seen.has(value):
		if value.resource_path == "":
			if value.resource_scene_unique_id == "":
				value.resource_scene_unique_id = Resource.generate_scene_unique_id()
			var part_path := "%s::%s" % [path, value.resource_scene_unique_id]
			if ResourceLoader.has_cached(part_path):
				value.resource_scene_unique_id = Resource.generate_scene_unique_id()
				part_path = "%s::%s" % [path, value.resource_scene_unique_id]
			value.resource_path = part_path
		elif value.resource_path.get_slice("::", 0) != path:
			return
		seen.append(value)
		for property: Dictionary in value.get_property_list():
			if property.usage & PROPERTY_USAGE_STORAGE and property.type in [TYPE_OBJECT, TYPE_ARRAY, TYPE_DICTIONARY]:
				name_parts_in(value.get(property.name), path, seen)

## Whether a file came with the addon, the demo included, instead of being of this game.
static func is_from_addon(path: String) -> bool:
	return path.begins_with("res://addons/")

## What the framework brings for every game, which is not the game nor its demo.
static func is_from_framework(path: String) -> bool:
	return is_from_addon(path) and (not path.begins_with(DEMO) or path.begins_with(OLD_THINGS))

## The files of this game go first, and then the ones that came with the addon.
static func is_before(path: String, title: String, other_path: String, other_title: String) -> bool:
	if is_from_addon(path) != is_from_addon(other_path):
		return is_from_addon(other_path)
	return title.naturalnocasecmp_to(other_title) < 0

## Makes a resource that already works in the game, with what the class needs to not be empty.
static func create_filled(type: StringName, title: String = "") -> Resource:
	var resource := create(type)
	if resource == null:
		return null
	var property := get_title_property(resource)
	if property:
		resource.set(property, title)
	if is_subclass(type, &"Battler"):
		resource.set("stats", create_stats([60, 10, 10, 5, 5, 8, 10, 5, 5]))
		resource.set("traits", create(&"TraitList"))
	if is_subclass(type, &"Enemy"):
		# Two of them are an easy fight for a new character of level 1.
		resource.set("stats", create_stats([35, 10, 8, 4, 5, 8, 10, 5, 5]))
		var controller := create(&"EnemyAIController")
		controller.set("brain", create(&"BrainSkills"))
		resource.set("controller", controller)
		resource.set("xp", 10)
		resource.set("money", 5)
	elif is_subclass(type, &"Player"):
		resource.set("stats", create_stats([100, 20, 12, 8, 8, 10, 10, 5, 5]))
		resource.set("controller", create(&"PlayerManualController"))
		resource.set("xp_formula", create(&"FormulaXPPokemon"))
		resource.set("grimoire", create(&"Grimoire"))
		var equip := create(&"EquipmentSlots")
		for slot: String in ["weapon", "armor", "accessory", "head", "shield"]:
			equip.set(slot, create(StringName(slot.capitalize() + "Slot")))
		resource.set("equip", equip)
	elif type == &"BattleSettings":
		resource.set("stage", load("res://addons/godot_jrpg/demo/battle/stage_field.tscn"))
	elif type == &"PartyOrder":
		resource.set("brain", create(&"BrainPlanner"))
	elif type == &"PlayerClass":
		resource.set("traits", create(&"TraitList"))
		for stat: String in ["hp", "mp", "attack", "defense", "intelligence", "speed", "accuracy", "evasion", "luck"]:
			var growth := create(&"FormulaStatGrowthLinear")
			growth.set("per_level", 10.0 if stat == "hp" else 1.0)
			resource.set(stat + "_growth", growth)
	elif type == &"TeamSkill":
		resource.set("targets", create(&"Target"))
		resource.set("effects", create(&"EffectList"))
		resource.set("used_on", 1)
		resource.set("is_strong", true)
		resource.set("partners", Array([create(&"TeamPart")], TYPE_OBJECT, &"Resource", get_script_of(&"TeamPart")))
	elif type == &"Skill" or type == &"Item":
		resource.set("targets", create(&"Target"))
		resource.set("effects", create(&"EffectList"))
	elif is_subclass(type, &"ItemEquippable"):
		resource.set("stats_modifiers", create_stats([]))
		resource.set("traits", create(&"TraitList"))
	elif type == &"Status":
		resource.set("traits", create(&"TraitList"))
	elif type == &"Quest":
		resource.set("steps", Array([create(&"QuestStep")], TYPE_OBJECT, &"Resource", get_script_of(&"QuestStep")))
	elif type == &"SlotMachine":
		resource.set("symbols", make_slot_symbols())
	elif type == &"PrizeCounter":
		resource.set("prizes", Array([create(&"TokenPrize")], TYPE_OBJECT, &"Resource", get_script_of(&"TokenPrize")))
	elif type == &"Arena":
		resource.set("ranks", Array([create(&"ArenaRank")], TYPE_OBJECT, &"Resource", get_script_of(&"ArenaRank")))
	elif type == &"QuestBoard":
		resource.set("requests", Array([create(&"BoardRequest")], TYPE_OBJECT, &"Resource", get_script_of(&"BoardRequest")))
	elif type == &"EncounterTable":
		resource.set("entries", Array([create(&"EncounterEntry")], TYPE_OBJECT, &"Resource", get_script_of(&"EncounterEntry")))
	elif type == &"SkillBoard":
		var panel := JRPGBoards.make_panel(resource, Vector2i.ZERO)
		panel.set("amount", 10)
		resource.set("panels", JRPGBoards.to_panels([panel]))
		resource.set("last_id", 1)
		resource.set("starting_points", 3)
	elif type == &"Mount":
		var example := load("res://addons/godot_jrpg/demo/mounts/clover.tres") as Resource
		for shared: String in ["visual", "call_sound", "hoof_sound"]:
			resource.set(shared, example.get(shared))
	elif type == &"Party":
		resource.set("inventory", create(&"Inventory"))
	return resource

## The values are in the order of [enum Stat.ID]. The missing ones are 0.
static func create_stats(values: Array) -> Resource:
	var stats := create(&"Stats")
	var ids: Dictionary = get_constant(get_script_of(&"Stat"), "ID")
	for id: String in ids:
		var stat := create(&"Stat")
		stat.set("display_name", id.capitalize() if id.length() > 2 else id)
		stat.set("id", ids[id])
		stat.set("base_value", values[ids[id]] if ids[id] < values.size() else 0)
		stats.set(id.to_lower(), stat)
	return stats

## A copy with its own parts. What has its own file is still shared.
static func duplicate_resource(resource: Resource) -> Resource:
	return resource.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)

## The ones of the demo, which give back about 94% of the tokens.
static func make_slot_symbols() -> Array:
	var found: Array[Resource] = []
	for values: Array in [["Acorns", "acorn", 6, 5, 1], ["Berries", "berries", 5, 12, 0], ["Bells", "bell", 4, 30, 0], ["Crowns", "crown", 3, 50, 0], ["Skulls", "bone_king", 2, 150, 0]]:
		var symbol := create(&"SlotSymbol")
		symbol.set("display_name", values[0])
		symbol.set("icon", load("res://addons/godot_jrpg/demo/games/icons/%s.png" % values[1]))
		symbol.set("count", values[2])
		symbol.set("three", values[3])
		symbol.set("two", values[4])
		found.append(symbol)
	return Array(found, TYPE_OBJECT, &"Resource", get_script_of(&"SlotSymbol"))
