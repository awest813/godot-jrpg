## Plays a [HallGame] with the tokens of the party, and waits until the player leaves it.
class_name CommandPlayGame extends Command

const EDITOR_MENU := "Party/Play for tokens"
const EDITOR_TEXT := "Play: {game}"
const EDITOR_REQUIRED: PackedStringArray = ["game"]

@export var game: HallGame

func execute(context: CommandContext) -> void:
	if GameManager.party.tokens < game.get_lowest_bet():
		Audio.play_sfx(Audio.sounds.denied)
		await CommandShowMessage.create(tr("You need %s to play.") % Shop.name_tokens(game.get_lowest_bet())).execute(context)
		return
	var menu := (load(game.get_menu()) as PackedScene).instantiate() as Control
	menu.set("game", game)
	await EventRunner.show_menu(menu)
