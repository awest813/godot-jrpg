## Connects the [BattleEngine] to a [BattleUI].
class_name BattleUIPresenter extends BattlePresenter

var ui: BattleUI

func _init(_ui: BattleUI) -> void:
	ui = _ui

func play(events: Array[BattleEvent]) -> void:
	await ui.play(events)

func ask(request: BattleRequest) -> BattleAction:
	return await ui.ask(request)

## It is only for one turn.
func is_taking_over() -> bool:
	return ui.take_over()

func get_turn_order_size() -> int:
	return BattleTurnList.SIZE
