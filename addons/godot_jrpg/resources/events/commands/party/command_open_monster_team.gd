## Shows the monsters that joined, where the player chooses the ones that fight. See [MonsterTeam].
class_name CommandOpenMonsterTeam extends Command

const EDITOR_MENU := "Party/Choose the monster team"
const EDITOR_TEXT := "Choose the monster team"
const MENU := "res://addons/godot_jrpg/nodes/ui/menu/monster_team/menu_monster_team.tscn"

func execute(_context: CommandContext) -> void:
	await EventRunner.show_menu((load(MENU) as PackedScene).instantiate())
