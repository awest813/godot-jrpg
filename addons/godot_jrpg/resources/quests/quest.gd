## Something that the player can do, with steps that go one after the other. [CommandQuest] starts it, and the
## [QuestLog] of the game knows how far it is.
class_name Quest extends Resource

@export var display_name: String
@export_multiline var description: String
## Who asked for it.
@export var giver: String
## The other ones are listed after it.
@export var is_main: bool = false
@export var steps: Array[QuestStep] = []

@export_group("Rewards")
@export var money: int = 0
## For each one in the party.
@export var xp: int = 0
@export var items: Dictionary[Stuff, int] = {}

func get_reward_text() -> String:
	var parts: PackedStringArray = []
	if money:
		parts.append("%d %s" % [money, GameManager.money_name])
	if xp:
		parts.append("%d %s" % [xp, tr("XP")])
	for stuff in items:
		parts.append(tr(stuff.display_name) if items[stuff] == 1 else "%s x%d" % [tr(stuff.display_name), items[stuff]])
	return ", ".join(parts)

func give_rewards(party: Party) -> void:
	party.add_money(money)
	for stuff in items:
		party.inventory.add_item(stuff, items[stuff])
	if xp:
		for player in party.get_members():
			if not player.trait_aggregator.has_trait_no_xp():
				player.add_xp(xp)
