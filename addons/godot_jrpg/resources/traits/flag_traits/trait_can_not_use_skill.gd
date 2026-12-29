## The battler can't use determined [Skill], even if it knows it.
##
## This class handles some traits from VX Ace Trait system.
## More info [url=https://rpgm.fandom.com/wiki/Traits]here[/url]
class_name TraitCanNotUseSkill extends TraitObject

const EDITOR_TEXT := "Can't use {skill}"
const EDITOR_REQUIRED: PackedStringArray = ["skill"]

@export var skill: Skill
