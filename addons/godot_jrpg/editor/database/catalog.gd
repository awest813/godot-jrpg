## What a game is made of, in the order of the Database: the groups, what is in each one, and how it is shown.
@tool
class_name JRPGCatalog extends RefCounted

const ICONS := "res://addons/godot_jrpg/editor/icons/%s.svg"
## [code]type[/code] is the class of the files, [code]folder[/code] where the new ones go inside of the game,
## [code]one[/code] what each one is called and [code]about[/code] what they are for.
const GROUPS: Array[Dictionary] = [
	{title = "Characters", tabs = [
		{title = "Players", one = "player", type = &"Player", folder = "actors", icon = "player",
				about = "Who can be in the party."},
		{title = "Classes", one = "class", type = &"PlayerClass", folder = "actors/classes", icon = "player_class",
				about = "What a character learns and can wear, and how their stats grow."},
		{title = "Skill boards", one = "skill board", type = &"SkillBoard", folder = "actors/boards", icon = "skill_board",
				about = "The hexagons that a character learns with skill points."},
		{title = "Parties", one = "party", type = &"Party", folder = "actors", icon = "party",
				about = "Who starts the game together, and what they carry."},
		{title = "Party orders", one = "order", type = &"PartyOrder", folder = "battle/orders", icon = "party_order",
				about = "What the player can tell the members to do alone, like \"Heal first\"."},
		{title = "Orders of the game", one = "list of orders", type = &"PartyOrderList", folder = "battle/orders", icon = "party_order_list",
				about = "Which orders the player can choose, and in what order."},
		{title = "Bonds", one = "bond", type = &"Bond", folder = "bonds", icon = "bond",
				about = "Friends and sweethearts of the hero: what they like, their scenes and what each heart gives."},
		{title = "Bonds of the game", one = "list of bonds", type = &"BondBook", folder = "bonds", icon = "bond_book",
				about = "Whose friends they are, and how many points a gift or a battle gives."},
		{title = "Horses", one = "horse", type = &"Mount", folder = "field", icon = "mount",
				about = "What the party can ride on the maps, and how fast it is. The command \"Give a horse\" gives it."},
	]},
	{title = "Battle", tabs = [
		{title = "Enemies", one = "enemy", type = &"Enemy", folder = "actors/enemies", icon = "enemy",
				about = "Who the party fights, how they think and what they leave."},
		{title = "Battles", one = "battle", type = &"BattleSettings", folder = "battle", icon = "battle",
				about = "Which enemies are together, where they stand and what happens in the middle."},
		{title = "Random battles", one = "list of battles", type = &"EncounterTable", folder = "battle", icon = "encounter_table",
				about = "The battles that can start while the player walks."},
		{title = "Monster book", one = "monster book", type = &"MonsterBook", folder = "battle", icon = "monster_book",
				about = "The enemies that the player can read about, by number. Its pages fill themselves as they fight."},
		{title = "Monsters that join", one = "monster that joins", type = &"TeamMonster", folder = "monsters", icon = "team_monster",
				about = "Who the player can recruit for the arenas of monsters. Each one is an enemy with a name of its own."},
		{title = "Difficulties", one = "difficulty", type = &"Difficulty", folder = "battle/difficulty", icon = "difficulty",
				about = "How strong the enemies are in an easy or a hard game."},
		{title = "Difficulties of the game", one = "list of difficulties", type = &"DifficultyList", folder = "battle/difficulty", icon = "difficulty_list",
				about = "What the player can choose when a game starts."},
		{title = "Team attacks", one = "team attack", type = &"TeamSkill", folder = "skills/team", icon = "team_skill",
				about = "What two or more members of the party do together, or two or more monsters of the player. A bond can teach it, and a monster that joins knows its own."},
		{title = "Skills", one = "skill", type = &"Skill", folder = "skills", icon = "skill",
				about = "Attacks, spells and healing for players and enemies."},
		{title = "Status", one = "status", type = &"Status", folder = "status", icon = "status",
				about = "Poison, sleep, haste... and what each one does."},
		{title = "Elements", one = "element", type = &"Element", folder = "elements", icon = "element",
				about = "Fire, ice... The traits say who is weak to each one."},
	]},
	{title = "Things", tabs = [
		{title = "Meals", one = "meal", type = &"Dish", folder = "items", icon = "dish",
				about = "What the party eats together over a fire. It helps everybody for some battles."},
		{title = "Fish", one = "fish", type = &"Fish", folder = "items", icon = "fish",
				about = "What bites, how long it is and how hard it pulls. The fishing places of the maps say where."},
		{title = "Fish book", one = "fish book", type = &"FishBook", folder = "items", icon = "fish_book",
				about = "The fish that the player can look for, by number. Its pages fill as they catch them."},
		{title = "Items", one = "item", type = &"Item", folder = "items", icon = "item",
				about = "What the party uses, mixes or keeps."},
		{title = "Equipment", one = "equipment", type = &"ItemEquippable", folder = "items", icon = "equipment",
				about = "Weapons, armors, shields, hats and accessories."},
		{title = "Weapon types", one = "weapon type", type = &"WeaponType", folder = "items/types", icon = "weapon_type",
				about = "Swords, axes... The classes say who can use each one."},
		{title = "Recipes", one = "recipe", type = &"Recipe", folder = "recipes", icon = "recipe",
				about = "What comes out of a cauldron, a forge or a pan."},
		{title = "Ingredient kinds", one = "kind of ingredient", type = &"IngredientKind", folder = "items/kinds", icon = "ingredient",
				about = "For the recipes that take any herb, any ore..."},
		{title = "Prize counters", one = "prize counter", type = &"PrizeCounter", folder = "shops", icon = "prize_counter",
				about = "What the tokens of the games are good for."},
		{title = "Shops", one = "shop", type = &"Shop", folder = "shops", icon = "shop",
				about = "What a shopkeeper sells and for how much.", is_exact = true},
		{title = "Games", one = "game", type = &"HallGame", folder = "games", icon = "game",
				about = "Slot machines and poker tables, to play for tokens."},
		{title = "Arenas", one = "arena", type = &"Arena", folder = "arena", icon = "arena",
				about = "Battles in a row, for a rank and its prize."},
	]},
	{title = "Story", tabs = [
		{title = "Maps", one = "map", type = &"Map3D", is_scene = true, folder = "maps", icon = "map",
				about = "The places of the game. They are edited in the 3D screen."},
		{title = "World map", one = "world map", type = &"WorldMap", folder = "maps", icon = "world_map",
				about = "What the player opens to see where they are and to travel."},
		{title = "Quests", one = "quest", type = &"Quest", folder = "quests", icon = "quest",
				about = "What people ask for, in steps, and the reward."},
		{title = "Notice boards", one = "notice board", type = &"QuestBoard", folder = "quests", icon = "quest_board",
				about = "Requests that hang in a town. Each paper is a quest."},
		{title = "Speakers", one = "list of speakers", type = &"SpeakerCast", folder = "dialogues", icon = "speaker_cast",
				about = "The faces, colours and voices of who talks."},
		{title = "Party talks", one = "list of talks", type = &"PartyTalkList", folder = "dialogues", icon = "party_talk",
				about = "What the party says when the player wants to chat."},
		{title = "Shared events", one = "shared event", type = &"CommandList", folder = "events", icon = "event",
				about = "Commands that many places of the game use."},
	]},
	{title = "Sound", tabs = [
		{title = "Music", one = "music", type = &"Music", folder = "audio/music", icon = "music",
				about = "Songs and short tunes."},
		{title = "Sounds", one = "sound", type = &"SFX", folder = "audio/sounds", icon = "sound",
				about = "Steps, blows, doors..."},
		{title = "Sounds of the game", one = "list of sounds", type = &"SystemSounds", folder = "audio", icon = "system_sounds",
				about = "Which sound the menus, the maps and the battles use."},
	]},
]
## The icons for the groups of the commands. See [Command].
const COMMAND_ICONS: Dictionary[String, String] = {
	"Talk": "speaker_cast", "Flow": "flow", "Camera": "camera", "Party": "party", "Map": "map", "Story": "quest",
	"Screen and sound": "music", "Characters": "walk", "Battle": "battle",
}

