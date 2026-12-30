extends TestCase

func find(problems: Array[Dictionary], text: String) -> Array:
	return problems.filter(func(problem: Dictionary): return problem.text.contains(text))

func test_the_demo_has_no_problems() -> void:
	var problems := JRPGValidator.new().check_project()
	check_eq(problems.map(JRPGValidator.to_text), [], "problems")

func test_finds_mistakes_in_commands() -> void:
	var validator := JRPGValidator.new()
	var list := CommandList.new()
	list.add_command(CommandStartBattle.new())
	list.commands.append(null)
	var branch := CommandIf.new()
	branch.condition = ConditionSwitch.new()
	branch.condition.switch_name = "test_typo"
	branch.then = CommandList.new().add_command(CommandChangeScene.create_from_path("res://nowhere.tscn", &"Start"))
	list.add_command(branch)
	validator.check_commands(list)
	validator.check_names()
	for text in ["\"Settings\" is empty", "empty command", "nowhere.tscn, which doesn't exist", "\"test_typo\""]:
		check_eq(find(validator.problems, text).size(), 1, text)

func test_finds_exits_to_nowhere() -> void:
	var validator := JRPGValidator.new()
	var town := "res://addons/godot_jrpg/demo/maps/town.tscn"
	validator.spawns[town] = validator.find_spawns(town)
	validator.check_way(town, "FromRoad", {})
	check_eq(validator.problems.size(), 0, "a right exit")
	validator.check_way(town, "FromMoon", {})
	check_eq(find(validator.problems, "\"FromMoon\"").size(), 1, "a wrong place")

func test_finds_empty_battles() -> void:
	var validator := JRPGValidator.new()
	validator.check_resource(BattleSettings.new())
	check_eq(find(validator.problems, "no enemies").size(), 1, "no enemies")

func test_finds_names_that_are_not_on_the_map() -> void:
	var validator := JRPGValidator.new()
	validator.map_names = {"Elder": true}
	var list := CommandList.new()
	var walk := CommandMoveCharacter.new()
	walk.points = ["Elder", "Eldre"]
	var turn := CommandTurnCharacter.new()
	turn.towards = "Elder"
	list.commands = [walk, turn, CommandMoveCharacter.new()]
	validator.check_commands(list)
	check_eq(find(validator.problems, "nobody").size(), 1, "a wrong name, but not the right ones")
	check_eq(find(validator.problems, "where to").size(), 1, "a walk to nowhere")

func test_finds_mistakes_in_classes_and_casts() -> void:
	var validator := JRPGValidator.new()
	var player_class := PlayerClass.new()
	player_class.levels = [null, ClassLevel.new()]
	player_class.levels[1].skills = [null]
	validator.check_resource(player_class)
	check_eq(find(validator.problems, "empty").size(), 2, "an empty level and an empty skill")
	var player := Player.new()
	player.player_class = PlayerClass.new()
	player.player_class.closed_slots = 1
	player.equip = EquipmentSlots.new()
	player.equip.weapon = WeaponSlot.new()
	player.equip.weapon.item = Weapon.new()
	validator.check_equipment(player)
	check_eq(find(validator.problems, "can't use").size(), 1, "a weapon for another class")
	var cast := SpeakerCast.new()
	for speaker_name in ["Ann", "Ann", ""]:
		var speaker := Speaker.new()
		speaker.name = speaker_name
		cast.speakers.append(speaker)
	validator.check_resource(cast)
	check_eq(find(validator.problems, "twice").size(), 1, "a repeated name")
	check_eq(find(validator.problems, "no name").size(), 1, "a missing name")

func test_finds_mistakes_in_quests_and_random_battles() -> void:
	var validator := JRPGValidator.new()
	validator.check_resource(EncounterTable.new())
	var table := EncounterTable.new()
	table.entries = [EncounterEntry.new()]
	validator.check_resource(table)
	check_eq(find(validator.problems, "random battle").size(), 2, "an empty list and an empty battle")
	validator.check_resource(Quest.new())
	check_eq(find(validator.problems, "no steps").size(), 1, "no steps")

func test_finds_quests_that_never_start_or_end() -> void:
	var validator := JRPGValidator.new()
	var quest: Quest = load("res://addons/godot_jrpg/demo/quests/quiet_nights.tres")
	validator.check_resource(quest)
	validator.check_quest_flow()
	check_eq(find(validator.problems, "No event starts").size(), 1, "it never starts")
	check_eq(find(validator.problems, "Nothing ends the step").size(), 1, "its last step never ends")
	validator.problems.clear()
	validator.check_commands(CommandList.new().add_command(CommandQuest.create(quest)).add_command(CommandQuest.create(quest, CommandQuest.Action.NEXT_STEP)))
	validator.check_quest_flow()
	check_eq(validator.problems, [] as Array[Dictionary], "events that do both")

func test_finds_sounds_without_a_file() -> void:
	var validator := JRPGValidator.new()
	validator.check_resource(Music.new())
	check_eq(find(validator.problems, "no file").size(), 1, "an empty tune")

func test_finds_broken_recipes() -> void:
	var validator := JRPGValidator.new()
	var recipe := Recipe.new()
	recipe.parts = [RecipePart.new()]
	validator.check_resource(recipe)
	check_eq(find(validator.problems, "part of the recipe is empty").size(), 1, "an empty part")
	check_eq(find(validator.problems, "makes nothing").size(), 1, "no result")

