class_name ConditionQuest extends Condition

const EDITOR_TEXT := "quest {quest} is {state}[, from step {from_step}][, ready {is_ready}]"
const EDITOR_REQUIRED: PackedStringArray = ["quest"]

@export var quest: Quest
@export var state: QuestLog.State = QuestLog.State.ACTIVE
## For an active one: true from this step on. The first one is 1, and 0 is any of them.
@export var from_step: int = 0
## For an active one: the player has what the step asks to bring.
@export var is_ready: bool = false

func is_met() -> bool:
	return GameManager.quests.get_state(quest) == state \
			and (state != QuestLog.State.ACTIVE or GameManager.quests.get_step_number(quest) >= from_step \
			and (not is_ready or GameManager.quests.can_hand_in(quest)))
