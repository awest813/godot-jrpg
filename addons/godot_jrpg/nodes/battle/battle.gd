## A battle on the screen. It joins the rules ([BattleEngine]) with what the player sees ([BattleUI]).
## [code]SceneFlow.start_battle()[/code] opens it from a map.
class_name Battle extends Node

## Used when this scene is run alone from the editor.
@export var test_settings: BattleSettings

var engine: BattleEngine

func _ready() -> void:
	if get_tree().current_scene == self and test_settings and not SceneFlow.is_changing:
		setup(test_settings)
		run()

func setup(settings: BattleSettings) -> void:
	var ui: BattleUI = $BattleUI
	engine = BattleEngine.new(settings, GameManager.party, BattleUIPresenter.new(ui))
	ui.setup(settings, engine.players, engine.enemies)

## Plays the battle and returns how it ended.
func run() -> BattleEngine.Result:
	return await engine.run()
