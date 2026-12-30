## Enemies that the party has beaten since the start of the game. See [MonsterLog].
class_name ConditionBeaten extends Condition

const EDITOR_TEXT := "monsters beaten: {amount} or more[ {enemy}]"

## Which one. Without it, it counts how many different monsters of the [MonsterBook] they beat.
@export var enemy: Enemy
@export_range(1, 999) var amount: int = 1

func is_met() -> bool:
	return get_progress().x >= amount

func get_progress() -> Vector2i:
	var book := GameManager.monster_book
	var beaten := GameManager.monsters.get_beaten(enemy) if enemy else book.get_beaten(GameManager.monsters).size() if book else 0
	return Vector2i(mini(beaten, amount), amount)
