## Looks for mistakes in the game data that Godot doesn't complain about: an exit to nowhere, a battle
## without enemies, a switch with a typo.
##
## Like [JRPGLibrary], it only reads properties, so it works in the editor and in the tests.
##
## A script can say which of its properties can't be empty:
## [code]const EDITOR_REQUIRED: PackedStringArray = ["settings"][/code]
@tool
class_name JRPGValidator extends RefCounted

enum Severity {ERROR, WARNING}

const TITLE_SCENE := "res://addons/godot_jrpg/nodes/ui/title_menu/title_menu.tscn"
## The one of a game that didn't choose any.
const DEMO_BOOK := "res://addons/godot_jrpg/demo/battle/monster_book.tres"

## Each one has the severity, a text, the file, and the path of the node inside a map.
var problems: Array[Dictionary] = []
## Where each switch and variable is read, and which ones something changes.
var read_names: Dictionary[String, Dictionary] = {}
var written_names: Dictionary[String, bool] = {}
## The places to arrive in each map, and the exits: path of the target and where the exit is.
var spawns: Dictionary[String, PackedStringArray] = {}
var visuals: Dictionary[String, bool] = {}
## The names of the nodes of the map being checked. Empty outside of a map.
var map_names: Dictionary[String, bool] = {}
## What the events do to each quest: the values of [enum CommandQuest.Action].
var quests: Dictionary[String, Dictionary] = {}
## The quests that hang on a [QuestBoard].
var on_boards: Array[String] = []
## Whether the party starts with each recipe or an event teaches it.
var recipes: Dictionary[String, bool] = {}
## The same for what the party does together. A bond can also teach it.
var team_skills: Dictionary[String, bool] = {}
## What the bonds say about gifts. They are looked for once.
var gifts: Array[Resource] = []
var has_gifts: bool = false
## Not known yet while it is negative. See [method get_best_thievery].
var best_thievery: int = -1
## Where the check is now.
var path: String = ""
var place: String = ""

func check_project() -> Array[Dictionary]:
	check_files()
	for type: StringName in [&"Quest", &"QuestBoard", &"Recipe", &"BattleSettings", &"Battler", &"Status", &"Skill", &"Stuff", &"PlayerClass", &"SkillBoard", &"Party", &"Shop", &"HallGame", &"Arena", &"TeamMonster", &"CommandList", &"SpeakerCast", &"PartyTalkList", &"EncounterTable", &"Music", &"SFX", &"WorldMap", &"MonsterBook", &"FishBook", &"Bond", &"BondBook", &"Difficulty", &"DifficultyList"]:
		for file in JRPGLibrary.find_resources(type):
			# What is broken was already found in the files.
			path = file
			place = ""
			var resource := load(file) as Resource
			if resource:
				check_resource(resource)
	var maps := JRPGLibrary.find_scenes(&"Map3D")
	for file in maps:
		spawns[file] = find_spawns(file)
	var reached: Dictionary[String, bool] = {}
	for file in maps:
		if not is_template(file):
			check_map(file, reached)
	check_reachable(maps, reached)
	check_quest_flow()
	for file in recipes:
		if not recipes[file]:
			path = file
			place = ""
			add(Severity.WARNING, "Nobody teaches this recipe")
	for file in team_skills:
		if not team_skills[file]:
			path = file
			place = ""
			add(Severity.WARNING, "Nobody teaches this team attack: a bond, an event or the first party can")
	check_names()
	problems.sort_custom(func(a: Dictionary, b: Dictionary): return a.severity < b.severity)
	return problems

func add(severity: Severity, text: String) -> void:
	var problem := {severity = severity, text = text, path = path, node = place}
	if not problems.has(problem):
		problems.append(problem)

static func to_text(problem: Dictionary) -> String:
	return "%s: %s (%s%s)" % ["Error" if problem.severity == Severity.ERROR else "Warning", problem.text,
			problem.path.get_file(), " / " + problem.node if problem.node else ""]

## The map that the others inherit.
func is_template(file: String) -> bool:
	return file.begins_with("res://addons/godot_jrpg/nodes/")

# --- Files ---
## Files that mention others that don't exist.
func check_files() -> void:
	var expression := RegEx.create_from_string("\\[ext_resource [^\\n]*path=\"([^\"]+)\"")
	for file in JRPGLibrary.find_files(["tscn", "tres"]):
		path = file
		place = ""
		for found in expression.search_all(FileAccess.get_file_as_string(file)):
			var target := found.get_string(1)
			var id := found.get_string().get_slice(" uid=\"", 1).get_slice("\"", 0)
			var is_moved := id.begins_with("uid://") and ResourceUID.has_id(ResourceUID.text_to_id(id))
			if not is_moved and not ResourceLoader.exists(target):
				add(Severity.ERROR, "Uses %s, which doesn't exist" % target)

