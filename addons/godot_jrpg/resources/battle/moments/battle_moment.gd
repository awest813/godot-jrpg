## Something that happens once in the middle of a battle: a boss talks, calls for help or shows its real strength.
##
## Everything in it is optional. The lines go first, then the enemies arrive, and the skill is last.
class_name BattleMoment extends Resource

enum When {
	THERE, ## As soon as the enemy is there: when the battle starts, or when it arrives.
	TURNS, ## After [member turns] turns of the enemy.
	HP, ## When it has [member hp] or less.
	ALONE, ## When no other enemy stands.
	FALLS, ## When it is defeated. It talks before it disappears.
}

## Who it is about, and who does the skill. Empty is any of the enemies.
@export var enemy: Enemy
@export var when: BattleMoment.When = BattleMoment.When.HP
## The part of its HP: 0.5 is half.
@export_range(0.05, 1.0, 0.05) var hp: float = 0.5
@export_range(1, 50) var turns: int = 3

@export_group("What happens")
@export var lines: Array[TalkLine] = []
@export var music: Music
## They take the places of who fell, or stand beside the others.
@export var arrivals: Array[EnemySettings] = []
## It does this at once, without waiting for its turn. It doesn't have to know it, or have the MP.
@export var skill: Skill

func is_about(_enemy: Enemy, file: Enemy) -> bool:
	return enemy == null or enemy == file or enemy == _enemy

## Someone who can't act does nothing special until they can.
func is_now(_enemy: Enemy, own_turns: int, enemies_left: int) -> bool:
	if not _enemy.is_alive() or _enemy.is_stunned():
		return false
	match when:
		When.THERE: return true
		When.TURNS: return own_turns >= turns
		When.HP: return _enemy.current_hp <= _enemy.get_max_hp() * hp
		When.ALONE: return enemies_left == 1
	return false
