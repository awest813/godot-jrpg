## Takes things or money from the party, without telling the player. It takes what there is, so ask first with
## [ConditionHasStuff].
class_name CommandTake extends Command

const EDITOR_MENU := "Party/Take items or money"
const EDITOR_TEXT := "Take[ {stuff} x{amount}][ {money} money][ {tokens} tokens]"

@export var stuff: Stuff
@export var amount: int = 1
@export var money: int = 0
@export var tokens: int = 0

func execute(_context: CommandContext) -> void:
	if stuff:
		GameManager.party.inventory.remove_item(stuff, amount)
	GameManager.party.money = maxi(GameManager.party.money - money, 0)
	GameManager.party.add_tokens(-tokens)