# --- Resources ---
func check_resource(resource: Resource) -> void:
	check_required(resource)
	for property: String in ["traits", "mastery_traits"]:
		check_traits(resource.get(property))
	if JRPGLibrary.is_a(resource, &"BattleSettings"):
		check_battle(resource)
	elif JRPGLibrary.is_a(resource, &"Battler"):
		check_battler(resource)
	elif JRPGLibrary.is_a(resource, &"PlayerClass"):
		check_class(resource)
	elif JRPGLibrary.is_a(resource, &"SkillBoard"):
		check_board(resource)
	elif JRPGLibrary.is_a(resource, &"Quest"):
		check_quest(resource)
	elif JRPGLibrary.is_a(resource, &"QuestBoard"):
		check_quest_board(resource)
	elif JRPGLibrary.is_a(resource, &"Recipe"):
		check_recipe(resource)
	elif JRPGLibrary.is_a(resource, &"EncounterTable"):
		check_encounters(resource)
	elif JRPGLibrary.is_a(resource, &"Music") or JRPGLibrary.is_a(resource, &"SFX"):
		if resource.get("stream") == null:
			add(Severity.ERROR, "It has no file to play")
	elif JRPGLibrary.is_a(resource, &"SpeakerCast"):
		check_cast(resource)
	elif JRPGLibrary.is_a(resource, &"PartyTalkList"):
		check_party_talks(resource)
	elif JRPGLibrary.is_a(resource, &"Party"):
		var players: Array = resource.get("players")
		if players.is_empty() or players.has(null):
			add(Severity.ERROR, "The party is empty or has an empty place")
		for recipe: Resource in resource.get("recipes"):
			learn(recipe)
		for skill: Resource in resource.get("team_skills"):
			learn_team_skill(skill)
	elif JRPGLibrary.is_a(resource, &"Skill") or JRPGLibrary.get_class_of(resource) == &"Item":
		# Something to mix, a key or a gift doesn't have to do anything.
		if JRPGLibrary.has_property(resource, "is_key") and resource.get("is_key") and resource.get("effects") == null:
			return
		if JRPGLibrary.has_property(resource, "ingredient_kinds") and resource.get("ingredient_kinds") and resource.get("effects") == null:
			return
		if resource.get("effects") == null and is_gift(resource):
			return
		# Like an old boot from the lake.
		if resource.get("effects") == null and resource.get("targets") == null and JRPGLibrary.get_class_of(resource) == &"Item":
			add(Severity.WARNING, "It has no effects and nobody wants it as a gift, so it can only be sold")
			return
		if JRPGLibrary.is_a(resource, &"TeamSkill"):
			check_team_skill(resource)
		if resource.get("is_strong") and resource.get("used_on") != 1:
			add(Severity.WARNING, "A strong move only charges in battle, so it should only be used there")
		var effects: Resource = resource.get("effects")
		if resource.get("targets") == null:
			add(Severity.ERROR, "It has no targets, so it can't be used")
		if effects == null or (effects.get("entries") as Array).is_empty():
			add(Severity.WARNING, "It has no effects, so it does nothing")
		else:
			check_effects(effects.get("entries"), resource.get("used_on") == 1)
	elif JRPGLibrary.is_a(resource, &"PrizeCounter"):
		var prizes: Array = resource.get("prizes")
		if prizes.is_empty() or prizes.any(func(prize: Resource): return prize == null or prize.get("stuff") == null):
			add(Severity.ERROR, "The counter has no prizes, or there is an empty one")
	elif JRPGLibrary.is_a(resource, &"Arena"):
		check_arena(resource)
	elif JRPGLibrary.is_a(resource, &"TeamMonster"):
		check_team_monster(resource)
	elif JRPGLibrary.is_a(resource, &"HallGame"):
		check_game(resource)
	elif JRPGLibrary.is_a(resource, &"Shop"):
		var stock: Array = resource.get("stock")
		if stock.is_empty() or stock.has(null):
			add(Severity.ERROR, "The shop is empty or has an empty place")
		for stuff: Resource in stock:
			if stuff and stuff.get("price") <= 0:
				add(Severity.WARNING, "%s is free, because it has no price" % JRPGLibrary.get_title(stuff))
	elif JRPGLibrary.is_a(resource, &"WorldMap"):
		check_world(resource)
	elif JRPGLibrary.is_a(resource, &"MonsterBook"):
		var enemies: Array = resource.get("enemies")
		if enemies.has(null):
			add(Severity.WARNING, "The book has an empty page")
		# A new game has a book before its first battle.
		if enemies.is_empty() and JRPGLibrary.find_enemies_of_battles(path):
			add(Severity.WARNING, "The book of the monsters is empty: its page in the Database has a button to add the ones of the battles")
		for i in enemies.size():
			if enemies[i] and enemies.find(enemies[i]) < i:
				add(Severity.WARNING, "%s is there more than once" % JRPGLibrary.get_title(enemies[i]))
	elif JRPGLibrary.is_a(resource, &"Dish"):
		check_traits(resource.get("meal_traits"))
		var meal: Resource = resource.get("meal_traits")
		var heals: Resource = resource.get("effects")
		if (meal == null or meal.get("entries").is_empty()) and (heals == null or heals.get("entries").is_empty()):
			add(Severity.WARNING, "The meal gives nothing")
		elif resource.get("meal_description") == "":
			add(Severity.WARNING, "The player can't read what the meal does")
	elif JRPGLibrary.is_a(resource, &"Fish"):
		if resource.get("shortest") > resource.get("longest"):
			add(Severity.ERROR, "The shortest one is longer than the longest one")
	elif JRPGLibrary.is_a(resource, &"FishBook"):
		var fish: Array = resource.get("fish")
		if fish.has(null):
			add(Severity.WARNING, "The book has an empty page")
		for i in fish.size():
			if fish[i] and fish.find(fish[i]) < i:
				add(Severity.WARNING, "%s is there more than once" % JRPGLibrary.get_title(fish[i]))
	elif JRPGLibrary.is_a(resource, &"Bond"):
		check_bond(resource)
	elif JRPGLibrary.is_a(resource, &"BondBook"):
		var bonds: Array = resource.get("bonds")
		if bonds.has(null):
			add(Severity.WARNING, "There is an empty place in the list of bonds")
		for bond: Resource in bonds:
			if bond and bond.get("player") and bond.get("player") == resource.get("hero"):
				add(Severity.ERROR, "%s is the hero, and can't have a bond with themselves" % bond.get("player").get("name"))
	elif JRPGLibrary.is_a(resource, &"Difficulty"):
		check_traits(resource.get("enemy_traits"))
	elif JRPGLibrary.is_a(resource, &"DifficultyList"):
		var difficulties: Array = resource.get("difficulties")
		if difficulties.has(null):
			add(Severity.WARNING, "There is an empty place in the list of difficulties")
		if resource.get("normal") and resource.get("normal") not in difficulties:
			add(Severity.ERROR, "The one marked at the start isn't in the list")
	elif JRPGLibrary.is_a(resource, &"Mount"):
		check_mount(resource)
	elif JRPGLibrary.is_a(resource, &"CommandList"):
		check_commands(resource)

