## The battler with this trait can't be affected by a [Status].
##
## This class handles some traits from VX Ace Trait system.
## More info [url=https://rpgm.fandom.com/wiki/Traits]here[/url]
class_name TraitStatusCancel extends TraitObject

const EDITOR_TEXT := "Can't get {status}"
const EDITOR_REQUIRED: PackedStringArray = ["status"]

@export var status: Status
