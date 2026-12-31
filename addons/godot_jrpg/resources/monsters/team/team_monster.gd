## A monster that can join the player, like the ones that Dragon Quest VIII recruits. [member enemy] is its body, its strength
## and its way of fighting, so it needs nothing else. [CommandRecruitMonster] offers it, and [MonsterTeam] has the ones that joined.
class_name TeamMonster extends Resource

const EDITOR_REQUIRED: PackedStringArray = ["enemy"]

## Its own name.
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var enemy: Enemy
## How it fights in the team. Empty is like the enemy.
@export var brain: Brain
## What it does with others when all of them are in the team. It is enough that one of them has it here.
@export var team_skills: Array[TeamSkill] = []
@export_group("Levels")
## A new level needs one more victory than the one before.
@export_range(1, 99) var max_level: int = 10
## What each level adds, as a part of what it has at level 1.
@export_range(0.0, 1.0, 0.01) var growth: float = 0.08

## Its own one, or the one of its kind.
func get_title() -> String:
	return display_name if display_name or enemy == null else enemy.name

## The victories that a level needs since it joined: 0, 1, 3, 6, 10...
static func get_wins_for(level: int) -> int:
	return level * (level - 1) / 2

func get_level(wins: int) -> int:
	var level := 1
	while level < max_level and wins >= get_wins_for(level + 1):
		level += 1
	return level

## The monster as someone of the player's side, with all its HP. A battle takes it like any other [Player].
func create_fighter(level: int) -> Player:
	var fighter := Player.new()
	fighter.name = get_title()
	# The kind: what they do together asks for it.
	fighter.definition_path = enemy.resource_path
	fighter.description = description
	fighter.face = enemy.face
	fighter.visual = enemy.visual
	fighter.level = level
	fighter.stats = enemy.stats.create_draft()
	for stat_name: String in ["hp", "mp", "attack", "defense", "intelligence", "speed"]:
		var stat := fighter.stats.get_stat_by_name(stat_name)
		if stat:
			stat.level_growth_value += roundi(stat.base_value * growth * (level - 1))
	fighter.skills = enemy.skills.duplicate()
	fighter.elements = enemy.elements.duplicate()
	fighter.traits = enemy.traits
	if enemy.grimoire:
		fighter.grimoire = enemy.grimoire.create_runtime_copy()
	fighter.dead_status = enemy.dead_status
	var controller := PlayerNPCController.new()
	controller.brain = BrainTeamwork.create(get_brain())
	fighter.controller = controller
	fighter.refresh_traits()
	fighter.fill_up()
	return fighter

func get_brain() -> Brain:
	if brain:
		return brain
	var own: Variant = enemy.controller.get("brain") if enemy.controller else null
	return own as Brain if own else BrainDumb.new()