## Whether someone has an opinion about it.
func is_gift(stuff: Resource) -> bool:
	if not has_gifts:
		has_gifts = true
		for file in JRPGLibrary.find_resources(&"Bond"):
			for property: String in ["loved", "liked", "disliked"]:
				gifts.append_array((load(file) as Resource).get(property))
	return gifts.has(stuff)

func check_bond(bond: Resource) -> void:
	if bond.get("player") == null and bond.get("person") == "":
		add(Severity.ERROR, "It doesn't say who it is with")
	var levels: Array = bond.get("levels")
	if levels.is_empty():
		add(Severity.WARNING, "The bond has no levels, so it never grows")
	var points := 0
	for level: Resource in levels:
		if level == null:
			add(Severity.ERROR, "There is an empty level")
			continue
		if level.get("points") <= points:
			add(Severity.ERROR, "\"%s\" needs %d points, and the level before it %d" % [level.get("title"), level.get("points"), points])
		points = level.get("points")
		check_traits(level.get("traits"))
		check_commands(level.get("scene"))
		learn_team_skill(level.get("team_skill"))
	if bond.get("can_romance"):
		if bond.get("romance_scene") == null:
			add(Severity.WARNING, "They can be together, but they say nothing about it")
		if bond.get("romance_level") > levels.size():
			add(Severity.ERROR, "The romance needs %d hearts, and there are only %d" % [bond.get("romance_level"), levels.size()])
		check_traits(bond.get("romance_traits"))
		check_commands(bond.get("romance_scene"))
	for outing: Resource in bond.get("outings"):
		check_outing(outing, bond)
	var things: Array = bond.get("loved") + bond.get("liked") + bond.get("disliked")
	for gift: Resource in things:
		if gift == null:
			add(Severity.WARNING, "There is an empty gift")
		elif things.count(gift) > 1:
			add(Severity.WARNING, "%s is there more than once" % JRPGLibrary.get_title(gift))
		elif JRPGLibrary.is_a(gift, &"Dish"):
			continue # They eat it, and don't get it.
		elif gift.get("is_key"):
			add(Severity.WARNING, "%s is a key, so nobody can give it away" % JRPGLibrary.get_title(gift))

func check_outing(outing: Resource, bond: Resource) -> void:
	if outing == null:
		add(Severity.WARNING, "There is an empty outing")
		return
	var title: String = outing.get("display_name")
	if title == "":
		add(Severity.ERROR, "An outing has no name, so the player can't choose it")
	if outing.get("needs_romance") and not bond.get("can_romance"):
		add(Severity.ERROR, "\"%s\" is only for sweethearts, and they can't be together" % title)
	if outing.get("level") > (bond.get("levels") as Array).size():
		add(Severity.ERROR, "\"%s\" needs more hearts than there are" % title)
	if outing.get("wonderful_mood") < outing.get("nice_mood"):
		add(Severity.WARNING, "\"%s\" is wonderful before it is nice" % title)
	var map: String = outing.get("map")
	if map and not ResourceLoader.exists(map):
		add(Severity.ERROR, "The map of \"%s\" doesn't exist" % title)
	elif map:
		var markers := find_spawns(ResourceUID.ensure_path(map))
		for marker: String in [outing.get("place"), outing.get("view")]:
			if marker and not markers.has(marker):
				add(Severity.ERROR, "The map of \"%s\" has no marker called \"%s\"" % [title, marker])
	if outing.get("scene") == null:
		add(Severity.WARNING, "Nothing happens in \"%s\"" % title)
	if outing.get("condition"):
		check_parts(outing.get("condition"))
	check_commands(outing.get("scene"))
	if bond.get("player") == null and bond.get("visual") == null:
		add(Severity.WARNING, "Nobody is seen in \"%s\": the bond needs a visual" % title)

func check_required(object: Object) -> void:
	for property: String in JRPGLibrary.get_constant(object.get_script(), "EDITOR_REQUIRED", PackedStringArray()):
		if not object.get(property):
			add(Severity.ERROR, "%s: \"%s\" is empty" % [JRPGLibrary.humanize(JRPGLibrary.get_class_of(object)), property.capitalize()])

## Someone who can't be in the party would silence the whole talk.
func check_party_talks(list: Resource) -> void:
	var names := Array(JRPGLibrary.find_resources(&"Player")).map(func(file: String): return load(file).get("name"))
	for talk: Resource in list.get("talks"):
		if talk == null or (talk.get("lines") as Array).is_empty():
			add(Severity.ERROR, "There is an empty talk")
			continue
		if talk.get("condition"):
			check_parts(talk.get("condition"))
		check_lines(talk.get("lines"))
		for line: Resource in talk.get("lines"):
			if line and line.get("speaker") and not names.has(line.get("speaker")):
				add(Severity.ERROR, "%s can't be in the party, so nobody says: %s" % [line.get("speaker"), JRPGLibrary.describe(line)])

func check_lines(lines: Array) -> void:
	for line: Resource in lines:
		if line == null or (line.get("text") as String).strip_edges() == "":
			add(Severity.WARNING, "There is a line without words in a conversation")
		if line:
			check_emote(line.get("emote"))

func check_emote(emote: String) -> void:
	if emote and JRPGTalk.get_emote_picture(emote) == null:
		add(Severity.ERROR, "There is no emote called \"%s\"" % emote)

## The list can also be in a file of its own, or missing.
func check_traits(list: Resource) -> void:
	for entry: Resource in (list.get("entries") if list else []):
		if entry == null:
			add(Severity.WARNING, "There is an empty trait")
			continue
		check_required(entry)
		var stat: Resource = entry.get("stat") if JRPGLibrary.is_a(entry, &"TraitStat") else null
		if stat and stat.get("id") >= Stat.ID.HP_REGEN and entry.get("sum") == 0:
			add(Severity.WARNING, "%s starts at 0, so multiplying it does nothing: use \"Sum\"" % stat.get("display_name"))

