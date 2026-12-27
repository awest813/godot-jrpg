## Chooses actions without a person. Extend it to create new behaviours.
@abstract class_name Brain extends Resource

## Returns one of the legal actions of the request, with its targets. Use [member BattleRequest.rng] for
## every random choice.
@abstract func get_action(request: BattleRequest) -> BattleAction
