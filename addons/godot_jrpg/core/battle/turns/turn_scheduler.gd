## Decides who acts next. [CTBScheduler] is the only one for now. Another turn system, like rounds or
## ATB, can be added by extending this class.
@abstract class_name TurnScheduler extends RefCounted

## Starts the turn of the next battler and returns it.
@abstract func advance() -> Battler

## Ends the turn started by [method advance]. A higher [param rank] means a longer wait until the
## battler's next turn.
@abstract func end_turn(rank: int) -> void

## Someone takes the place of another battler, and their next turn.
@abstract func replace(old: Battler, new: Battler) -> void

## [param guests] take the turns of [param hosts], who wait outside until the guests have had [param turns] of them between
## all, or until [method end_visit].
@abstract func start_visit(hosts: Array[Battler], guests: Array[Battler], turns: int) -> void

@abstract func end_visit() -> void

@abstract func is_visited() -> bool

## Everyone who takes turns, also the fallen.
@abstract func get_battlers() -> Array[Battler]

@abstract func get_rules() -> BattleRules

## Looks again at who is alive and how fast everyone is. Call it after anything that can change them.
@abstract func refresh() -> void

## Moves the battler's next turn away by a number of ranks, or closer when it is negative.
@abstract func push_back(battler: Battler, ranks: float) -> void

## Each of these acts once before anyone else does. For the start of a battle.
@abstract func give_first_turns(first: Array[Battler]) -> void

## Returns who takes the next [param count] turns, without changing anything. During a turn it starts
## with the turn after it, as if the current battler did [param action] to [param targets]. It assumes
## that actions hit and nobody sends them back, that nobody dies, and that later turns are normal ones.
@abstract func preview(count: int, action: BattleAction = null, targets: Array[Battler] = []) -> Array[Battler]

## Returns a copy of the battler that an action may change while it is being previewed. See
## [method Effect.forecast].
@abstract func get_draft(battler: Battler) -> Battler