## Who does it has to be complete, and someone has to teach it.
func check_team_skill(skill: Resource) -> void:
	if not team_skills.has(skill.resource_path):
		team_skills[skill.resource_path] = false
	var members := [skill.get("leader")]
	for part: Resource in skill.get("partners"):
		members.append(part.get("player") if part else null)
		if part and part.get("skill") == null:
			add(Severity.ERROR, "A partner has nothing to do")
	if members.size() < 2:
		add(Severity.ERROR, "It needs a partner")
	elif members.has(null):
		add(Severity.ERROR, "It doesn't say who does each part")
	for i in members.size():
		if members[i] and JRPGLibrary.is_a(members[i], &"Player") and members.find(members[i]) < i:
			add(Severity.ERROR, "%s is there more than once" % members[i].get("name"))

	var kinds := members.filter(func(member: Resource): return member != null)
	var enemies := kinds.filter(func(member: Resource): return JRPGLibrary.is_a(member, &"Enemy")).size()
	if enemies > 0 and enemies < kinds.size():
		add(Severity.ERROR, "The party and the monsters never fight together: choose only players, or only enemies")

func learn_team_skill(skill: Resource) -> void:
	if skill:
		team_skills[skill.resource_path] = true

func check_effects(effects: Array, is_only_in_battle: bool) -> void:
	for effect: Resource in effects:
		if is_only_in_battle and JRPGLibrary.is_a(effect, &"EffectTravel"):
			add(Severity.ERROR, "Flying to a place does nothing in a battle: use it on the map")
		if effect == null:
			add(Severity.WARNING, "There is an empty effect")
			continue
		check_required(effect)
		if is_only_in_battle and JRPGLibrary.is_a(effect, &"EffectStatModifier") and effect.get("duration") < 0:
			add(Severity.WARNING, "The change of %s never ends, not even after the battle: set its \"Duration\"" % effect.get("stat_name"))

func check_battle(settings: Resource) -> void:
	var enemies: Array = settings.get("enemies")
	if enemies.is_empty():
		add(Severity.ERROR, "The battle has no enemies")
	for entry: Resource in enemies:
		if entry == null or entry.get("enemy") == null:
			add(Severity.ERROR, "The battle has an empty place in its enemies")
	for moment: Resource in settings.get("moments"):
		if moment == null:
			add(Severity.WARNING, "There is an empty moment")
		else:
			for problem in JRPGMoments.get_problems(settings, moment):
				add(Severity.WARNING, "%s: %s" % [JRPGMoments.describe_when(moment), problem])

func check_battler(battler: Resource) -> void:
	for property: String in ["stats", "controller", "traits"]:
		if battler.get(property) == null:
			add(Severity.ERROR, "\"%s\" is empty" % property.capitalize())
	var controller: Resource = battler.get("controller")
	if JRPGLibrary.has_property(controller, "brain") and controller.get("brain") == null:
		add(Severity.ERROR, "The controller has no brain, so it can't choose")
	elif JRPGLibrary.has_property(controller, "brain") and JRPGLibrary.is_a(controller.get("brain"), &"BrainTactics"):
		for tactic: Resource in controller.get("brain").get("tactics"):
			if tactic and tactic.get("kind") == 1 and not (battler.get("skills") as Array).has(tactic.get("skill")):
				add(Severity.ERROR, "A tactic uses a skill that the battler doesn't know: %s" % JRPGLibrary.get_title(tactic.get("skill")))
	if (battler.get("skills") as Array).has(null):
		add(Severity.WARNING, "There is an empty skill")
	if JRPGLibrary.is_a(battler, &"Enemy"):
		for property: String in ["loot", "stealable"]:
			check_loot(battler.get(property), JRPGForms.get_label(property))
	if JRPGLibrary.is_a(battler, &"Player") and battler.get("player_class") == null:
		add(Severity.WARNING, "Without a class, levels don't make this character stronger")
	if JRPGLibrary.is_a(battler, &"Player"):
		check_equipment(battler)
	var visual: PackedScene = battler.get("visual")
	if visual == null:
		add(Severity.WARNING, "It has no \"Visual\", so battles show a stand-in")
	else:
		check_visual(visual.resource_path)

func check_loot(things: Array, title: String) -> void:
	if things.any(func(loot: Resource): return loot == null or loot.get("item") == null):
		add(Severity.ERROR, "There is an empty place in \"%s\"" % title)

func check_class(player_class: Resource) -> void:
	for level: Resource in player_class.get("levels"):
		if level == null:
			add(Severity.ERROR, "There is an empty level")
		elif level.get("points") <= 0:
			add(Severity.WARNING, "A level needs no points, so everybody has it from the start")
		elif (level.get("skills") as Array).has(null):
			add(Severity.ERROR, "A level teaches an empty skill")

func check_board(board: Resource) -> void:
	var places := {}
	var ids := {}
	for panel: Resource in JRPGBoards.get_panels(board):
		var title := JRPGBoards.get_title(panel)
		if not JRPGBoards.does_something(panel):
			add(Severity.WARNING, "The panel %d does nothing" % panel.get("id"))
		check_traits(panel.get("traits"))
		if places.has(panel.get("place")):
			add(Severity.ERROR, "Two panels are in the same place: %s" % title)
		if ids.has(panel.get("id")):
			add(Severity.ERROR, "Two panels have the same id, so they are learned together: %s" % title)
		places[panel.get("place")] = true
		ids[panel.get("id")] = true
	for panel: Resource in JRPGBoards.find_unreachable(board):
		add(Severity.ERROR, "Nobody can learn the panel \"%s\": it isn't next to the others or a start" % JRPGBoards.get_title(panel))
	if places.is_empty():
		add(Severity.ERROR, "The board has no panels")
	elif JRPGBoards.get_full_level(board) == 0:
		add(Severity.WARNING, "The levels give no skill points")

