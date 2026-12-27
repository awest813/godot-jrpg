class_name BattleActionItem extends BattleAction

var item: Item
var inventory: Inventory

func _init(_actor: Battler = null, _item: Item = null, _inventory: Inventory = null) -> void:
	super(_actor)
	item = _item
	inventory = _inventory

func get_rank(_rules: BattleRules) -> int:
	return item.rank

func get_target() -> Target:
	return item.targets if item.targets else Target.new()

func get_data() -> Resource:
	return item

func can_use() -> bool:
	return inventory.items.get(item, 0) > 0

func perform(engine: BattleEngine) -> void:
	item.consume(inventory)
	for target in targets:
		if can_affect(target):
			item.apply_effects(target, actor, engine)

func forecast(scheduler: TurnScheduler, _targets: Array[Battler]) -> void:
	forecast_effects(scheduler, item.effects, _targets)

func get_label() -> String:
	return item.display_name
