## Stealing from an [NPC3D]: the player sees what they carry and how likely each thing is, and chooses. It is easier from
## behind and by night. Who notices it doesn't let the party come near their pockets until the next day.
class_name Pickpocket extends RefCounted

const ACTION := &"steal"
const BEHIND_RATE := 1.5
const NIGHT_RATE := 1.25
## Nothing is ever sure, or impossible.
const LEAST := 0.05
const MOST := 0.95
const CAUGHT_TIME := 1.6

var npc: NPC3D
var thief: Player
var is_behind: bool = false

func _init(_npc: NPC3D, _thief: Player, player: Node3D = null) -> void:
	npc = _npc
	thief = _thief
	is_behind = player != null and is_back_turned(player.global_position)

## Whether they look the other way from this point.
func is_back_turned(point: Vector3) -> bool:
	if npc.visual == null:
		return false
	var way := point - npc.global_position
	way.y = 0.0
	return way.normalized().dot(npc.visual.global_basis.z.normalized()) < -0.2

func get_chance(loot: Loot) -> float:
	var rate := thief.trait_aggregator.get_steal_rate() * (BEHIND_RATE if is_behind else 1.0) \
			* (NIGHT_RATE if GameManager.clock.is_night() else 1.0)
	return clampf(loot.chance * rate, LEAST, MOST)

## [param roll] is what decides, from 0 to 1.
func run(context: CommandContext, roll: float = randf()) -> void:
	var things := npc.get_pockets()
	var question := tr("They don't see %s. What to take?") if is_behind else tr("What will %s take?")
	var answers := things.map(func(loot: Loot): return "%s   %d%%" % [tr(loot.item.display_name), roundi(get_chance(loot) * 100.0)])
	var answer := await CommandShowChoices.ask(question % tr(thief.name), answers + [tr("Nothing")])
	if answer < 0 or answer >= things.size():
		return
	var loot := things[answer]
	if roll < get_chance(loot):
		npc.empty_pocket(loot)
		await CommandGive.create(loot.item).execute(context)
	else:
		await be_caught(context)

func be_caught(context: CommandContext) -> void:
	npc.notice_thief()
	if npc.bond:
		GameManager.bonds.add_points(npc.bond, GameManager.bond_book.caught_points)
	Audio.play_sfx(Audio.sounds.denied)
	if npc.visual:
		var player := npc.get_tree().get_first_node_in_group("player") as Node3D
		if player:
			npc.turn_to(player)
		Emote3D.show_on(npc.visual, &"anger", CAUGHT_TIME)
	var line := TalkLine.create(npc.get_speaker_name(), tr(npc.caught_text))
	var lines: Array[TalkLine] = [line]
	await CommandTalk.create(lines).execute(context)
	if npc.caught_commands:
		await EventRunner.run_in(npc.caught_commands, context)
