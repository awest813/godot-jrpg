## The normal attacks of the battler have this element too.
class_name TraitElementOfAttack extends TraitObject

const EDITOR_REQUIRED: PackedStringArray = ["element"]

@export var element: Element

func _to_string() -> String:
	var element_name = element.name if element else "None"
	return "[Trait:ELEM_ATK | %s]" % element_name
