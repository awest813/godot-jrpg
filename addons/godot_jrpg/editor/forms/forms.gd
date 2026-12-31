## How the form of each class is arranged: what goes together, in what order and what it is called.
##
## What a layout doesn't mention goes after it, so a new property is never lost. See [code]form_plugin.gd[/code].
@tool
class_name JRPGForms extends RefCounted

## By class, its parts: a title and the properties. The one of the nearest base is used.
const LAYOUTS: Dictionary[StringName, Array] = {
	&"Player": [
		["Who it is", ["name", "description", "face", "visual"]],
		["Class and skills", ["level", "player_class", "second_class", "classes", "skill_board", "skills"]],
		["Stats", ["stats", "elements", "traits"]],
		["What they wear", ["equip"]],
		["In battle", ["controller", "order"]],
		["More", ["xp", "xp_formula", "grimoire", "status", "dead_status"]],
	],
	&"Enemy": [
		["Who it is", ["name", "description", "face", "visual"]],
		["Stats", ["stats", "elements", "traits"]],
		["How it fights", ["skills", "controller"]],
		["What it leaves", ["xp", "money", "class_points", "loot", "stealable"]],
		["More", ["grimoire", "status", "dead_status"]],
	],
	&"PlayerClass": [
		["What it is", ["name", "description"]],
		["What it learns", ["levels", "mastery_traits", "traits", "grimoire"]],
	],
	&"Party": [["Who is in it", ["players", "reserve", "max_active"]], ["What they carry", ["money", "inventory", "recipes", "mount"]], ["What they do together", ["team_skills"]]],
	&"Mount": [["What it is", ["display_name", "description", "visual"]], ["How it moves", ["run_speed", "walk_speed", "turn_speed"]],
			["Enemies", ["knocks_below", "xp_rate", "encounter_rate"]], ["Sounds", ["call_sound", "hoof_sound"]]],
	&"PartyOrder": [["What the player reads", ["display_name", "description"]], ["What they do", ["brain"]]],
	&"BattleMoment": [["When", ["enemy", "when", "hp", "turns"]], ["What happens", ["arrivals", "skill", "music"]]],
	&"BattleSettings": [
		["Who is there", ["enemies"]],
		["How it looks and sounds", ["stage", "music", "transition"]],
		["What can happen", ["can_escape", "allows_surprise", "allows_monster_team", "can_retry", "rules"]],
	],
	&"MonsterBook": [["What the player opens", ["display_name"]], ["Its pages, by number", ["enemies"]]],
	&"Bond": [
		["Who it is", ["player", "person", "description", "greeting"]],
		["How they get closer", ["levels"]],
		["Gifts", ["loved", "liked", "disliked"]],
		["What they say about a gift", ["loved_text", "liked_text", "other_text", "disliked_text"]],
		["Romance", ["can_romance", "romance_level", "romance_scene", "romance_traits", "romance_description"]],
		["Going out together", ["outings", "visual"]],
	],
	&"BondLevel": [["What it is", ["title", "points", "scene"]], ["What it gives", ["traits", "description", "team_skill"]]],
	&"BondBook": [["Whose bonds", ["display_name", "hero", "bonds"]],
			["Points", ["battle_points", "loved_points", "liked_points", "other_points", "disliked_points", "caught_points"]],
			["Rules", ["gifts_per_day", "allows_many"]]],
	&"Difficulty": [["What the player reads", ["display_name", "description"]], ["The enemies", ["enemy_traits"]], ["After a battle", ["xp_rate", "money_rate"]]],
	&"DifficultyList": [["From the easiest one", ["difficulties"]], ["The one marked at the start", ["normal"]]],
	&"EncounterTable": [
		["Which battles", ["entries"]],
		["How hard they are, in Balance", ["expected_level"]],
		["How they start", ["is_visible", "visible_count", "average_distance", "condition"]],
		["Surprises", ["party_first_chance", "enemies_first_chance"]],
	],
	&"TeamSkill": [
		["What it is", ["display_name", "description", "icon", "used_on"]],
		["Who starts", ["leader", "targets", "effects"]],
		["Who follows", ["partners"]],
		["What it costs to each one", ["is_strong", "mp_cost", "rank"]],
		["How the first one looks", ["animation", "is_melee", "vfx", "message"]],
	],
	&"TeamPart": [["What they do", ["player", "skill", "power", "rank"]]],
	&"Skill": [
		["What it is", ["display_name", "description", "icon", "used_on"]],
		["What it does", ["targets", "effects"]],
		["What it costs", ["mp_cost", "rank", "is_strong"]],
		["How it looks", ["animation", "is_melee", "vfx", "message"]],
	],
	&"Status": [
		["What it is", ["name", "icon"]],
		["What it does", ["traits", "action_restriction", "is_dead_state", "is_battle_only"]],
		["How it looks on the body", ["look_color", "look_body", "look_speed", "look_mark", "look_particles"]],
	],
	&"Item": [
		["What it is", ["display_name", "description", "icon", "price", "is_key"]],
		["What it does", ["used_on", "targets", "effects", "is_consumable", "rank", "vfx", "traits"]],
	],
	&"Weapon": [
		["What it is", ["display_name", "description", "icon", "price", "is_key"]],
		["Kind", ["weapon_type", "is_two_handed"]],
		["What it does", ["stats_modifiers", "elements", "traits"]],
		["How it looks", ["model", "other_hand_model", "vfx"]],
	],
	&"ItemEquippable": [
		["What it is", ["display_name", "description", "icon", "price", "is_key"]],
		["Kind", ["armor_type", "shield_type", "head_type", "accessory_type"]],
		["What it does", ["stats_modifiers", "traits"]],
		["How it looks", ["model"]],
	],
	&"Recipe": [["What it is", ["display_name", "description", "icon"]], ["How it is made", ["work", "parts", "results"]]],
	&"Dish": [
		["What it is", ["display_name", "description", "icon", "price"]],
		["While it lasts", ["meal_traits", "lasts", "meal_description"]],
		["When they eat it", ["effects"]],
	],
	&"Fish": [
		["What it is", ["display_name", "description", "icon", "price"]],
		["Catching it", ["shortest", "longest", "strength", "hint"]],
		["In a recipe", ["ingredient_kinds", "quality"]],
		["Eaten raw", ["used_on", "targets", "effects"]],
	],
	&"FishingRod": [["What it is", ["display_name", "description", "icon", "price", "is_key"]], ["How it fishes", ["power", "model"]]],
	&"FishBook": [["What the player opens", ["display_name"]], ["Its pages, by number", ["fish"]]],
	&"Outing": [
		["What the player chooses", ["display_name"]],
		["Where and when", ["map", "place", "view", "hour", "condition"]],
		["Who can go", ["needs_romance", "level"]],
		["What happens", ["scene", "nice_mood", "wonderful_mood"]],
		["What it gives", ["awkward_points", "nice_points", "wonderful_points", "keepsake"]],
	],
	&"Quest": [["What the player reads", ["display_name", "description", "giver", "is_main"]], ["What to do", ["steps"]]],
	&"QuestStep": [["What the player reads", ["text", "map", "goal"]], ["When it ends", ["enemy", "delivery", "amount", "condition"]]],
	&"QuestBoard": [["The papers", ["display_name", "requests"]]],
	&"BoardRequest": [["", ["quest", "condition", "days_until_back"]]],
	&"WorldMap": [["What it shows", ["display_name", "map", "picture"]], ["Going to a place from far", ["allows_travel", "travel_condition"]]],
	&"WorldPlace": [["What it is", ["display_name", "description", "kind", "map"]], ["Travel", ["can_travel_here", "arrival"]],
			["Secret", ["is_secret", "condition"]]],
	&"Lock": [["What opens it", ["level", "key", "uses_up_key"]], ["What the player reads", ["text"]]],
	&"SlotMachine": [["What it is", ["display_name", "line_bet"]], ["The reels", ["symbols"]]],
	&"PokerTable": [["What it is", ["display_name", "bets"]], ["What it gives", ["prizes", "max_doubles"]]],
	&"Arena": [["What it is", ["display_name", "fighters", "ranks"]]],
	&"TeamMonster": [["What it is", ["display_name", "description", "enemy", "brain"]], ["What it does with others", ["team_skills"]], ["Levels", ["max_level", "growth"]]],
	&"EnemySettings": [["", ["enemy", "nickname", "offset", "model_scale"]]],
	&"ArenaRank": [["What the player reads", ["display_name", "description"]], ["The battles", ["battles", "rest"]], ["To enter", ["fee", "condition"]],
			["The first prize", ["prize", "money", "tokens"]], ["Every other time", ["again_money", "again_tokens"]]],
	&"PrizeCounter": [["What it gives", ["display_name", "prizes"]]],
	&"Shop": [["What it sells", ["display_name", "stock"]], ["Prices", ["buy_rate", "sell_rate"]]],
}
## Better names than the ones of the code.
const LABELS: Dictionary[String, String] = {
	"display_name": "Name", "used_on": "Used in", "rank": "Wait after it", "is_strong": "Strong move", "mp_cost": "MP cost",
	"vfx": "Visual effect", "is_melee": "Runs to the target", "controller": "Who decides", "order": "First order",
	"player_class": "Class", "xp_formula": "XP for each level", "equip": "Equipment", "is_key": "Can't be sold",
	"is_consumable": "Used up", "stats_modifiers": "Adds to the stats", "is_two_handed": "Needs both hands",
	"max_active": "How many fight", "players": "Fight", "reserve": "Wait", "can_escape": "The party can run away",
	"allows_surprise": "Can start with a surprise", "can_retry": "Can be tried again", "allows_monster_team": "The monster team can be called", "average_distance": "Metres between battles",
	"party_first_chance": "The party goes first", "enemies_first_chance": "The enemies go first",
	"is_main": "Main story", "giver": "Who asks for it", "stock": "Things", "is_dead_state": "Out of the battle",
	"is_battle_only": "Ends with the battle", "action_restriction": "What it can't do", "is_wait": "Wait until it ends",
	"loot": "Things it can leave", "stealable": "Things to steal", "can_romance": "They can be together", "romance_level": "Hearts it needs",
	"romance_scene": "What they say", "romance_traits": "What it gives to both", "romance_description": "That, in words", "allows_many": "Many sweethearts",
	"battle_points": "A battle together", "loved_points": "A gift they love", "liked_points": "A gift they like", "other_points": "Any other gift",
	"disliked_points": "A gift they dislike", "caught_points": "Caught stealing from them", "loved": "Loves", "liked": "Likes", "disliked": "Dislikes",
	"work": "How it is made", "meal_traits": "What it gives", "lasts": "How many battles", "meal_description": "That, in words",
	"shortest": "Shortest, in cm", "longest": "Longest, in cm", "strength": "How hard it pulls", "power": "How strong a fish it holds",
	"outings": "Where they can go", "place": "Marker where they stand", "view": "Marker of the camera", "nice_mood": "Mood for a nice time", "wonderful_mood": "Mood for a wonderful one",
	"awkward_points": "If it was awkward", "nice_points": "If it was nice", "wonderful_points": "If it was wonderful",
	"catches": "What bites", "fish_count": "How many before they hide", "regrow_distance": "Metres until they are back",
	"enemy_traits": "What every enemy has", "money_rate": "Money", "uses_up_key": "The key is used up", "money": "Money", "is_urgent": "Before the rest", "sfx": "Sound",
	"delivery": "Something to bring", "days_until_back": "Again after these days", "expected_level": "Level of the party", "is_visible": "Seen on the map", "visible_count": "Groups around", "map": "Map", "allows_travel": "The player can travel", "allows_flight": "They can fly away", "works_inside": "Also out of a dungeon",
	"travel_condition": "Only when", "can_travel_here": "From far away", "is_secret": "Hidden until visited",
	"line_bet": "Tokens for each line", "count": "How many on each reel", "three": "Three in a line give", "two": "The first two give", "bets": "What can be bet", "max_doubles": "How often it can be doubled",
	"rest": "Healed between two battles", "fee": "Costs", "again_money": "Money", "again_tokens": "Tokens",
	"tokens": "Tokens", "only_one": "Only one of them",
	"look_color": "Colour", "look_body": "Pose", "look_speed": "Speed of its movements", "look_mark": "Over the head", "look_particles": "Particles",
	"team_skill": "Team attack", "team_skills": "Team attacks", "mount": "Horse", "goal": "Who or what is there", "knocks_below": "Knocks over below", "xp_rate": "XP for knocking over", "encounter_rate": "Random battles",
}
## What only makes sense to Godot.
const HIDDEN: PackedStringArray = ["resource_local_to_scene", "resource_path", "resource_name"]
## What has a better place than the form.
const ELSEWHERE: Dictionary[StringName, PackedStringArray] = {&"BattleSettings": ["moments", "expected_level"], &"BattleMoment": ["lines"], &"WorldMap": ["places"],
		&"PrizeCounter": ["stock", "buy_rate", "sell_rate"]}
