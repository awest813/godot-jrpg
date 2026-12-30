## Someone sells tokens for the games. Nobody gives money for them.
class_name CommandBuyTokens extends Command

const EDITOR_MENU := "Party/Sell tokens"
const EDITOR_TEXT := "Tokens for {price} money each"
const AMOUNTS: Array[int] = [10, 50, 100, 500]

## For each token.
@export_range(1, 10000) var price: int = 10
## Who sells them, like in a [TalkLine].
@export var speaker: String

func execute(context: CommandContext) -> void:
	var party: Party = GameManager.party
	var amounts := AMOUNTS.filter(func(amount: int): return party.money >= amount * price)
	if amounts.is_empty():
		await say(tr("A token is %d %s, and I sell ten or more. Come back with a heavier purse.") % [price, tr(GameManager.money_name)], context)
		return
	var answers: Array[String] = []
	for amount: int in amounts:
		answers.append(tr("%s for %d %s") % [Shop.name_tokens(amount), amount * price, tr(GameManager.money_name)])
	answers.append(tr("No, thanks"))
	var question := tr("You have %d %s and %s. How many do you want?") % [party.money, tr(GameManager.money_name), Shop.name_tokens(party.tokens)]
	var answer := await CommandShowChoices.ask(TalkLine.create(speaker, question).to_script_line(), answers)
	if answer < 0 or answer >= amounts.size():
		return
	party.remove_money(amounts[answer] * price)
	party.add_tokens(amounts[answer])
	Audio.play_sfx(Audio.sounds.tokens)
	await say(tr("Here you are. May they multiply!"), context)

func say(text: String, _context: CommandContext) -> void:
	var lines: Array[TalkLine] = [TalkLine.create(speaker, text)]
	await CommandStartDialogue.show_dialogue(TalkLine.make_dialogue(lines), "start")
