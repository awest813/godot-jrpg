## The quest log, and what events and dialogues do with it.
extends TestCase

const PATH := "user://tests/quests.tres"

var quests: QuestLog:
	get: return GameManager.quests

func before_each() -> void:
	GameManager.start_new_game()

func after_each() -> void:
	GameManager.start_new_game()
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)

func make_step(condition: Condition = null, enemy: Enemy = null, amount: int = 1) -> QuestStep:
	var step := QuestStep.new()
	step.text = "Do it."
	step.condition = condition
	step.enemy = enemy
	step.amount = amount
	return step

func make_quest(steps: Array[QuestStep]) -> Quest:
	var quest := Quest.new()
	quest.display_name = "A quest"
	quest.steps = steps
	return quest

func make_switch(switch_name: String) -> ConditionSwitch:
	var condition := ConditionSwitch.new()
	condition.switch_name = switch_name
	return condition

func get_news() -> Array:
	return quests.news.map(func(news: Dictionary): return news.kind)

func test_steps_go_one_after_the_other() -> void:
	var quest := make_quest([make_step(), make_step(make_switch("bell"))])
	quests.advance(quest)
	check_eq(quests.get_state(quest), QuestLog.State.UNKNOWN, "an unknown quest doesn't advance")
	check(quests.start(quest), "it starts")
	check(not quests.start(quest), "but only once")
	check_eq(quests.get_step_number(quest), 1, "first step")
	GameManager.set_switch("bell")
	check_eq(quests.get_step_number(quest), 1, "the condition of a later step does nothing yet")
	quests.advance(quest)
	check(quests.is_done(quest), "a step that is already true ends at once")
	check_eq(quests.get_step_number(quest), 0, "no step")
	check_eq(get_news(), [QuestLog.News.STARTED, QuestLog.News.DONE], "only what matters is told")

func test_switches_variables_and_items_end_steps() -> void:
	var counter := ConditionVariable.new()
	counter.variable_name = "bells"
	counter.value = 3
	var tonic: Item = load("res://addons/godot_jrpg/demo/items/tonic.tres")
	var carried := ConditionHasStuff.new()
	carried.stuff = tonic
	carried.amount = GameManager.party.inventory.get_amount(tonic) + 2
	var quest := make_quest([make_step(counter), make_step(carried)])
	quests.start(quest)
	GameManager.set_variable("bells", 2)
	check_eq(quests.get_step_text(quest), "Do it.  2/3", "the progress of a variable")
	GameManager.set_variable("bells", 5)
	check_eq(quests.get_step_number(quest), 2, "the variable ends the first one")
	GameManager.party.inventory.add_item(tonic, 2)
	quests.check()
	check(quests.is_done(quest), "the items end the second one")

func test_hunts_count_from_the_start_of_the_step() -> void:
	var skeleton: Enemy = load("res://addons/godot_jrpg/demo/actors/enemies/skeleton.tres")
	var mage: Enemy = load("res://addons/godot_jrpg/demo/actors/enemies/hollow_mage.tres")
	var quest := make_quest([make_step(null, skeleton, 3), make_step()])
	quests.count_defeated([skeleton, skeleton])
	quests.start(quest)
	quests.count_defeated([skeleton, mage, skeleton])
	check_eq(quests.get_step_text(quest), "Do it.  2/3", "two of three")
	quests.count_defeated([mage])
	check_eq(quests.entries[quest].defeated, 2, "others don't count")
	quests.count_defeated([skeleton, skeleton])
	check_eq(quests.get_step_number(quest), 2, "the next step")
	check_eq(quests.entries[quest].defeated, 0, "with a new count")

func test_rewards_are_given_once() -> void:
	var quest := make_quest([make_step()])
	var charm: Accessory = load("res://addons/godot_jrpg/demo/items/quiet_charm.tres")
	quest.money = 50
	quest.xp = 5
	quest.items = {charm: 2}
	var money := GameManager.party.money
	var xp := GameManager.party.players[0].xp
	quests.start(quest)
	for i in 2:
		quests.complete(quest)
	check_eq(GameManager.party.money, money + 50, "money")
	check_eq(GameManager.party.players[0].xp, xp + 5, "XP")
	check_eq(GameManager.party.inventory.get_amount(charm), 2, "items")

