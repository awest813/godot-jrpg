## Shows one battler. A click on it chooses it as a target.
@abstract class_name BattleBattlerUI extends BaseButton

var is_highlighted: bool = false

## Shows the HP, MP and status right after an event.
func update_values(_event: BattleEvent) -> void:
	pass

@abstract func set_highlighted(value: bool) -> void

## Where numbers and effects appear, in the screen.
@abstract func get_hit_position() -> Vector2

@abstract func play_damage() -> void

@abstract func play_target_flash(battler_flash: BattlerFlash) -> void

func die() -> void:
	pass