## And for the events of a map. The nearest class counts.
const EVENT_ICONS: Dictionary[StringName, String] = {
	&"NPC3D": "player", &"Encounter3D": "enemy", &"MapExit3D": "map", &"Chest3D": "item", &"GatherPoint3D": "ingredient",
	&"EncounterZone3D": "encounter_table", &"MapEvent3D": "event",
}

static func get_event_icon(node: Object) -> Texture2D:
	for type in EVENT_ICONS:
		if JRPGLibrary.is_a(node, type):
			return load_icon(EVENT_ICONS[type])
	return load_icon("event")

static func get_tabs() -> Array[Dictionary]:
	var tabs: Array[Dictionary] = []
	for group in GROUPS:
		tabs.append_array(group.tabs)
	return tabs

## Where things of this class are, or an empty dictionary.
static func find_tab(type: StringName) -> Dictionary:
	for tab in get_tabs():
		if JRPGLibrary.is_subclass(type, tab.type):
			return tab
	return {}

static func load_icon(name: String) -> Texture2D:
	var path := ICONS % name
	return load(path) if ResourceLoader.exists(path) else null

## Its own picture, or the one of what it is.
static func get_icon(object: Object) -> Texture2D:
	var icon := JRPGLibrary.get_icon(object)
	return icon if icon else get_type_icon(JRPGLibrary.get_class_of(object))

static func get_type_icon(type: StringName) -> Texture2D:
	var tab := find_tab(type)
	return load_icon(tab.icon) if tab else null