## Properties that only matter with some values of another one: which one, and its values.
const ONLY_WITH: Dictionary[StringName, Dictionary] = {&"BattleMoment": {
	"hp": ["when", [JRPGMoments.When.HP]], "turns": ["when", [JRPGMoments.When.TURNS]], "skill": ["when", [
			JRPGMoments.When.THERE, JRPGMoments.When.TURNS, JRPGMoments.When.HP, JRPGMoments.When.ALONE]],
}, &"Bond": {"romance_level": ["can_romance", [true]], "romance_description": ["can_romance", [true]]
}, &"EncounterTable": {"visible_count": ["is_visible", [true]], "average_distance": ["is_visible", [false]]}}
## Better words for the values of an enum.
const CHOICES: Dictionary[StringName, Dictionary] = {&"BattleMoment": {"when": JRPGMoments.NAMES},
		&"Arena": {"fighters": {0: "The party", 1: "The monsters that joined"}}}
const ACRONYMS: PackedStringArray = ["Hp", "Mp", "Xp", "Vfx", "Ai", "Id", "Npc"]
## A scene has to be of this class to be used in the property.
const SCENES: Dictionary[String, StringName] = {"visual": &"CharacterVisual3D", "stage": &"BattleStage3D"}
## The scene of these is another one.
const SCENES_OF: Dictionary[StringName, StringName] = {&"Mount": &"MountVisual3D"}
## Classes that only hold a value for another one: the form shows the value and not the class.
const HOLDERS: Dictionary[StringName, String] = {
	&"TraitList": "entries", &"EffectList": "entries", &"Grimoire": "skills", &"WeaponSlot": "item", &"ArmorSlot": "item",
	&"ShieldSlot": "item", &"HeadSlot": "item", &"AccessorySlot": "item",
}
## Labels that only one class has.
const LABELS_OF: Dictionary[StringName, Dictionary] = {&"Arena": {"fighters": "Who fights"}, &"TeamMonster": {"growth": "Stronger with each level"},
		&"Difficulty": {"xp_rate": "XP"}, &"TeamSkill": {"is_strong": "Everybody needs a full charge", "effects": "What they do"},
		&"TeamPart": {"power": "Times stronger", "rank": "Extra wait", "player": "Who"}}
