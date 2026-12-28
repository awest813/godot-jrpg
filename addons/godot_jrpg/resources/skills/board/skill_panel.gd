## One hexagon of a [SkillBoard]: a skill, a bonus to a stat, or any trait.
class_name SkillPanel extends Resource

const EDITOR_TEXT := "Panel {id}"
## In the order of [enum Stat.ID].
const STAT_NAMES: Array[String] = ["HP", "MP", "Attack", "Defense", "Intelligence", "Speed", "Accuracy", "Evasion", "Luck",
	"HP Regen", "MP Regen", "Critical", "Critical Dodge", "Effect Dodge", "Skill Reflection", "Counter-Attack"]
const SHORT_NAMES: Array[String] = ["HP", "MP", "ATK", "DEF", "INT", "SPD", "ACC", "EVA", "LCK",
	"HP/T", "MP/T", "CRIT", "C.DGE", "E.DGE", "RFL", "CNTR"]

## What the saves remember. It never changes, so a panel can move to another place.
@export var id: int = 0
## Column and row. See [HexGrid].
@export var place: Vector2i
## In skill points.
@export_range(0, 99) var cost: int = 3
## It doesn't need a neighbour that was learned before.
@export var is_start: bool = false
@export var skill: Skill
@export var stat: Stat.ID = Stat.ID.HP
## What it adds to the stat. 0 is nothing.
@export var amount: int = 0
## Anything else, like a chance of poison in each attack.
@export var traits: TraitList
## Empty is the skill or the stat.
@export var name: String
## Empty is the one of the skill.
@export_multiline var description: String

## The bonus as a text, or an empty one.
func get_bonus_text() -> String:
	if amount == 0:
		return ""
	return "%s %+d%s" % [tr(STAT_NAMES[stat]), amount, "%" if stat >= Stat.ID.HP_REGEN else ""]

func get_title() -> String:
	if name:
		return tr(name)
	return tr(skill.display_name) if skill else get_bonus_text()

func get_description() -> String:
	if description:
		return tr(description)
	return tr(skill.description) if skill else ""
