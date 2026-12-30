## A machine or a table where the player plays a [HallGame] with tokens.
class_name GameTable3D extends MapEvent3D

@export var game: HallGame

func get_commands() -> CommandList:
	if commands and commands.commands:
		return commands
	var list := CommandList.new()
	if game:
		var play := CommandPlayGame.new()
		play.game = game
		list.commands.append(play)
	return list
