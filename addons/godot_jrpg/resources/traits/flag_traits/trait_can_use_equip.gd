## The battler can wear an item, even if its class can't.
##
## This class handles some traits from VX Ace Trait system.
## More info [url=https://rpgm.fandom.com/wiki/Traits]here[/url]
class_name TraitCanUseEquip extends TraitObject

const EDITOR_TEXT := "Can wear {equip}"

@export var equip: ItemEquippable
