## Offers a night at an inn: the party pays, and wakes up healed.
##
## In the texts, [code]{price}[/code] is the price and [code]{money}[/code] the name of the money. "Name: text"
## says who talks. An empty one is skipped.
class_name CommandStayAtInn extends Command

const EDITOR_MENU := "Party/Stay at an inn"
const EDITOR_TEXT := "Inn for {price} money"

## How long the screen stays dark, in seconds.
const NIGHT_TIME := 3.5

## 0 is free.
@export var price: int = 10
## The hour of the next morning when they wake up. -1 leaves the time as it was.
@export_range(-1, 23) var wakes_at: int = -1
@export_group("Texts")
@export_multiline var question: String = "A night costs {price} {money}. Will you stay?"
@export var yes: String = "Yes"
@export var no: String = "No"
@export_multiline var after_yes: String = ""
@export_multiline var after_no: String = ""
@export_multiline var too_expensive: String = "You don't have enough {money}."

func execute(context: CommandContext) -> void:
	if await CommandShowChoices.ask(fill(question), [tr(yes), tr(no)]) != 0:
		await say(after_no, context)
		return
	if GameManager.party.money < price:
		await say(too_expensive, context)
		return
	GameManager.party.remove_money(price)
	await say(after_yes, context)
	await sleep(wakes_at, context)
	await Fade.fade_in(1.0).finished

## The screen goes dark, and everybody is healed. With the hour -1 the time stays as it was.
static func sleep(hour: int, context: CommandContext) -> void:
	await Fade.fade_out(1.0).finished
	await CommandHealParty.new().execute(context)
	if hour >= 0:
		GameManager.clock.go_to(hour)
	# Its end is heard while they wake up.
	Audio.play_jingle(Audio.sounds.inn)
	await CommandWait.create(NIGHT_TIME).execute(context)

func say(text: String, context: CommandContext) -> void:
	if text:
		await CommandShowMessage.create(fill(text)).execute(context)

func fill(text: String) -> String:
	return tr(text).format({price = price, money = GameManager.money_name})
