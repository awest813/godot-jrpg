## Says what the action button would do now, over the event in front of the player. See [member MapEvent3D.prompt].
class_name ActionPrompt3D extends FloatingText3D

## In physics frames. Looking for the event in each one would be a waste.
const INTERVAL := 4

var player: FieldPlayer3D
## Null if there is nothing to use.
var event: MapEvent3D
var frame: int = 0

func _physics_process(_delta: float) -> void:
	frame += 1
	if not is_instance_valid(event):
		point_at(null)
	if not GameManager.can_act or SceneFlow.is_changing:
		point_at(null)
	elif frame % INTERVAL == 0:
		point_at(player.find_event())
	if event:
		global_position = event.global_position + Vector3.UP * event.get_text_height()

func point_at(new_event: MapEvent3D) -> void:
	if is_instance_valid(event):
		event.is_pointed = false
	event = new_event
	visible = event != null and event.prompt != ""
	if visible:
		event.is_pointed = true
		text = event.get_prompt()
