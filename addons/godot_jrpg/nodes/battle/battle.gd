## The main class for battle system. 
##
## It simply receives [BattleSettings] from a [CommandStartBattle]; reference [BattleEngine]
## and [BattleUI] and initialize the battle engine with battle settings and battle UI.
class_name Battle extends Node

## Used to inform that the battle finished.
signal battle_finished

func _enter_tree() -> void:
	print("[Battle] Starting battle.")

func _ready() -> void:
	var engine: BattleEngine = $BattleEngine
	engine.battle_signals.inner_battle_ended.connect(_on_inner_battle_ended)

## It receives [BattleSettings] from a [CommandStartBattle] and passes them to the [BattleEngine].
## [br][br][b]Note:[/b] call this [b]before[/b] adding the battle to the tree, because the engine sets
## the battle up as soon as it is ready.
func initialize(settings: BattleSettings):
	assert(not is_inside_tree(), "[Battle] initialize() must be called before adding the battle to the tree.")
	var engine: BattleEngine = $BattleEngine
	var ui: BattleUI = $BattleUI
	engine.initialize(settings, ui)

func _on_inner_battle_ended():
	print("[Battle]: Battle finished.")
	battle_finished.emit()
