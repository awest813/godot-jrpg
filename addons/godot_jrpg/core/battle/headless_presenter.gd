## Runs a battle without showing anything, for tests and simulations. A [Brain] plays for the player.
class_name HeadlessPresenter extends BattlePresenter

var brain: Brain
## Whether to keep every event in [member events].
var is_recording: bool = false
var events: Array[BattleEvent] = []

func _init(_brain: Brain = BrainDumb.new(), _is_recording: bool = false) -> void:
	brain = _brain
	is_recording = _is_recording

func play(new_events: Array[BattleEvent]) -> void:
	if is_recording:
		events.append_array(new_events)

func ask(request: BattleRequest) -> BattleAction:
	return brain.get_action(request)

## The whole battle as text, one line per event.
func get_transcript() -> PackedStringArray:
	return PackedStringArray(events.map(func(event: BattleEvent): return str(event)))
