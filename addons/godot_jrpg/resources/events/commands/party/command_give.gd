## Gives things or money to the party and tells the player.
class_name CommandGive extends Command

const EDITOR_MENU := "Party/Give items or money"
const EDITOR_TEXT := "Give[ {stuff} x{amount}][ {money} money][ {tokens} tokens]"

@export var stuff: Stuff
@export var amount: int = 1
@export var money: int = 0
## For the games of a hall.
@export var tokens: int = 0

static func create(_stuff: Stuff, _amount: int = 1, _money: int = 0) -> CommandGive:
	var cmd := CommandGive.new()
	cmd.stuff = _stuff
	cmd.amount = _amount
	cmd.money = _money
	return cmd

func execute(context: CommandContext) -> void:
	var found: PackedStringArray = []
	if stuff:
		GameManager.party.inventory.add_item(stuff, amount)
		found.append(tr(stuff.display_name) if amount == 1 else "%s x%d" % [tr(stuff.display_name), amount])
	if money:
		GameManager.party.add_money(money)
		found.append("%d %s" % [money, GameManager.money_name])
	if tokens:
		GameManager.party.add_tokens(tokens)
		found.append(Shop.name_tokens(tokens))
	if found:
		Audio.play_jingle(Audio.sounds.item_found)
		await CommandShowMessage.create(tr("Found: %s!") % ", ".join(found)).execute(context)