## Who starts it and who ends its steps is known after everything else: see [method check_quest_flow].
func check_quest(quest: Resource) -> void:
	quests[quest.resource_path] = {}
	if (quest.get("steps") as Array).is_empty():
		add(Severity.ERROR, "The quest has no steps")
	for step: Resource in quest.get("steps"):
		if step == null or step.get("text") == "":
			add(Severity.ERROR, "A step of the quest has no text")
		if step and step.get("delivery") and (step.get("enemy") or step.get("condition")):
			add(Severity.ERROR, "The step \"%s\" asks to bring something and for something else: make two steps" % step.get("text"))
		if step and step.get("condition"):
			check_parts(step.get("condition"))
		if step and step.get("map"):
			check_goal(ResourceUID.ensure_path(step.get("map")), step.get("goal"))

func check_quest_board(board: Resource) -> void:
	if (board.get("requests") as Array).is_empty():
		add(Severity.WARNING, "Nothing hangs on the board")
	var found: Array[Resource] = []
	for request: Resource in board.get("requests"):
		var quest: Resource = request.get("quest") if request else null
		if quest == null:
			add(Severity.ERROR, "A paper of the board has no quest")
			continue
		if found.has(quest):
			add(Severity.WARNING, "%s is there more than once" % JRPGLibrary.get_title(quest))
		found.append(quest)
		on_boards.append(quest.resource_path)
		if request.get("condition"):
			check_parts(request.get("condition"))

## Where the star of a step leads.
func check_goal(file: String, goal: String) -> void:
	if not ResourceLoader.exists(file):
		add(Severity.ERROR, "A step leads to %s, which doesn't exist" % file)
	elif goal:
		var map := load_scene(file).instantiate()
		if map.find_child(goal, true, false) == null:
			add(Severity.WARNING, "A step leads to \"%s\", but %s has nobody and nothing with that name" % [goal, file.get_file()])
		map.free()

func check_recipe(recipe: Resource) -> void:
	recipes[recipe.resource_path] = false
	if (recipe.get("parts") as Array).is_empty():
		add(Severity.ERROR, "The recipe needs nothing")
	for part: Resource in recipe.get("parts"):
		if part == null or part.get("stuff") == null and part.get("kind") == null:
			add(Severity.ERROR, "A part of the recipe is empty")
	var lowest: int = 1000
	for result: Resource in recipe.get("results"):
		if result == null or result.get("stuff") == null:
			add(Severity.ERROR, "A result of the recipe is empty")
		else:
			lowest = mini(lowest, result.get("quality"))
	if (recipe.get("results") as Array).is_empty():
		add(Severity.ERROR, "The recipe makes nothing")
	elif lowest > 0 and lowest < 1000:
		add(Severity.WARNING, "With poor ingredients it makes nothing: the first result should need no quality")

func learn(recipe: Resource) -> void:
	if recipe:
		recipes[recipe.resource_path] = true

func check_encounters(table: Resource) -> void:
	if table.get("condition"):
		check_parts(table.get("condition"))
	if (table.get("entries") as Array).is_empty():
		add(Severity.ERROR, "The list of random battles is empty")
	for entry: Resource in table.get("entries"):
		if entry == null or entry.get("battle") == null:
			add(Severity.ERROR, "There is an empty random battle")
		elif entry.get("condition"):
			check_parts(entry.get("condition"))

## The ones in a file of their own are checked with the files.
func check_local_encounters(table: Resource) -> void:
	if JRPGLibrary.is_local(table):
		check_encounters(table)

## A quest that nothing starts, or with a step that never ends.
func check_quest_flow() -> void:
	for file in quests:
		path = file
		place = ""
		var actions := quests[file]
		var is_on_board := on_boards.has(file)
		if not actions.has(0) and not is_on_board:
			add(Severity.WARNING, "No event starts this quest")
		if actions.has(1) or actions.has(2) or actions.has(4):
			continue
		var steps: Array = load(file).get("steps")
		for step: Resource in steps:
			# Something is handed over at the board, and the last step can end there.
			if is_on_board and step and (step.get("delivery") or step == steps.back()):
				continue
			if step and step.get("enemy") == null and step.get("condition") == null:
				add(Severity.ERROR, "Nothing ends the step \"%s\": it has no condition, and no event goes to the next one" % step.get("text"))

func check_cast(cast: Resource) -> void:
	var names: Array[String] = []
	for speaker: Resource in cast.get("speakers"):
		if speaker == null or speaker.get("name") == "":
			add(Severity.ERROR, "Someone has no name")
		elif names.has(speaker.get("name")):
			add(Severity.WARNING, "%s is twice in the list" % speaker.get("name"))
		else:
			names.append(speaker.get("name"))
			# What has no voice is a thing, like a sign.
			if speaker.get("face") == null and speaker.get("voice_pitch") > 0.0:
				add(Severity.WARNING, "%s has no face" % speaker.get("name"))

## What a character wears at the start must be something that their class can use.
func check_equipment(player: Resource) -> void:
	var player_class: Resource = player.get("player_class")
	var equip: Resource = player.get("equip")
	if player_class == null or equip == null:
		return
	for slot_name: String in EquipmentSlots.SLOT_NAMES:
		var slot: Resource = equip.get(slot_name)
		var item: Resource = slot.get("item") if slot else null
		if item == null:
			continue
		var is_closed: bool = player_class.get("closed_slots") & (1 << EquipmentSlots.SLOT_NAMES.find(slot_name)) != 0
		var types: Variant = player_class.get(slot_name + "_types")
		if is_closed or types and not (types as Array).has(item.get(slot_name + "_type")):
			add(Severity.WARNING, "Wears %s, which the class %s can't use" % [JRPGLibrary.get_title(item), JRPGLibrary.get_title(player_class)])

func check_mount(mount: Resource) -> void:
	var visual: PackedScene = mount.get("visual")
	if visual == null:
		add(Severity.ERROR, "It has no \"Visual\", so nobody can see it")
		return
	var root := visual.instantiate()
	if JRPGLibrary.is_a(root, &"MountVisual3D"):
		check_visual(visual.resource_path)
	else:
		add(Severity.ERROR, "Its \"Visual\" needs a MountVisual3D as its root")
	root.free()

