## Starts a quest, goes to its next step, or ends it.
class_name CommandQuest extends Command

const EDITOR_MENU := "Story/Change a quest"
const EDITOR_TEXT := "Quest {quest}: {action}"
const EDITOR_REQUIRED: PackedStringArray = ["quest"]

enum Action {
	START,
	## Ends the current step. After the last one, the quest is done.
	NEXT_STEP,
	## Ends it with its rewards, whatever is left.
	COMPLETE,
	FAIL,
	## Takes what the step asks to bring, and ends the step. Nothing happens if something is missing: ask before with
	## [ConditionQuest].
	HAND_IN,
}

@export var quest: Quest
@export var action: Action = Action.START

static func create(_quest: Quest, _action: Action = Action.START) -> CommandQuest:
	var cmd := CommandQuest.new()
	cmd.quest = _quest
	cmd.action = _action
	return cmd

func execute(_context: CommandContext) -> void:
	match action:
		Action.START: GameManager.quests.start(quest)
		Action.NEXT_STEP: GameManager.quests.advance(quest)
		Action.COMPLETE: GameManager.quests.complete(quest)
		Action.FAIL: GameManager.quests.fail(quest)
		Action.HAND_IN: GameManager.quests.hand_in(quest)
