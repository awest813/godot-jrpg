## The monsters that joined the player. See [MonsterTeam].
class_name ConditionMonsterTeam extends Condition

const EDITOR_TEXT := "monsters that joined: {amount} or more[ {monster}]"

## This one. Without it, it counts all of them.
@export var monster: TeamMonster
@export_range(1, 99) var amount: int = 1

func is_met() -> bool:
	return get_progress().x >= get_progress().y

func get_progress() -> Vector2i:
	if monster:
		return Vector2i(1 if GameManager.monster_team.has(monster) else 0, 1)
	return Vector2i(mini(GameManager.monster_team.get_count(), amount), amount)
