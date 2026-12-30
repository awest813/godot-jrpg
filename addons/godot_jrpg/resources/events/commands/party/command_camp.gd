## The party sits around the fire, and the player chooses what to do there until they leave or sleep.
##
## [code]nodes/events/campfire_3d.tscn[/code] has a fire with its places to sit. See [CampScene3D].
class_name CommandCamp extends Command

const EDITOR_MENU := "Party/Make camp"
const EDITOR_TEXT := "Make camp"
const FADE_TIME := 0.5

@export_multiline var question: String = "The fire crackles softly."
@export_group("Rest")
## They can sleep until this hour. -1 doesn't offer it. When it offers neither, sleeping doesn't change the time.
@export_range(-1, 23) var morning: int = 7
@export_range(-1, 23) var evening: int = 19
@export_multiline var after_rest: String = "Everybody feels rested."
@export_group("Around the fire")
## What they say here, before what they say on the map and anywhere.
@export var talks: PartyTalkList
@export var can_mix: bool = true
@export var can_cook: bool = true
## Only these can be made here, once they are known. Empty is every one that the party knows.
@export var recipes: Array[Recipe] = []

## Something that the player can choose.
class Option extends RefCounted:
	var text: String
	## Returns whether they leave the camp after it.
	var action: Callable

	func _init(_text: String, _action: Callable) -> void:
		text = _text
		action = _action

func execute(context: CommandContext) -> void:
	var map := SceneFlow.get_active_scene() as Map3D
	var scene: CampScene3D = null
	if map and is_instance_valid(context.source) and context.source is Node3D:
		await Fade.fade_out(FADE_TIME).finished
		scene = CampScene3D.new(map, context.source)
		map.add_child(scene)
		await Fade.fade_in(FADE_TIME).finished
	var last: PartyTalk = null
	var is_over := false
	while not is_over:
		var options := get_options(context, scene, last)
		var answer := await CommandShowChoices.ask(tr(question), options.map(func(option: Option): return option.text))
		if answer < 0:
			break
		var result: Variant = await options[answer].action.call()
		if result is PartyTalk:
			last = result
		else:
			is_over = result
	# After sleeping, it is already gone.
	if is_instance_valid(scene) and not scene.is_queued_for_deletion():
		await Fade.fade_out(FADE_TIME).finished
		scene.free()
		await Fade.fade_in(FADE_TIME).finished

func get_options(context: CommandContext, scene: CampScene3D, last: PartyTalk) -> Array[Option]:
	var options: Array[Option] = []
	if morning >= 0:
		options.append(Option.new(tr("Rest until morning"), sleep.bind(morning, context, scene)))
	if evening >= 0:
		options.append(Option.new(tr("Rest until evening"), sleep.bind(evening, context, scene)))
	if options.is_empty():
		options.append(Option.new(tr("Rest"), sleep.bind(-1, context, scene)))
	var next := PartyTalkList.find_next(get_talks(), last)
	if next:
		options.append(Option.new(tr("Talk (something new)") if next.is_new() else tr("Talk"), talk.bind(next, context)))
	if can_cook and knows(Recipe.Work.COOKING):
		options.append(Option.new(tr("Cook"), make.bind(Recipe.Work.COOKING, context)))
	if can_mix and knows(Recipe.Work.MIXING):
		options.append(Option.new(tr("Mix ingredients"), make.bind(Recipe.Work.MIXING, context)))
	if GameManager.bonds.get_known().any(is_here):
		options.append(Option.new(tr("Sit with someone (they have something to say)") if GameManager.bonds.get_known().filter(is_here).any(GameManager.bonds.is_ready)
				else tr("Sit with someone"), sit_with_someone.bind(context, scene)))
	options.append(Option.new(tr("Leave"), func(): return true))
	return options

func get_talks() -> Array[PartyTalk]:
	var found: Array[PartyTalk] = []
	if talks:
		found.append_array(talks.get_available())
	var map := SceneFlow.get_active_scene() as Map3D
	if map:
		found.append_array(map.get_party_talks())
	return found

func sleep(hour: int, context: CommandContext, scene: CampScene3D) -> bool:
	await CommandStayAtInn.sleep(hour, context)
	if scene:
		scene.free()
	await Fade.fade_in(1.0).finished
	if after_rest:
		await CommandShowMessage.create(tr(after_rest)).execute(context)
	return true

func talk(next: PartyTalk, context: CommandContext) -> PartyTalk:
	GameManager.set_switch(next.get_switch_name())
	await CommandTalk.create(next.lines).execute(context)
	return next

## Only the members who are here, and not the ones that the hero knows from somewhere else.
func is_here(bond: Bond) -> bool:
	return bond.player != null and GameManager.party.find_member(bond.player) != null

## Going somewhere with them ends the camp.
func sit_with_someone(context: CommandContext, scene: CampScene3D) -> bool:
	var bonds: Array[Bond] = GameManager.bonds.get_known().filter(is_here)
	var names := bonds.map(func(bond: Bond): return tr(bond.get_person()) + (" (!)" if GameManager.bonds.is_ready(bond) else ""))
	var answer := await CommandShowChoices.ask(tr("Who will you sit with?"), names + [tr("Nobody")])
	if answer >= 0 and answer < bonds.size():
		var command := CommandSpendTime.create(bonds[answer])
		command.waits_to_go = true
		await command.execute(context)
		if command.outing:
			await Fade.fade_out(FADE_TIME).finished
			if scene:
				scene.free()
			await CommandGoOut.create(bonds[answer], command.outing).execute(context)
			return true
	return false

func knows(work: Recipe.Work) -> bool:
	return GameManager.party.recipes.any(func(recipe: Recipe): return recipe.work == work and (recipes.is_empty() or recipes.has(recipe)))

func make(work: Recipe.Work, context: CommandContext) -> bool:
	var command := CommandOpenMixing.new()
	command.work = work
	command.title = "Campfire"
	command.recipes = recipes
	await command.execute(context)
	return false
