## Decides what a battler does in its turn.
@abstract class_name BattlerController extends Resource

## Answers the request with one of its legal actions. It can take as long as it needs.
@abstract func choose(request: BattleRequest) -> BattleAction
