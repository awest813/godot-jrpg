## The content of a save file.
##
## It stores only what changed during the game, as plain values and the UIDs of the project's
## resources. It never stores the resources themselves: a saved reference points back to the original
## file, without the player's progress.
class_name SaveState extends Resource

## Increase this when the format changes, and add a step to [method migrate].
const CURRENT_VERSION := 21

const PARTY_KEYS := ["money", "items", "equippables", "players", "reserve", "away", "recipes", "mount", "meal", "works", "team_skills", "tokens"]
const PLAYER_KEYS := ["id", "name", "level", "xp", "hp", "mp", "charge", "growth", "modifiers", "equip", "status", "skills", "grimoire",
	"class", "second_class", "classes", "class_points", "panels", "skill_points", "order"]

## The version of the format. Files made before versions existed have 0, and no party data.
@export var version: int = 0
@export var party_data: Dictionary
@export var switch_data: Dictionary[String, bool]
@export var variable_data: Dictionary[String, int]
## The state, the step, the count and the last day of each quest, by identifier.
@export var quest_data: Dictionary
## What the player knows about each enemy, by identifier.
@export var monster_data: Dictionary
## How near the hero is to everybody, by the identifier of each bond.
@export var bond_data: Dictionary
## How many the player caught of each fish and the longest one, by identifier.
@export var fish_data: Dictionary
## The victories of each monster that joined, by identifier, and the ones that fight.
@export var team_data: Dictionary = {"members": {}, "fighters": []}
@export var current_scene_path: String
## What the player reads. Older files don't have it.
@export var place: String
@export var player_position: Vector3
## Where the player looks, in radians.
@export var player_rotation: float
@export var steps_walked: int = 0
## The hour of the game, from 0 to 24, or -1 for the one of a new game.
@export var time: float = -1.0
@export var day: int = 1
## In seconds.
@export var time_played: int = 0
## A value of [enum GameManager.Languages].
@export var language: int = 0
## The identifier of the [Difficulty]. Empty is the normal one.
@export var difficulty_id: String = ""

## Reads a save file, or returns null if it isn't one or isn't safe. Saves can come from other people,
## so never use a plain load() for them. The cache is skipped because it would return the old content
## of a file that was saved again.
static func read(path: String) -> SaveState:
	var save := SafeResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as SaveState
	if save:
		save.migrate()
	return save

func get_place() -> String:
	return place if place else current_scene_path.get_file().get_basename().capitalize()

## Whether this version of the game can load the save.
func is_compatible() -> bool:
	return version == CURRENT_VERSION \
			and party_data.has_all(PARTY_KEYS) \
			and party_data.players.size() > 0 \
			and party_data.players.all(func(data: Dictionary): return data.has_all(PLAYER_KEYS)) \
			and is_project_path(current_scene_path) \
			and ResourceLoader.exists(current_scene_path, "PackedScene")

