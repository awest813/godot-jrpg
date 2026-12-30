## A board with the requests of a [QuestBoard]. There are as many papers on it as requests that the player can take or
## finish, and a mark when one of them is new or ready.
class_name NoticeBoard3D extends MapEvent3D

@export var board: QuestBoard

var mark: FloatingText3D
## Asked only when something may have changed.
var has_unread: bool = false

func _ready() -> void:
	super()
	mark = FloatingText3D.new()
	mark.text = NPC3D.MARK
	mark.modulate = NPC3D.MARK_COLOR
	mark.font_size = 120
	mark.outline_size = 16
	mark.position.y = get_text_height()
	add_child(mark)
	GameManager.game_state_changed.connect(update_papers)
	GameManager.clock.hour_changed.connect(update_papers)
	GameManager.clock.jumped.connect(update_papers)
	update_papers()

func _process(_delta: float) -> void:
	mark.visible = has_news() and not is_pointed and GameManager.game_state == GameManager.GameStates.MAP

func get_commands() -> CommandList:
	if commands and commands.commands:
		return commands
	var list := CommandList.new()
	if board:
		list.commands.append(CommandOpenBoard.create(board))
	return list

func has_news() -> bool:
	return is_present and has_unread

func get_text_height() -> float:
	return 2.45

func update_papers() -> void:
	has_unread = board != null and board.has_news()
	var count := board.get_requests().filter(func(request: BoardRequest): return board.get_state(request) != QuestBoard.State.DONE).size() if board else 0
	var papers := get_node_or_null("Papers")
	if papers:
		for i in papers.get_child_count():
			papers.get_child(i).visible = i < count