## Parts that are always open in the form, because they are most of what there is to say.
const OPEN_PARTS: Array[StringName] = [&"Target", &"BattlerController", &"Brain", &"EquipmentSlots", &"Inventory"]

static func get_layout(object: Object) -> Array:
	var script := object.get_script() as Script if object else null
	while script:
		if LAYOUTS.has(script.get_global_name()):
			return LAYOUTS[script.get_global_name()]
		script = script.get_base_script()
	return []

static func is_hidden(object: Object, property: String) -> bool:
	var type := JRPGLibrary.get_class_of(object)
	if HIDDEN.has(property) or ELSEWHERE.get(type, PackedStringArray()).has(property):
		return true
	var only: Array = ONLY_WITH.get(type, {}).get(property, [])
	# What is wrong has to be seen, to take it out.
	return only.size() > 0 and not only[1].has(object.get(only[0])) and not object.get(property) is Resource

## The values of an enum as Godot writes them in a hint, or empty to leave the ones of the code.
static func get_choices(object: Object, property: String) -> String:
	var names: Dictionary = CHOICES.get(JRPGLibrary.get_class_of(object), {}).get(property, {})
	return ",".join(names.keys().map(func(value: int): return "%s:%d" % [names[value], value]))

static func get_label(property: String, type: StringName = &"") -> String:
	return LABELS_OF[type][property] if LABELS_OF.has(type) and LABELS_OF[type].has(property) else LABELS.get(property, to_sentence(property.capitalize()))

