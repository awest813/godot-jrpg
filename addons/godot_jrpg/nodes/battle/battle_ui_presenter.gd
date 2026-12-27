## Connects the [BattleEngine] to a [BattleUI].
class_name BattleUIPresenter extends BattlePresenter

var ui: BattleUI

func _init(_ui: BattleUI) -> void:
	ui = _ui

func play(events: Array[BattleEvent]) -> void:
	await ui.play(events)

func ask(request: BattleRequest) -> BattleAction:
	return await ui.ask(request)

func get_turn_order_size() -> int:
	return BattleTurnList.SIZE