func test_finds_mistakes_in_traits_effects_and_loot() -> void:
	var validator := JRPGValidator.new()
	var status := Status.new()
	status.traits = TraitList.new()
	var regeneration := TraitStat.new()
	regeneration.stat = Stat.new()
	regeneration.stat.display_name = "HP Regen"
	regeneration.stat.id = Stat.ID.HP_REGEN
	regeneration.multiplier = -0.2
	status.traits.entries = [null, TraitStatusCancel.new(), regeneration]
	validator.check_resource(status)
	check_eq(find(validator.problems, "empty trait").size(), 1, "an empty trait")
	check_eq(find(validator.problems, "\"Status\" is empty").size(), 1, "an immunity to nothing")
	check_eq(find(validator.problems, "HP Regen starts at 0").size(), 1, "a poison that does nothing")
	var skill := Skill.new()
	skill.used_on = Skill.USED_ON.BATTLE
	skill.targets = Target.new()
	skill.effects = EffectList.new()
	skill.effects.entries = [EffectStatModifier.new(), EffectStatusAdd.new(), null]
	validator.problems.clear()
	validator.check_resource(skill)
	check_eq(find(validator.problems, "never ends").size(), 1, "a change forever")
	check_eq(find(validator.problems, "empty").size(), 2, "an empty effect and an empty status")
	var enemy := Enemy.new()
	enemy.loot = [null]
	validator.problems.clear()
	validator.check_resource(enemy)
	check_eq(find(validator.problems, "Things it can leave").size(), 1, "an empty loot")
	enemy.loot = []
	enemy.stealable = [null]
	validator.problems.clear()
	validator.check_resource(enemy)
	check_eq(find(validator.problems, "Things to steal").size(), 1, "an empty pocket")

func test_finds_mistakes_in_people() -> void:
	var npc := (load("res://addons/godot_jrpg/nodes/events/npc_3d.tscn") as PackedScene).instantiate() as NPC3D
	npc.add_child((load("res://addons/godot_jrpg/demo/characters/villager.tscn") as PackedScene).instantiate())
	npc.movement = NPC3D.Movement.ROUTE
	npc.gestures = [&"idle", &"juggle"]
	npc.news = ConditionSwitch.new()
	var validator := JRPGValidator.new()
	validator.check_person(npc, null)
	for text in ["nothing to say", "two markers", "called juggle", "\"Switch Name\" is empty"]:
		check_eq(find(validator.problems, text).size(), 1, text)
	npc.free()

func test_finds_a_star_that_leads_nowhere() -> void:
	var quest := Quest.new()
	var step := QuestStep.new()
	step.text = "Find them."
	step.map = "res://addons/godot_jrpg/demo/maps/town.tscn"
	step.goal = "Nobody"
	quest.steps = [step]
	var validator := JRPGValidator.new()
	validator.check_resource(quest)
	check_eq(find(validator.problems, "nobody and nothing").size(), 1, "a wrong name")
	step.goal = "Hunter"
	validator = JRPGValidator.new()
	validator.check_resource(quest)
	check(validator.problems.is_empty(), "someone of the map")
	step.map = "res://missing.tscn"
	validator.check_resource(quest)
	check_eq(find(validator.problems, "doesn't exist").size(), 1, "a missing map")

func test_finds_mistakes_with_monsters_and_emotes() -> void:
	var validator := JRPGValidator.new()
	var book := MonsterBook.new()
	validator.check_resource(book)
	check_eq(validator.problems, [] as Array[Dictionary], "a new game has no battles yet")
	var skeleton: Enemy = load("res://addons/godot_jrpg/demo/actors/enemies/skeleton.tres")
	book.enemies = [skeleton, null, skeleton]
	validator.check_resource(book)
	var list := CommandList.new()
	var branch := CommandIf.new()
	var condition := ConditionBeaten.new()
	condition.amount = 99
	branch.condition = condition
	list.add_command(branch)
	var emote := CommandEmote.new()
	emote.emote = "surprize"
	list.add_command(emote)
	var talk := CommandTalk.new()
	talk.lines = [TalkLine.create("Rowan", "Hm.", &"", &"", &"thinking"), TalkLine.create("Rowan", "Oh!", &"", &"", &"surprise")]
	list.add_command(talk)
	validator.check_commands(list)
	for text in ["empty page", "more than once", "99 different monsters", "\"surprize\"", "\"thinking\""]:
		check_eq(find(validator.problems, text).size(), 1, text)
	check_eq(find(validator.problems, "no emote").size(), 2, "the right one is fine")

func test_finds_locks_that_nobody_opens() -> void:
	var validator := JRPGValidator.new()
	var lock := Lock.new()
	lock.level = 3
	validator.check_lock(lock)
	validator.check_lock(null)
	check_eq(validator.problems, [], "someone learns it")
	lock.level = 5
	validator.check_lock(lock)
	check_eq(find(validator.problems, "Nobody can open").size(), 1, "too hard for everybody")
	lock.key = Item.new()
	validator.problems.clear()
	validator.check_lock(lock)
	check_eq(validator.problems, [], "with a key")

func test_finds_mistakes_in_bonds() -> void:
	var validator := JRPGValidator.new()
	var bond := Bond.new()
	validator.check_resource(bond)
	check_eq(find(validator.problems, "who it is with").size(), 1, "nobody")
	check_eq(find(validator.problems, "no levels").size(), 1, "no levels")
	for i in 2:
		var level := BondLevel.new()
		level.title = "Friend"
		bond.levels.append(level)
	bond.can_romance = true
	validator.problems.clear()
	validator.check_resource(bond)
	check_eq(find(validator.problems, "the level before").size(), 1, "the same points")
	check_eq(find(validator.problems, "needs 3 hearts").size(), 1, "a romance that can't be")
	check_eq(find(validator.problems, "say nothing").size(), 1, "without words")
	var difficulties := DifficultyList.new()
	difficulties.normal = Difficulty.new()
	validator.check_resource(difficulties)
	check_eq(find(validator.problems, "isn't in the list").size(), 1, "the first difficulty")