func check_arena(arena: Resource) -> void:
	var ranks: Array = arena.get("ranks")
	if ranks.is_empty() or ranks.has(null):
		add(Severity.ERROR, "The arena has no ranks, or there is an empty one")
	for rank: Resource in ranks:
		if rank == null:
			continue
		var title: String = rank.get("display_name")
		var battles: Array = rank.get("battles")
		if battles.is_empty() or battles.has(null):
			add(Severity.ERROR, "%s has no battles, or there is an empty one" % title)
		elif battles.any(func(battle: Resource): return battle.get("can_escape")):
			add(Severity.WARNING, "%s: the party can run away from a battle, and that ends the rank" % title)
		if rank.get("prize") == null and rank.get("money") <= 0 and rank.get("tokens") <= 0:
			add(Severity.WARNING, "%s gives nothing to who wins it" % title)

func check_team_monster(monster: Resource) -> void:
	var enemy: Resource = monster.get("enemy")
	for skill: Resource in monster.get("team_skills"):
		learn_team_skill(skill)
		if skill and skill.get("leader") != enemy and not skill.get("partners").any(func(part: Resource): return part and part.get("player") == enemy):
			add(Severity.WARNING, "\"%s\" needs others, but not one like this" % JRPGLibrary.get_title(skill))
	if enemy == null:
		add(Severity.ERROR, "It has no \"Enemy\", so it has no body and can't fight")
		return
	var controller: Resource = enemy.get("controller")
	if monster.get("brain") == null and (controller == null or controller.get("brain") == null):
		add(Severity.WARNING, "%s has no brain, so it will only attack somebody" % JRPGLibrary.get_title(enemy))

func check_game(game: Resource) -> void:
	if JRPGLibrary.is_a(game, &"SlotMachine"):
		var symbols: Array = game.get("symbols")
		if symbols.is_empty() or symbols.has(null):
			add(Severity.ERROR, "The machine has no symbols, or there is an empty one")
			return
		if symbols.any(func(symbol: Resource): return symbol.get("icon") == null):
			add(Severity.WARNING, "A symbol has no picture, so nobody can see it")
		var rate := get_slot_rate(symbols)
		if rate > 1.0:
			add(Severity.WARNING, "It gives back %d%% of the tokens: whoever goes on playing gets rich" % roundi(rate * 100.0))
		elif rate < 0.6:
			add(Severity.WARNING, "It gives back only %d%% of the tokens" % roundi(rate * 100.0))
	elif JRPGLibrary.is_a(game, &"PokerTable"):
		var bets: PackedInt32Array = game.get("bets")
		if bets.is_empty() or Array(bets).min() < 1:
			add(Severity.ERROR, "The player can't bet anything, or can bet nothing at all")
		if (game.get("prizes") as Dictionary).is_empty():
			add(Severity.ERROR, "No hand wins anything")

## The same as SlotMachine.get_return_rate(), which can't be called from the editor.
static func get_slot_rate(symbols: Array) -> float:
	var total := 0.0
	for symbol: Resource in symbols:
		total += symbol.get("count")
	var rate := 0.0
	for symbol: Resource in symbols:
		var chance: float = symbol.get("count") / total
		rate += pow(chance, 3) * symbol.get("three") + chance * chance * (1.0 - chance) * symbol.get("two")
	return rate

## The places that nobody could travel to, or that lead to nothing.
func check_world(world: Resource) -> void:
	var file: String = ResourceUID.ensure_path(world.get("map"))
	if file == "" or not ResourceLoader.exists(file):
		return
	var markers := spawns[file] if spawns.has(file) else find_spawns(file)
	if world.get("travel_condition"):
		check_parts(world.get("travel_condition"))
	for place: Resource in world.get("places"):
		if place == null:
			add(Severity.WARNING, "There is an empty place")
			continue
		if place.get("condition"):
			check_parts(place.get("condition"))
		var target: String = ResourceUID.ensure_path(place.get("map"))
		var title: String = place.get("display_name")
		if target and not ResourceLoader.exists(target):
			add(Severity.ERROR, "%s leads to %s, which doesn't exist" % [title, target])
		var arrival: StringName = place.get("arrival") if place.get("arrival") else MapExit3D.get_arrival_name(target)
		if target and place.get("can_travel_here") and not markers.has(arrival):
			add(Severity.ERROR, "The player can travel to %s, but %s has no place to arrive called \"%s\"" % [title, file.get_file(), arrival])

func check_visual(file: String) -> void:
	if visuals.has(file):
		return
	visuals[file] = true
	var before := path
	path = file
	var visual := (load(file) as PackedScene).instantiate()
	if not JRPGLibrary.is_a(visual, &"CharacterVisual3D"):
		add(Severity.ERROR, "A \"Visual\" needs a CharacterVisual3D as its root")
	else:
		var player := visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var missing: PackedStringArray = []
		for animation: String in ["idle", "walk", "run"] if JRPGLibrary.is_a(visual, &"MountVisual3D") else ["idle", "attack", "hit", "ko"]:
			if player == null or not player.has_animation(visual.get("animation_names").get(StringName(animation), animation)):
				missing.append(animation)
		if missing:
			add(Severity.WARNING, "The model has no animation called %s" % ", ".join(missing))
	visual.free()
	path = before

# --- Maps ---
func find_spawns(file: String) -> PackedStringArray:
	var found: PackedStringArray = []
	var map := load_scene(file).instantiate()
	for marker in map.find_children("*", "Marker3D", true, false):
		found.append(marker.name)
	map.free()
	return found

## The saved scene, because the editor can have an older one in its cache.
func load_scene(file: String) -> PackedScene:
	return ResourceLoader.load(file, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE)

