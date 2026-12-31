## Shows the ranks of an [Arena], and plays the battles of the one that the player chooses. A defeat only ends the rank.
class_name CommandOpenArena extends Command

const EDITOR_MENU := "Battle/Open an arena"
const EDITOR_TEXT := "Arena: {arena}"
const EDITOR_REQUIRED: PackedStringArray = ["arena"]
const MENU := "res://addons/godot_jrpg/nodes/ui/menu/arena/menu_arena.tscn"

@export var arena: Arena
## Who announces the battles, like in a [TalkLine].
@export var speaker: String

static func create(_arena: Arena, _speaker: String = "") -> CommandOpenArena:
	var cmd := CommandOpenArena.new()
	cmd.arena = _arena
	cmd.speaker = _speaker
	return cmd

func execute(context: CommandContext) -> void:
	var menu := (load(MENU) as PackedScene).instantiate() as MenuArena
	menu.arena = arena
	var chosen: Array[ArenaRank] = []
	menu.rank_chosen.connect(func(rank: ArenaRank): chosen.append(rank))
	await EventRunner.show_menu(menu)
	if chosen and arena.enter(chosen[0], GameManager.party):
		await fight(chosen[0], context)

func fight(rank: ArenaRank, context: CommandContext) -> void:
	var is_for_monsters := arena.is_for_monsters()
	# The same ones in all the rounds, with what is left of them.
	var team: Party = GameManager.monster_team.create_party() if is_for_monsters else null
	var party: Party = team if team else GameManager.party
	var grown: Array[TeamMonster] = []
	var count := rank.battles.size()
	for i in count:
		await say(tr("Round %d of %d! In the ring: %s!") % [i + 1, count, rank.get_enemy_text(i)])
		var result: BattleEngine.Result = await SceneFlow.start_battle(rank.battles[i], BattleEngine.Opening.NORMAL, true, team)
		if result != BattleEngine.Result.VICTORY:
			if not is_for_monsters:
				await CommandHealParty.new().execute(context)
			await say(tr("And they are down! Carry them out, and patch them up. Better luck next time!")
					if result == BattleEngine.Result.DEFEAT else tr("They ran! In the ring, that is a defeat."))
			await show_grown(grown, context)
			return
		if is_for_monsters:
			for monster: TeamMonster in GameManager.monster_team.add_victory():
				if not grown.has(monster):
					grown.append(monster)
		if i == count - 1:
			break
		arena.rest(rank, party)
		var question := TalkLine.create(speaker, tr("Round %d is yours. Catch your breath! Do you go on?") % (i + 1)).to_script_line()
		if await CommandShowChoices.ask(question, [tr("Next round!"), tr("We give up")]) != 0:
			await say(tr("A wise head keeps its helmet. Come back when you are ready."))
			await show_grown(grown, context)
			return
	Audio.play_jingle(Audio.sounds.quest_done)
	var prizes := arena.win(rank, GameManager.party)
	if not is_for_monsters:
		await CommandHealParty.new().execute(context)
	await say(tr("We have a winner! %s goes to them!") % tr(rank.display_name))
	if prizes:
		await CommandShowMessage.create(tr("Your prize: %s!") % ", ".join(prizes)).execute(context)
	await show_grown(grown, context)

## They grow with each round, but only show it in the next rank.
func show_grown(grown: Array[TeamMonster], context: CommandContext) -> void:
	if grown.is_empty():
		return
	Audio.play_jingle(Audio.sounds.level_up)
	await CommandShowMessage.create("\n".join(grown.map(func(monster: TeamMonster):
		return tr("%s reached level %d!") % [tr(monster.get_title()), GameManager.monster_team.get_level(monster)]))).execute(context)

func say(text: String) -> void:
	var lines: Array[TalkLine] = [TalkLine.create(speaker, text)]
	await CommandStartDialogue.show_dialogue(TalkLine.make_dialogue(lines), "start")
