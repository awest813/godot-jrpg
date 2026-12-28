## What the party carries. Something that is being worn doesn't count.
class_name ConditionHasStuff extends Condition

const EDITOR_TEXT := "the party has[ {stuff} x{amount}][ {money} money]"

@export var stuff: Stuff
@export var amount: int = 1
@export var money: int = 0

func is_met() -> bool:
	return GameManager.party.money >= money and (stuff == null or GameManager.party.inventory.get_amount(stuff) >= amount)

func get_progress() -> Vector2i:
	return Vector2i(GameManager.party.inventory.get_amount(stuff), amount) if stuff else Vector2i(GameManager.party.money, money)
