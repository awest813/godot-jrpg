## One rank of an [Arena]: battles in a row, with only a short rest between them.
class_name ArenaRank extends Resource

const EDITOR_TEXT := "{display_name}: {battles}"

@export var display_name: String = "Rank"
@export_multiline var description: String = ""
## In this order. What can be escaped would end the rank, so turn that off in them.
@export var battles: Array[BattleSettings] = []
## What the party gets back after each battle, as a part of its HP and MP.
@export_range(0.0, 1.0, 0.05) var rest: float = 0.25
## In money. It is paid each time, and never given back.
@export_range(0, 100000) var fee: int = 0
## Besides having won the rank before. Empty is always.
@export var condition: Condition
@export_group("Prizes")
## Only the first time.
@export var prize: Stuff
@export var money: int = 0
@export var tokens: int = 0
## Every other time.
@export var again_money: int = 0
@export var again_tokens: int = 0

func get_prize_texts(is_first: bool) -> PackedStringArray:
	var found: PackedStringArray = []
	if is_first and prize:
		found.append(tr(prize.display_name))
	var coins := money if is_first else again_money
	if coins > 0:
		found.append("%d %s" % [coins, tr(GameManager.money_name)])
	var amount := tokens if is_first else again_tokens
	if amount > 0:
		found.append(Shop.name_tokens(amount))
	return found

## Who is in a battle, like "Skeleton x2, Bone Thief". With [param hides_unknown], the ones that the player never met are "???".
func get_enemy_text(battle: int, hides_unknown: bool = false) -> String:
	var names: Dictionary[String, int] = {}
	for entry in battles[battle].enemies:
		var is_hidden := hides_unknown and not GameManager.monsters.is_known(entry.enemy)
		var title := "???" if is_hidden else tr(entry.nickname if entry.nickname else entry.enemy.name)
		names[title] = names.get(title, 0) + 1
	return ", ".join(names.keys().map(func(title: String): return title if names[title] == 1 or title == "???" else "%s x%d" % [title, names[title]]))
