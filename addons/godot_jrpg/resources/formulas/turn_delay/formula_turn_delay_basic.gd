## Twice the speed means almost half the wait. [member speed_offset] softens that, mostly at low speeds:
## without it, a battler with 2 of speed would act twice as often as one with 1.
class_name FormulaTurnDelayBasic extends FormulaTurnDelay

@export var scale: int = 100000
@export var speed_offset: int = 10

func calculate(param: FormulaTurnDelayParameter) -> int:
	@warning_ignore("integer_division")
	return scale / maxi(param.battler.get_speed() + speed_offset, 1)