# --- Old versions ---
## Changes a save made by an older version of the game into the current format, one version at a time.
func migrate() -> void:
	if version == 1:
		migrate_1_to_2()
	if version == 2:
		migrate_2_to_3()
	if version == 3:
		migrate_3_to_4()
	if version == 4:
		migrate_4_to_5()
	if version == 5:
		# Version 6 has quests, and there were none before.
		version = 6
	if version == 6:
		# Version 7 has recipes. The ones of the start are always known.
		party_data["recipes"] = []
		version = 7
	if version == 7:
		# Version 8 has the charge of the strong moves.
		for list: String in ["players", "reserve", "away"]:
			for player: Dictionary in party_data.get(list, []):
				player["charge"] = 0
		version = 8
	if version == 8:
		# Version 9 has the steps that a status has left. Without them, it starts again.
		version = 9
	if version == 9:
		# Version 10 has the time of the day.
		version = 10
	if version == 10:
		# Version 11 has the skill boards. The points of the levels are there to spend.
		for list: String in ["players", "reserve", "away"]:
			for player: Dictionary in party_data.get(list, []):
				player.merge({"panels": [], "skill_points": 0})
		version = 11
	if version == 11:
		# Version 12 has the orders of the party. The player chose every action.
		for list: String in ["players", "reserve", "away"]:
			for player: Dictionary in party_data.get(list, []):
				player["order"] = ""
		version = 12
	if version == 12:
		# Version 13 has the mount.
		party_data["mount"] = ""
		version = 13
	if version == 13:
		# Version 14 has the book of the monsters. It is empty until the next battle.
		version = 14
	if version == 14:
		# Version 15 has what was stolen from each enemy.
		for page: Dictionary in monster_data.values():
			page["stolen"] = []
		version = 15
	if version == 15:
		# Version 16 has the bonds, and how hard the game is.
		version = 16
	if version == 16:
		# Version 17 has the last meal, the fish and the outings.
		party_data["meal"] = ["", 0, 0]
		party_data["works"] = 0
		for entry: Dictionary in bond_data.values():
			entry.merge({"outing_day": 0, "outings": {}})
		version = 17
	if version == 17:
		# Version 18 has what the party does together. The bonds teach theirs again.
		party_data["team_skills"] = []
		version = 18
	if version == 18:
		# Version 19 has the day when each quest was done.
		for entry: Array in quest_data.values():
			entry.append(0)
		version = 19
	if version == 19:
		# Version 20 has the tokens of the games.
		party_data["tokens"] = 0
		version = 20
	if version == 20:
		# Version 21 has the monsters that joined. Nobody did.
		team_data = {"members": {}, "fighters": []}
		version = 21

## Version 2 counts the turns a status has left, instead of the ones that passed.
func migrate_1_to_2() -> void:
	for player: Dictionary in party_data.get("players", []):
		for entry: Array in player.get("status", []):
			var status := load_id(entry[0]) as Status
			var longest := status.get_longest_duration() if status else -1
			entry[1] = maxi(longest - entry[1], 1) if longest > 0 else -1
	version = 2

## Version 3 has 3D maps. A position in a 2D map means nothing in them.
func migrate_2_to_3() -> void:
	player_position = Vector3.ZERO
	version = 3

## Version 4 has members who don't fight.
func migrate_3_to_4() -> void:
	party_data["reserve"] = []
	party_data["away"] = []
	version = 4

## Version 5 has classes that change. An empty one is the one of the character's file.
func migrate_4_to_5() -> void:
	for list: String in ["players", "reserve", "away"]:
		for player: Dictionary in party_data.get(list, []):
			player.merge({"class": "", "second_class": "", "classes": [], "class_points": {}})
	version = 5

# --- Party ---
func store_party(party: Party) -> void:
	version = CURRENT_VERSION
	party_data = {
		"money": party.money,
		"tokens": party.tokens,
		"items": store_amounts(party.inventory.items),
		"equippables": store_amounts(party.inventory.equippables),
		"players": party.players.map(store_player),
		"reserve": party.reserve.map(store_player),
		"away": party.away.map(store_player),
		"recipes": party.recipes.map(get_id),
		"mount": get_id(party.mount) if party.mount else "",
		"meal": [get_id(party.meal), party.meal_battles, party.meal_day],
		"works": party.works,
		"team_skills": party.team_skills.map(get_id),
	}

