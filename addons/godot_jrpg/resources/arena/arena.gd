## A place where the party fights for a rank and a prize, like the one of Dragon Quest VIII. Each [ArenaRank] opens when the one
## before was won. Losing there is not the end of the game. [CommandOpenArena] shows it.
##
## A rank that was won is remembered in the switch [code]arena/<name of the file>/<its place in the list, from 1>[/code], so
## anything else can ask for it. New ranks go at the end, or old saves have the wrong ones.
class_name Arena extends Resource

enum State {OPEN, WON, CLOSED}
## Who fights there.
enum Fighters {
	PARTY,
	## The [MonsterTeam] of the player, which fights alone.
	MONSTERS,
}

@export var display_name: String = "Arena"
@export var fighters: Fighters = Fighters.PARTY
@export var ranks: Array[ArenaRank] = []

func get_switch(rank: ArenaRank) -> String:
	return "arena/%s/%d" % [resource_path.get_file().get_basename(), ranks.find(rank) + 1]

func get_state(rank: ArenaRank) -> State:
	if GameManager.get_switch(get_switch(rank)):
		return State.WON
	var before := get_before(rank)
	if before and get_state(before) != State.WON or rank.condition and not rank.condition.is_met():
		return State.CLOSED
	return State.OPEN

## The one to win first, or null.
func get_before(rank: ArenaRank) -> ArenaRank:
	var place := ranks.find(rank)
	return ranks[place - 1] if place > 0 else null

func is_for_monsters() -> bool:
	return fighters == Fighters.MONSTERS

## Whether there is somebody to fight.
func has_fighters() -> bool:
	return not is_for_monsters() or not GameManager.monster_team.fighters.is_empty()

func can_enter(rank: ArenaRank, party: Party) -> bool:
	return get_state(rank) != State.CLOSED and rank.battles.size() > 0 and party.money >= rank.fee and has_fighters()

## Takes the money. Returns whether the party is in.
func enter(rank: ArenaRank, party: Party) -> bool:
	if not can_enter(rank, party):
		return false
	party.remove_money(rank.fee)
	return true

## Between two battles. The fallen already got up with 1 HP, unless [member BattleRules.fallen_recover] is off: then they stay down.
func rest(rank: ArenaRank, party: Party) -> void:
	for player in party.get_members():
		if player.is_alive():
			player.current_hp = mini(player.current_hp + ceili(player.get_max_hp() * rank.rest), player.get_max_hp())
			player.current_mp = mini(player.current_mp + ceili(player.get_max_mp() * rank.rest), player.get_max_mp())

## Gives the prize, and returns what it was.
func win(rank: ArenaRank, party: Party) -> PackedStringArray:
	var is_first := get_state(rank) != State.WON
	if is_first and rank.prize:
		party.inventory.add_item(rank.prize, 1)
	party.add_money(rank.money if is_first else rank.again_money)
	party.add_tokens(rank.tokens if is_first else rank.again_tokens)
	GameManager.set_switch(get_switch(rank))
	return rank.get_prize_texts(is_first)