func check_map(file: String, reached: Dictionary[String, bool]) -> void:
	path = file
	var map := load_scene(file).instantiate()
	place = ""
	for node in map.find_children("*", "Node3D", true, false):
		map_names[String(node.name)] = true
	if map.get("encounters"):
		check_local_encounters(map.get("encounters"))
	if map.get("time_speed") > 0.0 and map.get("day_look") == null:
		add(Severity.WARNING, "The time passes, but the light never changes: it needs a \"Day Look\"")
	if map.get("default_spawn") == null:
		add(Severity.WARNING, "The map has no \"Default Spawn\"")
	for node in map.find_children("*", "Area3D", true, false):
		if JRPGLibrary.is_a(node, &"EncounterZone3D") and node.get("encounters"):
			place = String(map.get_path_to(node))
			check_local_encounters(node.get("encounters"))
		if JRPGLibrary.is_a(node, &"CameraZone3D") and node.get("view") == null:
			place = String(map.get_path_to(node))
			add(Severity.ERROR, "The fixed camera has no \"View\"")
		if not JRPGLibrary.is_a(node, &"MapEvent3D"):
			continue
		place = String(map.get_path_to(node))
		check_parts(node)
		check_lock(node.get("lock"))
		var commands: Resource = node.get("commands")
		if JRPGLibrary.is_a(node, &"MapExit3D"):
			check_way(node.get("target_map"), node.get("spawn_point"), reached)
		elif JRPGLibrary.get_class_of(node) == &"MapEvent3D" and (commands == null or (commands.get("commands") as Array).is_empty()):
			add(Severity.WARNING, "The event does nothing")
		elif JRPGLibrary.is_a(node, &"GameTable3D"):
			if node.get("game") == null and (commands == null or (commands.get("commands") as Array).is_empty()):
				add(Severity.ERROR, "There is no \"Game\" to play")
		elif JRPGLibrary.is_a(node, &"NoticeBoard3D"):
			if node.get("board") == null and (commands == null or (commands.get("commands") as Array).is_empty()):
				add(Severity.ERROR, "The notice board has no \"Board\"")
		elif JRPGLibrary.is_a(node, &"NPC3D"):
			check_person(node, commands)
		elif JRPGLibrary.is_a(node, &"GatherPoint3D"):
			var finds: Array = node.get("finds")
			if finds.is_empty() or finds.any(func(find: Resource): return find == null or find.get("item") == null):
				add(Severity.ERROR, "There is nothing to gather, or an empty place in \"Finds\"")
		elif JRPGLibrary.is_a(node, &"FishingSpot3D"):
			var catches: Array = node.get("catches")
			if catches.is_empty() or catches.any(func(entry: Resource): return entry == null or entry.get("item") == null):
				add(Severity.ERROR, "Nothing bites here, or there is an empty place in \"Catches\"")
			elif not catches.any(func(entry: Resource): return entry.get("condition") == null and entry.get("weight") > 0.0):
				add(Severity.WARNING, "At some hours nothing bites here")
		check_commands(commands, reached)
		for visual in node.get_children():
			if JRPGLibrary.is_a(visual, &"CharacterVisual3D"):
				check_visual(visual.scene_file_path)
	map.free()
	map_names.clear()
	place = ""

func check_person(node: Node, commands: Resource) -> void:
	if (commands == null or (commands.get("commands") as Array).is_empty()) and (node.get("remarks") as PackedStringArray).is_empty():
		add(Severity.WARNING, "This person has nothing to say")
	if node.get("news"):
		check_parts(node.get("news"))
	check_loot(node.get("pockets"), "Pockets")
	if node.get("pockets") and get_best_thievery() == 0:
		add(Severity.WARNING, "Nobody can pick these \"Pockets\": no class, panel or thing has the trait Thievery")
	check_commands(node.get("caught_commands"))
	var moves: Array = [node.get("movement")]
	var hours: Array[int] = []
	for routine: Resource in node.get("routines"):
		if routine == null:
			add(Severity.ERROR, "There is an empty place in \"Routines\"")
		else:
			moves.append(routine.get("movement"))
			if hours.has(routine.get("from_hour")):
				add(Severity.WARNING, "Two \"Routines\" start at %d:00, and only one is used" % routine.get("from_hour"))
			hours.append(routine.get("from_hour"))
			if routine.get("is_inside") and (routine.get("way") as Array).is_empty():
				add(Severity.WARNING, "At %d:00 they disappear where they stand: the routine has no way to a door" % routine.get("from_hour"))
			check_character_names(routine.get("way"))
	var route: Array = node.get("route")
	if moves.has(JRPGLibrary.get_constant(node.get_script(), "Movement", {}).get("ROUTE")):
		if route.size() < 2 or route.has(null):
			add(Severity.ERROR, "The \"Route\" needs two markers or more, and no empty places")
	for visual in node.get_children():
		if JRPGLibrary.is_a(visual, &"CharacterVisual3D"):
			var player := visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
			for gesture: StringName in node.get("gestures"):
				if player == null or not player.has_animation(visual.get("animation_names").get(gesture, gesture)):
					add(Severity.WARNING, "The model has no animation called %s" % gesture)

## Something that nobody could ever open.
func check_lock(lock: Resource) -> void:
	if lock == null or lock.get("key"):
		return
	if lock.get("level") == 0:
		add(Severity.ERROR, "Nobody can open the \"Lock\": it has no key and no level")
	elif lock.get("level") > get_best_thievery():
		add(Severity.ERROR, "Nobody can open the \"Lock\": it has no key, and the best thief of the game has the level %d" % get_best_thievery())

## The highest [TraitThievery] that someone can have.
func get_best_thievery() -> int:
	if best_thievery >= 0:
		return best_thievery
	best_thievery = 0
	for type: StringName in [&"Player", &"PlayerClass", &"SkillBoard", &"ItemEquippable"]:
		for file in JRPGLibrary.find_resources(type):
			var resource := load(file) as Resource
			var parts: Array = resource.get("panels") if type == &"SkillBoard" else [resource]
			for part: Resource in parts:
				for list: Resource in [part.get("traits"), part.get("mastery_traits")] if part else []:
					for entry: Resource in list.get("entries") if list else []:
						if entry and JRPGLibrary.is_a(entry, &"TraitThievery"):
							best_thievery = maxi(best_thievery, entry.get("level"))
	return best_thievery

