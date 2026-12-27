class_name EffectHeal extends Effect

@export var amount: int = 20

func apply(target: Battler, _attacker: Battler = null, _engine: BattleEngine = null):
	# The battler keeps the value inside its maximum HP.
	target.current_hp += amount
	print("Healed %d HP. Current HP: %d" % [amount, target.current_hp])