## Rebuilds the party, or returns null if none of its players exist anymore. The [param bonds] give traits
## to it. [param starting_party] is used only to find players that are not saved in their own file.
func restore_party(starting_party: Party, bonds: BondLog = null) -> Party:
	var party := Party.new()
	party.money = party_data.money
	party.tokens = party_data.tokens
	party.inventory = Inventory.new()
	restore_amounts(party_data.items, party.inventory)
	restore_amounts(party_data.equippables, party.inventory)
	party.max_active = starting_party.max_active
	party.meal = load_id(party_data.meal[0]) as Dish
	party.meal_battles = party_data.meal[1] if party.meal else 0
	party.meal_day = party_data.meal[2]
	party.works = party_data.works
	var added := party.get_meal_traits()
	party.players = restore_players(party_data.players, starting_party, bonds, added)
	party.reserve = restore_players(party_data.reserve, starting_party, bonds, added)
	party.away = restore_players(party_data.away, starting_party, bonds, added)
	party.recipes = starting_party.recipes.duplicate()
	for id: String in party_data.recipes:
		var recipe := load_id(id) as Recipe
		if recipe:
			party.learn_recipe(recipe)
	party.team_skills = starting_party.team_skills.duplicate()
	for id: String in party_data.team_skills:
		party.learn_team_skill(load_id(id) as TeamSkill)
	party.mount = load_id(party_data.mount) as Mount if party_data.mount else null
	if party.players.is_empty() and party.reserve:
		party.players.append(party.reserve.pop_front())
	return party if party.players else null

func restore_players(list: Array, starting_party: Party, bonds: BondLog = null, added: Array[TraitList] = []) -> Array[Player]:
	var players: Array[Player] = []
	for data: Dictionary in list:
		var player := restore_player(data, starting_party, bonds, added)
		if player:
			players.append(player)
	return players

func store_player(player: Player) -> Dictionary:
	var growth := {}
	var modifiers := {}
	player.stats.initialize_stat_map()
	for stat_name: StringName in player.stats.stat_map:
		var stat: Stat = player.stats.stat_map[stat_name]
		if stat:
			growth[String(stat_name)] = stat.level_growth_value
			modifiers[String(stat_name)] = stat.modifiers.map(func(mod: StatModifier):
				return [String(mod.id), mod.value_multiply, mod.value_add, mod.duration])

	var equip := {}
	for slot_name in EquipmentSlots.SLOT_NAMES:
		equip[slot_name] = get_id(player.equip.get(slot_name).item)

	return {
		"id": path_to_id(player.definition_path),
		"name": player.name,
		"level": player.level,
		"xp": player.xp,
		"hp": player.current_hp,
		"mp": player.current_mp,
		"charge": player.charge,
		"growth": growth,
		"modifiers": modifiers,
		"equip": equip,
		"status": player.status.map(func(s: Status): return [get_id(s), s.turns_left, s.steps_left]),
		"skills": player.skills.map(get_id),
		"grimoire": player.grimoire.skills.map(get_id) if player.grimoire else [],
		"class": get_id(player.player_class),
		"second_class": get_id(player.second_class),
		"classes": player.classes.map(get_id),
		"class_points": store_amounts(player.class_points),
		"panels": Array(player.learned_panels, TYPE_NIL, "", null),
		"skill_points": player.bonus_skill_points,
		"order": get_id(player.order),
	}

func restore_player(data: Dictionary, starting_party: Party, bonds: BondLog = null, added: Array[TraitList] = []) -> Player:
	var definition := load_id(data.id) as Player
	if definition == null:
		for candidate in starting_party.get_members():
			if candidate.name == data.name:
				definition = candidate
	if definition == null:
		push_error("[SaveState] The player %s does not exist anymore." % data.name)
		return null

	var player := definition.create_runtime_copy() as Player
	player.name = data.name
	player.level = data.level
	player.xp = data.xp
	for stat_name: String in data.growth:
		var stat := player.stats.get_stat_by_name(stat_name)
		stat.level_growth_value = data.growth[stat_name]
		for mod: Array in data.modifiers[stat_name]:
			stat.add_modifier(StatModifier.new(StringName(mod[0]), mod[1], mod[2], mod[3]))
	restore_classes(data, player)
	# A panel that is not in the board anymore gives its points back.
	player.learned_panels.assign(data.panels.filter(func(id: int): return player.skill_board and player.skill_board.get_panel(id)))
	player.bonus_skill_points = data.skill_points
	player.order = load_id(data.order) as PartyOrder
	for slot_name: String in data.equip:
		player.equip.get(slot_name).item = load_id(data.equip[slot_name])

	player.status.clear()
	for entry: Array in data.status:
		var status := load_id(entry[0]) as Status
		if status:
			status = status.create_runtime_copy()
			status.turns_left = entry[1]
			if entry.size() > 2:
				status.steps_left = entry[2]
			player.status.append(status)
	player.skills.assign(data.skills.map(load_id).filter(func(skill): return skill != null))
	if player.grimoire:
		player.grimoire.skills.assign(data.grimoire.map(load_id).filter(func(skill): return skill != null))

	# HP and MP go last, because their limits depend on everything above.
	if bonds:
		player.added_traits = bonds.get_traits(player)
	player.added_traits.append_array(added)
	player.refresh_traits()
	player.current_hp = data.hp
	player.current_mp = data.mp
	player.charge = data.charge
	return player

