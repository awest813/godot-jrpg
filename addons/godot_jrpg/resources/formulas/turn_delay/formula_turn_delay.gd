@abstract class_name FormulaTurnDelay extends Formula

## Returns how long the battler waits for each point of rank of its action. Only the proportion between
## battlers matters. Use large numbers, because the result is a whole number.
@abstract func calculate(param: FormulaTurnDelayParameter) -> int
