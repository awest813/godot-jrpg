## One thing to do in a [Quest]. It ends alone when enough enemies were defeated and the condition is true.
## Without both, only [CommandQuest] or a [QuestBoard] ends it, like when the player has to go back to someone.
class_name QuestStep extends Resource

const EDITOR_TEXT := "{text}"

## What the player has to do, like "Go to the ruins".
@export_multiline var text: String
## For a hunt: how many of this enemy, counted since the step started.
@export var enemy: Enemy
## What the player has to bring. They lose it when they hand it over, at the [QuestBoard] or with [CommandQuest].
@export var delivery: Stuff
## How many enemies, or how many things to bring.
@export_range(1, 99) var amount: int = 1
## An amount in it, like the one of [ConditionHasStuff], is shown to the player.
@export var condition: Condition
## The map where the player has to go. The [WorldMap] shows a star on its place.
@export_file_path("*.tscn") var map: String
## Who or what to look for there: the name of a node of the map, like a person or a marker. The [CornerMap] shows it.
@export var goal: String

func ends_alone() -> bool:
	return enemy != null or condition != null

func is_met(defeated: int) -> bool:
	return ends_alone() and delivery == null and (enemy == null or defeated >= amount) and (condition == null or condition.is_met())

## Whether the player has everything that has to be handed over, or only has to come back.
func is_ready() -> bool:
	return GameManager.party.inventory.get_amount(delivery) >= amount if delivery else not ends_alone()

func get_delivery_text() -> String:
	var text := String(TranslationServer.translate(delivery.display_name))
	return text if amount == 1 else "%s x%d" % [text, amount]

## What is done and what is needed, or zeros when there is nothing to count.
func get_progress(defeated: int) -> Vector2i:
	var progress := Vector2i(GameManager.party.inventory.get_amount(delivery), amount) if delivery else Vector2i(defeated, amount) if enemy else condition.get_progress() if condition else Vector2i.ZERO
	return progress.min(Vector2i(progress.y, progress.y))

func get_text(defeated: int) -> String:
	var progress := get_progress(defeated)
	return "%s  %d/%d" % [tr(text), progress.x, progress.y] if progress.y > 1 or delivery else tr(text)
