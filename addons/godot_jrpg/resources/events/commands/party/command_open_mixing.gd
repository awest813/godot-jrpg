## Opens the menu where the party mixes, forges or cooks things, and waits until the player leaves it. A [Dish] is eaten
## when the menu closes.
class_name CommandOpenMixing extends Command

const EDITOR_MENU := "Party/Mix ingredients"
const EDITOR_TEXT := "{work}: {title}"

const RESULT_TEXTS: Dictionary[CookTiming.Result, String] = {CookTiming.Result.POOR: "A bit burnt, but nobody complains.", CookTiming.Result.GOOD: "It smells wonderful.", CookTiming.Result.PERFECT: "Cooked to perfection!"}
const TASTE_TEXTS: Dictionary[Bond.Taste, String] = {Bond.Taste.LOVES: "This! This is my favourite. Is there more?", Bond.Taste.LIKES: "Mm. That's really good.", Bond.Taste.DISLIKES: "It's... very filling."}

@export var title: String = "Cauldron"
## What can be done here: only the recipes of this kind are there.
@export var work: Recipe.Work = Recipe.Work.MIXING
## At a forge, the part of its price that making something better costs, for each "+".
@export_range(0.0, 5.0, 0.05) var improve_rate: float = 0.5
## Only these can be made here, once they are known. Empty is every one that the party knows.
@export var recipes: Array[Recipe] = []
@export var menu: PackedScene = preload("res://addons/godot_jrpg/nodes/ui/menu/mixing/menu_mixing.tscn")

func execute(context: CommandContext) -> void:
	var instance := menu.instantiate() as MenuMixing
	instance.title_text = title
	instance.allowed = recipes
	instance.work = work
	instance.improve_rate = improve_rate
	await EventRunner.show_menu(instance)
	if instance.meal:
		await eat(instance.meal, instance.meal_timing, context)

## Everybody eats, and says what they think of it. The first meal of a day brings them closer.
static func eat(dish: Dish, timing: CookTiming.Result, context: CommandContext) -> void:
	var party: Party = GameManager.party
	var bonds: BondLog = GameManager.bonds
	var is_first := party.meal_day != GameManager.clock.day
	party.eat(dish, CookTiming.get_extra(timing))
	party.meal_day = GameManager.clock.day
	bonds.apply_to(party)
	Audio.play_jingle(Audio.sounds.mixed)
	var text := String(TranslationServer.translate(RESULT_TEXTS[timing])) + " " + TranslationServer.translate(dish.meal_description) + "\n"
	text += TranslationServer.translate("It helps for %d battles.") % party.meal_battles
	await CommandShowMessage.create(text).execute(context)
	if not is_first:
		return
	for member in party.get_members():
		var bond := bonds.find_bond(member)
		var taste := bond.get_taste(dish) if bond and not bonds.is_hero(member) else Bond.Taste.DOESN_T_MIND
		if taste == Bond.Taste.DOESN_T_MIND:
			continue
		bonds.add_points(bond, taste)
		bonds.meet(bond).tastes[dish.resource_path] = taste
		var lines: Array[TalkLine] = [TalkLine.create(member.name, TranslationServer.translate(TASTE_TEXTS[taste]), &"", &"", CommandSpendTime.EMOTES[taste])]
		await CommandTalk.create(lines).execute(context)