## A part of a list in words. The battles of an [EncounterTable] say how often each one comes out.
static func get_item_title(items: Array, index: int) -> String:
	var item: Resource = items[index]
	if not JRPGLibrary.is_a(item, &"EncounterEntry"):
		return JRPGLibrary.describe(item)
	var battle := item.get("battle") as Resource
	if battle == null:
		return "(no battle yet)"
	var total: float = items.reduce(func(sum: float, other: Resource):
		return sum + (maxf(other.get("weight"), 0.0) if other and other.get("battle") else 0.0), 0.0)
	var text := "%d%%  %s: %s" % [roundi(100.0 * maxf(item.get("weight"), 0.0) / maxf(total, 0.001)), JRPGCatalog.get_title(battle), JRPGCatalog.get_note(battle)]
	return text + (", if %s" % JRPGLibrary.describe(item.get("condition")) if item.get("condition") else "")

## "Heals Below" is "Heals below", and "Hp Regen" is "HP regen".
static func to_sentence(title: String) -> String:
	var words := title.split(" ", false)
	for i in words.size():
		words[i] = words[i].to_upper() if ACRONYMS.has(words[i]) else words[i] if i == 0 else words[i].to_lower()
	return " ".join(words)

## Whether the class is one of the game, and not of Godot or of another plugin.
static func is_game_class(object: Object) -> bool:
	var script := object.get_script() as Script if object else null
	while script:
		if script.resource_path.begins_with("res://addons/godot_jrpg/"):
			return true
		script = script.get_base_script()
	return false

