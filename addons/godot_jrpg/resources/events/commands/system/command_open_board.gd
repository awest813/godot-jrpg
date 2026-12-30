## Shows the requests of a [QuestBoard], and waits until the player leaves it. [NoticeBoard3D] does it by itself.
class_name CommandOpenBoard extends Command

const EDITOR_MENU := "Story/Open a notice board"
const EDITOR_TEXT := "Notice board: {board}"
const EDITOR_REQUIRED: PackedStringArray = ["board"]
const MENU := "res://addons/godot_jrpg/nodes/ui/menu/board/menu_board.tscn"

@export var board: QuestBoard

static func create(_board: QuestBoard) -> CommandOpenBoard:
	var cmd := CommandOpenBoard.new()
	cmd.board = _board
	return cmd

func execute(_context: CommandContext) -> void:
	var instance := (load(MENU) as PackedScene).instantiate() as MenuBoard
	instance.board = board
	await EventRunner.show_menu(instance)
