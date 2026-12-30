## Requests on a notice board, and things to bring.
extends TestCase

const FOLDER := "res://addons/godot_jrpg/demo/"

var quests: QuestLog:
	get: return GameManager.quests
var inventory: Inventory:
	get: return GameManager.party.inventory
var trout: Item = load(FOLDER + "items/silver_trout.tres")

func before_each() -> void:
	GameManager.start_new_game()

func after_each() -> void:
	GameManager.start_new_game()

func make_request(steps: Array[QuestStep], days: int = 0) -> BoardRequest:
	var request := BoardRequest.new()
	request.quest = Quest.new()
	request.quest.resource_path = "res://test_request_%d.tres" % request.get_instance_id()
	request.quest.display_name = "A request"
	request.quest.money = 10
	request.quest.steps = steps
	request.days_until_back = days
	return request

func make_board(requests: Array[BoardRequest]) -> QuestBoard:
	var board := QuestBoard.new()
	board.requests = requests
	return board

func make_delivery(stuff: Stuff, amount: int = 1) -> QuestStep:
	var step := QuestStep.new()
	step.text = "Bring it."
	step.delivery = stuff
	step.amount = amount
	return step

func make_hunt(enemy: Enemy) -> QuestStep:
	var step := QuestStep.new()
	step.text = "Hunt it."
	step.enemy = enemy
	return step

func test_something_to_bring() -> void:
	var request := make_request([make_delivery(trout, 2)])
	var board := make_board([request])
	check_eq(board.get_state(request), QuestBoard.State.OPEN, "nobody took it")
	check(not board.finish(request), "it can't be finished before")
	board.take(request)
	check(quests.is_wanted(trout), "somebody wants it")
	inventory.add_item(trout)
	quests.check()
	check_eq(quests.get_step_text(request.quest), "Bring it.  1/2", "the progress")
	check(not board.finish(request), "one is missing")
	check_eq(inventory.get_amount(trout), 1, "and nothing was taken")
	inventory.add_item(trout, 2)
	quests.check()
	check(quests.is_active(request.quest), "having it doesn't end it")
	check(not quests.is_wanted(trout), "there is enough")
	check_eq(board.get_state(request), QuestBoard.State.READY, "ready")
	var money: int = GameManager.party.money
	check(board.finish(request), "it ends")
	check_eq([inventory.get_amount(trout), GameManager.party.money - money], [1, 10], "what was left, and the reward")
	check_eq(board.get_state(request), QuestBoard.State.DONE, "done")
	check(not board.finish(request), "only once")

func test_a_hunt_ends_at_the_board() -> void:
	var enemy: Enemy = load(FOLDER + "actors/enemies/skeleton.tres")
	var back := QuestStep.new()
	back.text = "Go back."
	var request := make_request([make_hunt(enemy), back])
	var board := make_board([request])
	board.take(request)
	check_eq(board.get_state(request), QuestBoard.State.TAKEN, "during the hunt")
	quests.count_defeated([enemy] as Array[Enemy])
	check(board.finish(request), "after it")

func test_a_step_with_someone_else_is_not_for_the_board() -> void:
	var talk := QuestStep.new()
	talk.text = "Talk to them."
	var request := make_request([talk, make_delivery(trout)])
	var board := make_board([request])
	board.take(request)
	check_eq(board.get_state(request), QuestBoard.State.TAKEN, "first the talk")
	quests.advance(request.quest)
	inventory.add_item(trout)
	check_eq(board.get_state(request), QuestBoard.State.READY, "then the fish")

func test_some_requests_come_back() -> void:
	var request := make_request([make_delivery(trout)], 2)
	var once := make_request([make_delivery(trout)])
	var board := make_board([request, once])
	inventory.add_item(trout, 9)
	for paper in board.requests:
		board.take(paper)
		board.finish(paper)
	check_eq([board.get_days_left(request), board.get_days_left(once)], [2, -1], "days to wait")
	board.take(request)
	check(quests.is_done(request.quest), "it is too early")
	GameManager.clock.day += 1
	check_eq(board.get_state(request), QuestBoard.State.DONE, "still too early")
	GameManager.clock.day += 1
	check_eq([board.get_state(request), board.get_state(once)], [QuestBoard.State.OPEN, QuestBoard.State.DONE], "one is back")
	board.take(request)
	check(board.finish(request), "again")
	check_eq(board.get_days_left(request), 2, "and the days count again")

