## Shows a battle and asks the player what to do. The [BattleEngine] only knows this class, so the same
## rules run with a 2D screen, a 3D stage or nothing at all ([HeadlessPresenter]).
@abstract class_name BattlePresenter extends RefCounted

## Shows the events, in order. The battle continues when this returns.
@abstract func play(events: Array[BattleEvent]) -> void

## Lets the player choose one of the [method BattleRequest.get_legal_actions], with its targets.
@abstract func ask(request: BattleRequest) -> BattleAction

## Whether the player wants to choose this turn of someone who follows a [PartyOrder].
func is_taking_over() -> bool:
	return false

## How many of the next turns it shows. The engine only works them out when this is above 0.
func get_turn_order_size() -> int:
	return 0