func test_a_failed_quest_stays_failed() -> void:
	var quest := make_quest([make_step()])
	quests.start(quest)
	quests.fail(quest)
	quests.complete(quest)
	check_eq(quests.get_state(quest), QuestLog.State.FAILED, "state")
	check_eq(quests.get_quests(false), [quest] as Array[Quest], "it ended")

func test_commands_and_conditions() -> void:
	var quest: Quest = load("res://addons/godot_jrpg/demo/quests/quiet_nights.tres")
	var context := CommandContext.new()
	var condition := ConditionQuest.new()
	condition.quest = quest
	check(not condition.is_met(), "not active yet")
	CommandQuest.create(quest).execute(context)
	check(condition.is_met(), "active")
	condition.from_step = 2
	check(not condition.is_met(), "not in the second step")
	CommandQuest.create(quest, CommandQuest.Action.NEXT_STEP).execute(context)
	check(condition.is_met(), "in the second step")
	check(quests.is_active("quiet_nights"), "dialogues use the name of the file")
	CommandQuest.create(quest, CommandQuest.Action.NEXT_STEP).execute(context)
	check(quests.is_done("quiet_nights"), "done")
	check(not quests.is_done("missing"), "a name that doesn't exist")

func test_taking_never_goes_below_zero() -> void:
	var tonic: Item = load("res://addons/godot_jrpg/demo/items/tonic.tres")
	GameManager.party.inventory.add_item(tonic, 3)
	var take := CommandTake.new()
	take.stuff = tonic
	take.amount = 999
	take.money = GameManager.party.money + 10
	take.execute(CommandContext.new())
	check_eq([GameManager.party.inventory.get_amount(tonic), GameManager.party.money], [0, 0], "nothing left")

func test_quests_are_saved() -> void:
	var hunt: Quest = load("res://addons/godot_jrpg/demo/quests/quiet_nights.tres")
	var main: Quest = load("res://addons/godot_jrpg/demo/quests/kings_rest.tres")
	quests.start(hunt)
	quests.start(main)
	quests.count_defeated([hunt.steps[0].enemy, hunt.steps[0].enemy])
	quests.fail(main)
	var save := SaveState.new()
	save.store_party(GameManager.party)
	save.store_quests(quests)
	save.write_save(PATH)
	var loaded := SaveState.read(PATH).restore_quests()
	check_eq(loaded.get_step_text(hunt), quests.get_step_text(hunt), "the count")
	check_eq(loaded.get_state(main), QuestLog.State.FAILED, "the state")
	check(loaded.news.is_empty(), "nothing is told again")

func test_save_without_quests_is_migrated() -> void:
	var save := SaveState.new()
	save.store_party(GameManager.party)
	save.version = 5
	save.migrate()
	check_eq(save.version, SaveState.CURRENT_VERSION, "version")
	check(save.restore_quests().entries.is_empty(), "no quests")

## What the hunter says at each point of their quest.
func test_the_hunter_knows_how_far_the_quest_is() -> void:
	var town := (load("res://addons/godot_jrpg/demo/maps/town.tscn") as PackedScene).instantiate() as Map3D
	var hunter: MapEvent3D = town.get_node("Events/Hunter")
	var quest: Quest = load("res://addons/godot_jrpg/demo/quests/quiet_nights.tres")
	var context := CommandContext.new()
	check_eq(get_titles(hunter.commands), ["hunter", "hunter_asks"], "before")
	quests.start(quest)
	check_eq(get_titles(hunter.commands), ["hunter_waits"], "during the hunt")
	quests.count_defeated([quest.steps[0].enemy, quest.steps[0].enemy, quest.steps[0].enemy, quest.steps[0].enemy, quest.steps[0].enemy])
	check_eq(get_titles(hunter.commands), ["hunter_thanks"], "after it")
	CommandQuest.create(quest, CommandQuest.Action.NEXT_STEP).execute(context)
	check_eq(get_titles(hunter.commands), ["hunter"], "at the end")
	town.free()

func get_titles(list: CommandList) -> Array:
	var titles := []
	for command in list.commands:
		if command is CommandIf:
			titles.append_array(get_titles(command.then if command.condition.is_met() else command.otherwise))
		elif command is CommandStartDialogue:
			titles.append(command.title)
	return titles