func test_the_order_and_what_is_hidden() -> void:
	var condition := ConditionSwitch.new()
	condition.switch_name = "test_board"
	var papers: Array[BoardRequest] = []
	for i in 5:
		papers.append(make_request([make_delivery(trout if i == 2 else load(FOLDER + "items/minnow.tres"))]))
	papers[4].condition = condition
	# Papers without a quest are ignored.
	var board := make_board(papers.duplicate())
	board.requests.append_array([null, BoardRequest.new()] as Array[BoardRequest])
	inventory.add_item(trout)
	board.take(papers[0])
	board.take(papers[2])
	quests.start(papers[3].quest)
	quests.fail(papers[3].quest)
	check_eq(board.get_requests(), [papers[2], papers[1], papers[0]] as Array[BoardRequest], "ready, open and taken")
	GameManager.set_switch("test_board")
	check(board.get_requests().has(papers[4]), "the condition is true now")

func test_news() -> void:
	var request := make_request([make_delivery(trout)])
	var board := make_board([request])
	check(board.is_new(request) and board.has_news(), "a new paper")
	board.mark_seen(request)
	check(not board.has_news(), "it was read")
	board.take(request)
	check(not board.has_news(), "nothing to collect")
	inventory.add_item(trout)
	check(board.has_news(), "the reward waits")

func test_the_command_hands_it_in_too() -> void:
	var quest := make_request([make_delivery(trout)]).quest
	var condition := ConditionQuest.new()
	condition.quest = quest
	condition.is_ready = true
	quests.start(quest)
	CommandQuest.create(quest, CommandQuest.Action.HAND_IN).execute(CommandContext.new())
	check(quests.is_active(quest) and not condition.is_met(), "there is nothing to give")
	inventory.add_item(trout)
	check(condition.is_met(), "now there is")
	CommandQuest.create(quest, CommandQuest.Action.HAND_IN).execute(CommandContext.new())
	check(quests.is_done(quest), "done")
	check_eq(inventory.get_amount(trout), 0, "it was given")

func test_the_day_is_saved() -> void:
	var quest: Quest = load(FOLDER + "quests/leaves_for_the_sick.tres")
	GameManager.clock.day = 4
	quests.start(quest)
	quests.complete(quest)
	var save := SaveState.new()
	save.store_party(GameManager.party)
	save.store_quests(quests)
	check_eq(save.restore_quests().entries[quest].day, 4, "the day")
	for entry: Array in save.quest_data.values():
		entry.pop_back()
	save.version = 18
	save.migrate()
	check_eq(save.version, SaveState.CURRENT_VERSION, "version")
	check(save.restore_quests().is_done(quest), "older saves have none")

func test_the_requests_of_the_demo_can_be_done() -> void:
	var board: QuestBoard = load(FOLDER + "quests/town_board.tres")
	quests.start(load(FOLDER + "quests/kings_rest.tres"))
	check_eq(board.get_requests().size(), board.requests.size(), "all of them are there")
	for request in board.requests:
		board.take(request)
		var step := quests.get_step(request.quest)
		if step.enemy:
			var defeated: Array[Enemy] = []
			defeated.resize(step.amount)
			defeated.fill(step.enemy)
			quests.count_defeated(defeated)
		else:
			inventory.add_item(step.delivery, step.amount)
		check(board.finish(request), request.quest.display_name)

func test_the_validator_knows_boards() -> void:
	var validator := JRPGValidator.new()
	var both := make_delivery(trout)
	both.enemy = load(FOLDER + "actors/enemies/skeleton.tres")
	var request := make_request([both])
	var board := make_board([request, request, BoardRequest.new()])
	validator.check_resource(request.quest)
	validator.check_resource(board)
	var texts := "\n".join(validator.problems.map(func(problem: Dictionary): return problem.text))
	for text: String in ["make two steps", "more than once", "has no quest"]:
		check(texts.contains(text), text)
	check(not JRPGLibrary.create_filled(&"QuestBoard").get("requests").is_empty(), "a new board has a paper to fill")