static func get_command_icon(command: Object) -> Texture2D:
	var menu: String = JRPGLibrary.get_constant(command.get_script(), "EDITOR_MENU", "") if command else ""
	return load_icon(COMMAND_ICONS.get(menu.get_slice("/", 0), "event"))

## What tells it apart from the others in a list, in very few words.
static func get_note(resource: Resource) -> String:
	match find_tab(JRPGLibrary.get_class_of(resource)).get("type", &""):
		&"Enemy":
			return "%d HP" % get_stat(resource, "hp")
		&"TeamMonster":
			return JRPGLibrary.get_title(resource.get("enemy")) if resource.get("enemy") else ""
		&"Player":
			return "level %d" % resource.get("level")
		&"PlayerClass":
			return count(resource.get("levels"), "level")
		&"SkillBoard":
			return count(resource.get("panels"), "panel")
		&"Party":
			return count(resource.get("players"), "member")
		&"BattleSettings":
			return count_equal(resource.get("enemies").map(func(entry: Resource):
				return JRPGLibrary.get_title(entry.get("enemy")) if entry and entry.get("enemy") else "?"))
		&"MonsterBook":
			return count(resource.get("enemies"), "monster")
		&"Fish":
			return "%d-%d cm" % [resource.get("shortest"), resource.get("longest")]
		&"FishBook":
			return "%d fish" % (resource.get("fish") as Array).size()
		&"Dish":
			return "%d battles" % resource.get("lasts")
		&"Bond":
			return count(resource.get("levels"), "level")
		&"BondBook":
			return count(resource.get("bonds"), "bond")
		&"DifficultyList":
			return count(resource.get("difficulties"), "difficulty").replace("difficultys", "difficulties")
		&"EncounterTable":
			return count(resource.get("entries"), "battle")
		&"TeamSkill":
			return count(resource.get("partners"), "partner")
		&"Skill":
			return "strong" if resource.get("is_strong") else "%d MP" % resource.get("mp_cost") if resource.get("mp_cost") else ""
		&"Item", &"ItemEquippable":
			return "key" if resource.get("is_key") else str(resource.get("price")) if resource.get("price") else ""
		&"Recipe":
			return count(resource.get("parts"), "part")
		&"Shop":
			return count(resource.get("stock"), "thing")
		&"PrizeCounter":
			return count(resource.get("prizes"), "prize")
		&"Arena":
			return count(resource.get("ranks"), "rank")
		&"HallGame":
			return count(resource.get("symbols"), "symbol") if resource.get("symbols") is Array else count(Array(resource.get("bets")), "bet")
		&"WorldMap":
			return count(resource.get("places"), "place")
		&"Quest":
			return "main story" if resource.get("is_main") else count(resource.get("steps"), "step")
		&"QuestBoard":
			return count(resource.get("requests"), "request")
		&"SpeakerCast":
			return count(resource.get("speakers"), "speaker")
		&"PartyTalkList":
			return count(resource.get("talks"), "talk")
		&"CommandList":
			return count(resource.get("commands"), "command")
	return ""

## "Skeleton ×2, Thief", in the order in which they come.
static func count_equal(names: Array) -> String:
	var found: Array = []
	for text: String in names:
		if not found.has(text):
			found.append(text)
	return ", ".join(found.map(func(text: String): return text if names.count(text) == 1 else "%s ×%d" % [text, names.count(text)]))

## A battle has no name, so it takes the one of its file: "road_1" is "Road 1".
static func get_title(resource: Resource) -> String:
	if JRPGLibrary.get_title_property(resource) and resource.get(JRPGLibrary.get_title_property(resource)):
		return JRPGLibrary.get_title(resource)
	return resource.resource_path.get_file().get_basename().capitalize()

static func get_stat(battler: Resource, stat: String) -> int:
	var stats := battler.get("stats") as Resource
	var found := stats.get(stat) as Resource if stats else null
	return found.get("base_value") if found else 0

static func count(list: Variant, word: String) -> String:
	var size: int = list.size() if list is Array else 0
	return "%d %s%s" % [size, word, "" if size == 1 else "s"]

## The first paragraph of the documentation of a script, to explain a class to who chooses it.
static func get_about(script: Script) -> String:
	var lines: PackedStringArray = []
	for line in FileAccess.get_file_as_string(script.resource_path).split("\n") if script else PackedStringArray():
		if line.begins_with("##") and line.trim_prefix("##").strip_edges():
			lines.append(line.trim_prefix("##").strip_edges())
		elif lines or line.strip_edges() and not line.begins_with("@") and not line.begins_with("##"):
			break
	return to_plain(" ".join(lines))

## Documentation without its marks: [code][member Skill.rank][/code] is only "Skill.rank".
static func to_plain(text: String) -> String:
	text = text.replace("[br]", "\n")
	text = RegEx.create_from_string("\\[/?(?:code|b|i|url)[^\\]]*\\]").sub(text, "", true)
	return RegEx.create_from_string("\\[(?:\\w+ )?([\\w./]+)\\]").sub(text, "$1", true)