## An empty target was already found by [method check_required].
func check_way(target: String, spawn: String, reached: Dictionary[String, bool]) -> void:
	target = ResourceUID.ensure_path(target)
	if target == "":
		return
	reached[target] = true
	if not ResourceLoader.exists(target):
		add(Severity.ERROR, "Leads to %s, which doesn't exist" % target)
	elif spawns.has(target) and spawn and not spawns[target].has(spawn):
		add(Severity.ERROR, "%s has no place to arrive called \"%s\"" % [target.get_file(), spawn])

func check_reachable(maps: PackedStringArray, reached: Dictionary[String, bool]) -> void:
	reached[ResourceUID.ensure_path(get_first_map())] = true
	for file in maps:
		if not reached.has(file) and not is_template(file):
			path = file
			add(Severity.WARNING, "No exit leads to this map, and it isn't the first one")

static func get_first_map() -> String:
	var chosen: String = ProjectOptions.get_text(ProjectOptions.FIRST_MAP)
	if chosen:
		return chosen
	var title := (load(TITLE_SCENE) as PackedScene).instantiate()
	var map := title.get("first_map") as PackedScene
	title.free()
	return map.resource_path if map else ""

# --- Commands ---
func check_commands(list: Resource, reached: Dictionary[String, bool] = {}) -> void:
	if list == null:
		return
	for command: Resource in list.get("commands"):
		if command == null:
			add(Severity.WARNING, "There is an empty command in the list")
			continue
		check_parts(command)
		match JRPGLibrary.get_class_of(command):
			&"CommandChangeScene":
				var scene := command.get("target_scene") as PackedScene
				var target: String = scene.resource_path if scene else command.get("target_path")
				if target == "":
					add(Severity.ERROR, "Go to another map: no map was chosen")
				check_way(target, command.get("spawn_point"), reached)
			&"CommandMoveCharacter":
				if (command.get("points") as Array).is_empty() and command.get("offset") == Vector3.ZERO:
					add(Severity.ERROR, "Walk: it doesn't say where to")
				check_character_names([command.get("character")] + command.get("points"))
			&"CommandTurnCharacter":
				check_character_names([command.get("character"), command.get("towards")])
			&"CommandPlayAnimation", &"CommandEmote":
				check_character_names([command.get("character")])
				if JRPGLibrary.is_a(command, &"CommandEmote"):
					check_emote(command.get("emote"))
			&"CommandQuest":
				var quest: Resource = command.get("quest")
				if quest and quests.has(quest.resource_path):
					quests[quest.resource_path][command.get("action")] = true
			&"CommandLearnRecipe":
				learn(command.get("recipe"))
			&"CommandLearnTeamSkill":
				learn_team_skill(command.get("skill"))
			&"CommandMoveCamera":
				check_character_names([command.get("target")])
			&"CommandTalk":
				check_lines(command.get("lines"))
			&"CommandStartDialogue":
				var dialogue: Resource = command.get("dialogue")
				if dialogue and not (dialogue.get("cues") as Dictionary).has(command.get("title")):
					add(Severity.ERROR, "%s has no part called \"%s\"" % [dialogue.resource_path.get_file(), command.get("title")])
		for branch in JRPGLibrary.get_branches(command):
			check_commands(branch.owner.get(branch.property), reached)

## A shared list can run on any map, so only the lists of a map are checked.
func check_character_names(names: Array) -> void:
	for character: String in names:
		if map_names and character and character not in ["player", "this"] and not map_names.has(character):
			add(Severity.ERROR, "The map has nobody and no marker called \"%s\"" % character)

## Beating many different monsters needs a book with as many.
func check_book_goal(amount: int) -> void:
	var file := ProjectOptions.get_text(ProjectOptions.MONSTER_BOOK)
	var book := load(file if file else DEMO_BOOK) as Resource
	var pages: int = (book.get("enemies") as Array).size() if book else 0
	if amount > pages:
		add(Severity.ERROR, "It asks for %d different monsters, but the book has %d" % [amount, pages])

## The command or the event, and the conditions inside it.
func check_parts(object: Object) -> void:
	check_required(object)
	if JRPGLibrary.is_a(object, &"ConditionBeaten") and object.get("enemy") == null:
		check_book_goal(object.get("amount"))
	for property: String in ["player", "player_class", "quest", "recipe", "monster"]:
		var used := object.get(property) as Resource
		if used and JRPGLibrary.is_local(used):
			add(Severity.ERROR, "%s needs a file of its own: make it in the Database" % JRPGLibrary.get_title(used))
	for property: String in ["switch_name", "variable_name"]:
		if JRPGLibrary.has_property(object, property):
			if JRPGLibrary.is_a(object, &"Command"):
				written_names[object.get(property)] = true
			else:
				read(object.get(property))
	for property: String in ["condition", "conditions", "choices"]:
		var value: Variant = object.get(property)
		for part: Resource in (value if value is Array else [value]):
			if part:
				check_parts(part)

# --- Switches and variables ---
func read(switch_name: String) -> void:
	if switch_name:
		read_names[switch_name] = {path = path, node = place}

## A name that is read and never changed is nearly always a typo.
func check_names() -> void:
	var expression := RegEx.create_from_string("set_(?:switch|variable)\\(\\s*\"([^\"]+)\"")
	for file in JRPGLibrary.find_files(["dialogue", "gd"]):
		for found in expression.search_all(FileAccess.get_file_as_string(file)):
			written_names[found.get_string(1)] = true
	for used in read_names:
		# "map/node" are the events that happen once: the game itself changes them.
		if not written_names.has(used) and not used.contains("/"):
			path = read_names[used].path
			place = read_names[used].node
			add(Severity.WARNING, "Nothing ever changes the switch or variable \"%s\"" % used)
