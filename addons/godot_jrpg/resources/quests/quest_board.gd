## A board where people ask for things, as in Dragon Quest XI. Each request is a normal [Quest], which starts here. What
## it asks to bring, in [member QuestStep.delivery], is handed over here too, and a last step without a condition ends
## when the player comes back to the board.
class_name QuestBoard extends Resource

## In the order of the list of the player.
enum State {
	## Everything is there: only the reward is left.
	READY,
	OPEN,
	TAKEN,
	DONE,
}

@export var display_name: String = "Notice board"
@export var requests: Array[BoardRequest] = []

## The ones that the player can read, sorted by [enum State]. What failed is gone.
func get_requests() -> Array[BoardRequest]:
	var found: Array[BoardRequest] = requests.filter(is_shown)
	var order := requests.duplicate()
	found.sort_custom(func(a: BoardRequest, b: BoardRequest):
		return order.find(a) < order.find(b) if get_state(a) == get_state(b) else get_state(a) < get_state(b))
	return found

func is_shown(request: BoardRequest) -> bool:
	if request == null or request.quest == null or GameManager.quests.get_state(request.quest) == QuestLog.State.FAILED:
		return false
	return GameManager.quests.get_state(request.quest) != QuestLog.State.UNKNOWN or request.condition == null or request.condition.is_met()

func get_state(request: BoardRequest) -> State:
	var quests: QuestLog = GameManager.quests
	match quests.get_state(request.quest):
		QuestLog.State.UNKNOWN:
			return State.OPEN
		QuestLog.State.ACTIVE:
			return State.READY if can_finish(request) else State.TAKEN
	return State.OPEN if get_days_left(request) == 0 else State.DONE

## Until it can be done again, or -1 if that never happens.
func get_days_left(request: BoardRequest) -> int:
	if request.days_until_back == 0:
		return -1
	return maxi(GameManager.quests.entries[request.quest].day + request.days_until_back - GameManager.clock.day, 0)

func can_finish(request: BoardRequest) -> bool:
	var quests: QuestLog = GameManager.quests
	if not quests.can_hand_in(request.quest):
		return false
	var step := quests.get_step(request.quest)
	# Going somewhere else, in the middle of a quest, isn't for the board.
	return step.delivery != null or step == request.quest.steps.back()

func take(request: BoardRequest) -> void:
	if get_state(request) == State.OPEN:
		GameManager.quests.start(request.quest, true)
		mark_seen(request)

## Hands over what it asks for. Returns whether that was the end of it.
func finish(request: BoardRequest) -> bool:
	if not can_finish(request):
		return false
	GameManager.quests.hand_in(request.quest)
	return GameManager.quests.is_done(request.quest)

# --- News ---
## Something to collect, or a paper that the player didn't read.
func has_news() -> bool:
	return get_requests().any(func(request: BoardRequest): return get_state(request) == State.READY or is_new(request))

func is_new(request: BoardRequest) -> bool:
	return get_state(request) == State.OPEN and not GameManager.get_switch(get_seen_switch(request))

func mark_seen(request: BoardRequest) -> void:
	GameManager.set_switch(get_seen_switch(request))

func get_seen_switch(request: BoardRequest) -> String:
	return "request/%s/seen" % request.quest.resource_path.get_file().get_basename()
