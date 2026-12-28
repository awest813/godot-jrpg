## A number that jumps out of a battler.
class_name DamageLabel extends Label

const DAMAGE_COLOR := Color(1.0, 1.0, 1.0)
const CRITICAL_COLOR := Color(1.0, 0.75, 0.2)
const HEAL_COLOR := Color(0.45, 1.0, 0.55)

## Tells where it is on the screen, while the camera moves.
var get_origin: Callable
## Moves together with [member get_origin], so the jump is apart.
var anchor := Control.new()

## Adds the number to [param parent], above the point that [param _get_origin] returns.
func follow(parent: Node, _get_origin: Callable) -> void:
	get_origin = _get_origin
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor.position = get_origin.call()
	parent.add_child(anchor)
	anchor.add_child(self)

func _process(_delta: float) -> void:
	if get_origin.is_valid():
		anchor.position = get_origin.call()

func setup(value: int, is_heal: bool, is_critical: bool = false) -> void:
	setup_text(str(value), HEAL_COLOR if is_heal else CRITICAL_COLOR if is_critical else DAMAGE_COLOR, 1.4 if is_critical else 1.0)

func setup_text(value: String, color: Color = DAMAGE_COLOR, size_factor: float = 1.0) -> void:
	text = value
	modulate = color
	position = -size / 2.0
	pivot_offset = size / 2.0
	scale = Vector2.ONE * size_factor * 0.4
	var bottom := position.y
	var tween := create_tween()
	tween.tween_property(self, "position:y", bottom - 46.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(self, "scale", Vector2.ONE * size_factor, 0.16)
	tween.tween_property(self, "position:y", bottom, 0.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.35)
	tween.tween_property(self, "modulate:a", 0.0, 0.25)
	tween.tween_callback(anchor.queue_free)