func restore_classes(data: Dictionary, player: Player) -> void:
	var saved_class := load_id(data["class"]) as PlayerClass
	if saved_class:
		player.player_class = saved_class
	player.second_class = load_id(data.second_class) as PlayerClass
	for id: String in data.classes:
		var player_class := load_id(id) as PlayerClass
		if player_class and not player.classes.has(player_class):
			player.classes.append(player_class)
	for id: String in data.class_points:
		var player_class := load_id(id) as PlayerClass
		if player_class:
			player.class_points[player_class] = data.class_points[id]

# --- Inventory ---
func store_amounts(amounts: Dictionary) -> Dictionary:
	var data := {}
	for resource: Resource in amounts:
		var id := get_id(resource)
		if id != "":
			data[id] = amounts[resource]
	return data

func restore_amounts(data: Dictionary, inventory: Inventory) -> void:
	for id: String in data:
		var stuff := load_id(id) as Stuff
		if stuff:
			inventory.add_item(stuff, data[id])

# --- Switches ---
func store_switches(switches: Dictionary[String, Switch]) -> void:
	switch_data = {}
	for switch_name in switches:
		switch_data[switch_name] = switches[switch_name].value

func restore_switches(starting_switches: Dictionary[String, Switch]) -> Dictionary[String, Switch]:
	var switches: Dictionary[String, Switch] = {}
	for switch_name in starting_switches:
		switches[switch_name] = starting_switches[switch_name].duplicate()
	for switch_name in switch_data:
		if not switches.has(switch_name):
			switches[switch_name] = Switch.new()
		switches[switch_name].value = switch_data[switch_name]
	return switches

# --- Bonds ---
func store_bonds(bonds: BondLog) -> void:
	bond_data = {}
	for path in bonds.entries:
		var entry := bonds.entries[path]
		var tastes := store_paths(entry.tastes)
		bond_data[path_to_id(path)] = {
			"points": entry.points, "level": entry.level, "is_sweetheart": entry.is_sweetheart,
			"gift_day": entry.gift_day, "gifts": entry.gifts, "tastes": tastes,
			"outing_day": entry.outing_day, "outings": store_paths(entry.outings),
		}

func restore_bonds(book: BondBook) -> BondLog:
	var bonds := BondLog.new(book)
	for id: String in bond_data:
		var bond := load_id(id) as Bond
		if bond == null:
			continue
		var data: Dictionary = bond_data[id]
		var entry := bonds.meet(bond)
		entry.points = data.points
		# The game may have fewer levels now.
		entry.level = mini(data.level, bond.levels.size())
		entry.is_sweetheart = data.is_sweetheart
		entry.gift_day = data.gift_day
		entry.gifts = data.gifts
		entry.outing_day = data.outing_day
		entry.tastes.assign(restore_path_values(data.tastes))
		entry.outings.assign(restore_path_values(data.outings))
	return bonds

## The keys are paths of files.
func store_paths(values: Dictionary) -> Dictionary:
	var data := {}
	for path: String in values:
		data[path_to_id(path)] = values[path]
	return data

func restore_path_values(data: Dictionary) -> Dictionary:
	var values := {}
	for id: String in data:
		for path: String in restore_paths([id]):
			values[path] = data[id]
	return values