## "TraitStatusCancel" is "Status cancel" in a list of traits.
static func get_class_title(type: StringName, base: StringName) -> String:
	var title := String(type).trim_prefix(base)
	return to_sentence(JRPGLibrary.humanize(title if title else String(type)))

## The folder of the script, when there are many: "Value traits".
static func get_class_group(type: StringName) -> String:
	var folder := JRPGLibrary.get_script_of(type).resource_path.get_base_dir().get_file()
	return to_sentence(folder.capitalize()) if folder.contains("_") else ""

## The class of what an array has inside, from the hint that Godot gives to its property.
static func get_item_class(hint_string: String) -> StringName:
	return StringName(hint_string.get_slice(":", hint_string.get_slice_count(":") - 1).get_slice(";", 0))

## Whether each one is a file of its own, which many others use, instead of a part of what is being edited.
static func is_file_class(type: StringName) -> bool:
	return not JRPGCatalog.find_tab(type).is_empty() or type in [&"Stuff", &"Battler", &"Player", &"Element", &"Status", &"SFX",
			&"ArmorType", &"ShieldType", &"HeadType", &"AccessoryType", &"VFX", &"PartyOrder"]

## The entry of a property in the list that Godot gives, or an empty dictionary. It works without an object.
static func get_script_property(type: StringName, property: String) -> Dictionary:
	var script := JRPGLibrary.get_script_of(type)
	while script:
		for entry in script.get_script_property_list():
			if entry.name == property:
				return entry
		script = script.get_base_script()
	return {}

## What the script says about a property, right before it. The same text as in the documentation.
static func get_property_about(object: Object, property: String) -> String:
	var script := object.get_script() as Script
	while script:
		var lines: PackedStringArray = []
		for line in FileAccess.get_file_as_string(script.resource_path).split("\n"):
			if line.begins_with("##"):
				lines.append(line.trim_prefix("##").strip_edges())
			elif line.contains("var %s:" % property) or line.contains("var %s " % property):
				return JRPGCatalog.to_plain(" ".join(lines))
			elif not line.begins_with("@") or line.contains("var "):
				lines.clear()
		script = script.get_base_script()
	return ""
