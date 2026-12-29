## The battler can use determined [Skill] without knowing it.
##
## This class handles some traits from VX Ace Trait system.
## More info [url=https://rpgm.fandom.com/wiki/Traits]here[/url]
class_name TraitCanUseSkill extends TraitObject

const EDITOR_TEXT := "Can use {skill}"
const EDITOR_REQUIRED: PackedStringArray = ["skill"]

@export var skill: Skill