# --- Fish ---
func store_fish(fish: FishLog) -> void:
	fish_data = {}
	for path in fish.entries:
		var entry := fish.entries[path]
		fish_data[path_to_id(path)] = [entry.caught, entry.longest]

func restore_fish() -> FishLog:
	var fish := FishLog.new()
	for id: String in fish_data:
		var kind := load_id(id) as Fish
		if kind:
			fish.add(kind, fish_data[id][1], fish_data[id][0])
	return fish

# --- Monsters that joined ---
func store_monster_team(team: MonsterTeam) -> void:
	team_data = {"members": {}, "fighters": team.fighters.map(get_id)}
	for monster in team.members:
		team_data.members[get_id(monster)] = team.members[monster]

func restore_monster_team() -> MonsterTeam:
	var team := MonsterTeam.new()
	for id: String in team_data.get("members", {}):
		var monster := load_id(id) as TeamMonster
		if monster:
			team.members[monster] = team_data.members[id]
	for id: String in team_data.get("fighters", []):
		var monster := load_id(id) as TeamMonster
		if monster in team.members and not team.is_full():
			team.fighters.append(monster)
	return team

# --- Quests ---
func store_quests(quests: QuestLog) -> void:
	quest_data = {}
	for quest in quests.entries:
		var id := get_id(quest)
		if id:
			var entry := quests.entries[quest]
			quest_data[id] = [entry.state, entry.step, entry.defeated, entry.day]

func restore_quests() -> QuestLog:
	var quests := QuestLog.new()
	for id: String in quest_data:
		var quest := load_id(id) as Quest
		if quest:
			var entry := QuestLog.Entry.new()
			entry.state = quest_data[id][0]
			# The game may have fewer steps now.
			entry.step = clampi(quest_data[id][1], 0, maxi(quest.steps.size() - 1, 0))
			entry.defeated = quest_data[id][2]
			entry.day = quest_data[id][3]
			quests.entries[quest] = entry
	return quests

# --- Monsters ---
func store_monsters(monsters: MonsterLog) -> void:
	monster_data = {}
	for path in monsters.entries:
		var entry := monsters.entries[path]
		var affinities := {}
		for element in entry.affinities:
			affinities[path_to_id(element)] = entry.affinities[element]
		monster_data[path_to_id(path)] = {
			"beaten": entry.beaten,
			"places": entry.places.duplicate(),
			"affinities": affinities,
			"immunities": entry.immunities.map(path_to_id),
			"found": entry.found.map(path_to_id),
			"stolen": entry.stolen.map(path_to_id),
			"is_read": entry.is_read,
		}

## What doesn't exist anymore is forgotten.
func restore_monsters() -> MonsterLog:
	var monsters := MonsterLog.new()
	for id: String in monster_data:
		var data: Dictionary = monster_data[id]
		var enemy := load_id(id) as Enemy
		if enemy == null:
			continue
		var entry := monsters.meet(enemy)
		entry.beaten = data.beaten
		entry.places.assign(data.places)
		entry.is_read = data.is_read
		for element_id: String in data.affinities:
			var element := load_id(element_id)
			if element:
				entry.affinities[element.resource_path] = data.affinities[element_id]
		entry.immunities.assign(restore_paths(data.immunities))
		entry.found.assign(restore_paths(data.found))
		entry.stolen.assign(restore_paths(data.stolen))
	return monsters

func restore_paths(ids: Array) -> Array:
	return ids.map(load_id).filter(func(resource: Resource): return resource != null).map(MonsterLog.get_file)

# --- Identifiers ---
## Returns the identifier written in the file for one of the project's resources, or an empty text when
## there is no resource. It is the UID of the resource's file, which survives moving or renaming it. A
## resource embedded in another file gets "::" and its id inside that file, and a better one of something to wear gets
## "#" and its number.
func get_id(resource: Resource) -> String:
	if resource == null:
		return ""
	var path := resource.resource_path
	if resource is Status and resource.definition_path != "":
		path = resource.definition_path
	if resource is ItemEquippable and resource.plus > 0:
		return "%s#%d" % [get_id(resource.base), resource.plus]
	if path == "":
		push_error("[SaveState] %s can't be saved, because it is not part of any file." % resource)
		return ""
	return path_to_id(path)

