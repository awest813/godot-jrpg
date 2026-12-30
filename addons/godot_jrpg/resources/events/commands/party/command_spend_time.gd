## A moment with someone: a gift, what they wanted to say, or what the hero feels. See [Bond].
##
## Use it in the event of a person. The members of the party have it at every camp.
class_name CommandSpendTime extends Command

const EDITOR_MENU := "Party/Spend time with someone"
const EDITOR_TEXT := "Spend time with {bond}"
const EDITOR_REQUIRED: PackedStringArray = ["bond"]
const EMOTES: Dictionary[Bond.Taste, StringName] = {Bond.Taste.LOVES: &"love", Bond.Taste.LIKES: &"song", Bond.Taste.DOESN_T_MIND: &"", Bond.Taste.DISLIKES: &"silence"}

@export var bond: Bond

## Where they decided to go, or null.
var outing: Outing
## Whoever runs this takes them there.
var waits_to_go: bool = false

static func create(_bond: Bond) -> CommandSpendTime:
	var cmd := CommandSpendTime.new()
	cmd.bond = _bond
	return cmd

func execute(context: CommandContext) -> void:
	var bonds: BondLog = GameManager.bonds
	bonds.meet(bond)
	var options := {}
	while true:
		options.clear()
		if bonds.is_ready(bond):
			options[tr("What is on your mind?")] = listen
		if bonds.can_confess(bond):
			options[tr("There's something I want to tell you.")] = confess
		if get_gifts():
			options[tr("I have something for you.") if bonds.can_give(bond, GameManager.clock.day) else tr("(Another gift can wait until tomorrow.)")] = give
		if bonds.get_outings(bond):
			options[tr("Shall we go somewhere?") if bonds.can_go_out(bond, GameManager.clock.day) else tr("(You were out together today.)")] = choose_outing
		options[tr("See you later.")] = Callable()
		var question := TalkLine.create(bond.get_person(), tr(bond.greeting)).to_script_line()
		var answer := await CommandShowChoices.ask(question, options.keys())
		var action: Callable = options.values()[answer] if answer >= 0 else Callable()
		if not action.is_valid():
			return
		await action.call(context)
		if outing:
			if not waits_to_go:
				await CommandGoOut.create(bond, outing).execute(context)
			return

func choose_outing(_context: CommandContext) -> void:
	var bonds: BondLog = GameManager.bonds
	if not bonds.can_go_out(bond, GameManager.clock.day):
		return
	var outings := bonds.get_outings(bond)
	var texts := outings.map(func(place: Outing): return tr(place.display_name) + ("" if bonds.has_gone(bond, place) else tr(" (new)")))
	var answer := await CommandShowChoices.ask(tr("Where will you go?"), texts + [tr("Not today")])
	if answer >= 0 and answer < outings.size():
		outing = outings[answer]

## What the party carries that someone likes or not.
func get_gifts() -> Array[Stuff]:
	var result: Array[Stuff] = []
	var bonds: BondLog = GameManager.bonds
	var inventory: Inventory = GameManager.party.inventory
	for stuff: Stuff in inventory.items.keys() + inventory.equippables.keys():
		if bonds.book.is_gift(stuff) and not stuff.is_key:
			result.append(stuff)
	return result

func listen(context: CommandContext) -> void:
	var bonds: BondLog = GameManager.bonds
	var scene := bonds.get_next_level(bond).scene
	await EventRunner.run_in(scene, context)
	bonds.raise(bond)
	bonds.apply_to(GameManager.party)
	await CommandChangeBond.show_level(bond, context)

func confess(context: CommandContext) -> void:
	var bonds: BondLog = GameManager.bonds
	await EventRunner.run_in(bond.romance_scene, context)
	bonds.set_sweetheart(bond)
	bonds.apply_to(GameManager.party)
	await CommandChangeBond.show_level(bond, context, true)

func give(context: CommandContext) -> void:
	var bonds: BondLog = GameManager.bonds
	if not bonds.can_give(bond, GameManager.clock.day):
		return
	var gifts := get_gifts()
	var known := bonds.find(bond).tastes
	var texts := gifts.map(func(stuff: Stuff): return tr(stuff.display_name) + get_mark(known, stuff))
	var answer := await CommandShowChoices.ask(tr("What will you give?"), texts + [tr("Nothing")])
	if answer < 0 or answer >= gifts.size():
		return
	var level := bonds.get_level(bond)
	var stuff := gifts[answer]
	GameManager.party.inventory.remove_item(stuff)
	var taste := bonds.give(bond, stuff, GameManager.clock.day)
	bonds.apply_to(GameManager.party)
	if taste > Bond.Taste.DOESN_T_MIND:
		Audio.play_sfx(Audio.sounds.gift)
	var lines: Array[TalkLine] = [TalkLine.create(bond.get_person(), tr(bond.get_reply(taste)), &"", &"", EMOTES[taste])]
	await CommandTalk.create(lines).execute(context)
	if bonds.get_level(bond) > level:
		await CommandChangeBond.show_level(bond, context)

## What they said about it the last time.
static func get_mark(known: Dictionary[String, int], stuff: Stuff) -> String:
	match known.get(MonsterLog.get_file(stuff), Bond.Taste.DOESN_T_MIND):
		Bond.Taste.LOVES:
			return "  ♥♥"
		Bond.Taste.LIKES:
			return "  ♥"
		Bond.Taste.DISLIKES:
			return "  ✗"
	return ""
