## A battle on the screen. It joins the rules ([BattleEngine]) with what the player sees ([BattleUI] and
## [BattleStage3D]). [code]SceneFlow.start_battle()[/code] opens it from a map.
class_name Battle extends Node

## Used when the settings have no stage.
@export var default_stage: PackedScene
## Used when this scene is run alone from the editor.
@export var test_settings: BattleSettings

@onready var ui: BattleUI = $BattleUI

var engine: BattleEngine
var stage: BattleStage3D

func _ready() -> void:
	if get_tree().current_scene == self and test_settings and not SceneFlow.is_changing:
		setup(test_settings)
		run()

func setup(settings: BattleSettings) -> void:
	engine = BattleEngine.new(settings, GameManager.party, BattleUIPresenter.new(ui))
	stage = (settings.stage if settings.stage else default_stage).instantiate() as BattleStage3D
	add_child(stage)
	move_child(stage, 0)
	stage.setup(engine.players, engine.enemies, settings.enemies)
	ui.setup(stage, engine.players)
	Audio.play_music(settings.music if settings.music else Audio.sounds.battle_music)

## Plays the battle and returns how it ended.
func run() -> BattleEngine.Result:
	return await engine.run()