func path_to_id(path: String) -> String:
	var parts := path.split("::")
	parts[0] = ResourceUID.path_to_uid(parts[0])
	return "::".join(parts)

## Whether the path is inside the project. A save must not load anything else, because a resource from
## outside can contain a script.
func is_project_path(path: String) -> bool:
	return (path.begins_with("res://") or path.begins_with("uid://")) and not path.contains("..")

## Without the errors of the engine for something that the game doesn't have anymore.
static func has_file(id: String) -> bool:
	return ResourceUID.has_id(ResourceUID.text_to_id(id)) if id.begins_with("uid://") else ResourceLoader.exists(id)

func load_id(id: String) -> Resource:
	if id == "":
		return null
	if id.contains("#"):
		var item := load_id(id.get_slice("#", 0)) as ItemEquippable
		return item.get_improved(id.get_slice("#", 1).to_int()) if item else null
	var parts := id.split("::")
	# An embedded resource is only available while the file around it is loaded.
	var file: Resource = load(parts[0]) if is_project_path(parts[0]) and has_file(parts[0]) else null
	var resource := file
	if file and parts.size() > 1:
		var path := "%s::%s" % [file.resource_path, parts[1]]
		resource = load(path) if ResourceLoader.has_cached(path) else null
	if resource == null:
		push_error("[SaveState] The resource %s does not exist anymore." % id)
	return resource

# --- Files ---
func write_save(path: String) -> void:
	var directory_path := path.get_base_dir()
	if not DirAccess.dir_exists_absolute(directory_path):
		DirAccess.make_dir_recursive_absolute(directory_path)
	
	print(path)
	var error := ResourceSaver.save(self, path)
	if error != OK:
		push_error("[SaveState] Can't write %s: %s" % [path, error_string(error)])

func get_next_save_path() -> String:
	var dir_path := "user://saves/"
	var base_name := "save_game_"
	var extension := ".tres"
	
	if not DirAccess.dir_exists_absolute(dir_path):
		DirAccess.make_dir_recursive_absolute(dir_path)
	
	var dir := DirAccess.open(dir_path)
	var last_index := 0
	
	if dir:
		dir.list_dir_begin()
		var file_name = dir.get_next()
		
		var regex = RegEx.new()
		regex.compile(base_name + "(\\d+)" + extension)
		
		while file_name != "":
			var result = regex.search(file_name)
			if result:
				var current_index = result.get_string(1).to_int()
				if current_index > last_index:
					last_index = current_index
			file_name = dir.get_next()
		dir.list_dir_end()
	
	var new_index = last_index + 1
	var formatted_index = str(new_index).pad_zeros(3)
	
	return dir_path + base_name + formatted_index + extension

static func get_all_saves() -> Array[Dictionary]:
	var saves: Array[Dictionary] = []
	var path := "user://saves/"
	
	if not DirAccess.dir_exists_absolute(path):
		return saves

	var dir = DirAccess.open(path)
	if dir:
		dir.list_dir_begin()
		var file_name = dir.get_next()
		
		while file_name != "":
			if not dir.current_is_dir() and file_name.ends_with(".tres"):
				var full_path = path + file_name
				
				var unix_time = FileAccess.get_modified_time(full_path)
				var date_dict = Time.get_datetime_dict_from_unix_time(unix_time + (Time.get_time_zone_from_system().bias * 60))
				
				saves.append({
					"name": file_name,
					"path": full_path,
					"time": date_dict,
					"unix_time": unix_time
				})
			file_name = dir.get_next()
		dir.list_dir_end()
	
	saves.sort_custom(func(a, b): return a.unix_time > b.unix_time)
	
	return saves
