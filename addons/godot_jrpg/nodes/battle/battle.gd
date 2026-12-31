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
## How many times faster than normal it runs. See [member GameSettings.battle_speed].
var speed: float = 1.0

func _ready() -> void:
	if get_tree().current_scene == self and test_settings and not SceneFlow.is_changing:
		setup(test_settings)
		run()

## [param team] fights in the place of the party, and earns nothing.
func setup(settings: BattleSettings, opening: BattleEngine.Opening = BattleEngine.Opening.NORMAL, team: Party = null) -> void:
	engine = BattleEngine.new(settings, team if team else GameManager.party, BattleUIPresenter.new(ui), -1, GameManager.difficulty)
	engine.gives_rewards = team == null
	if team == null and settings.allows_monster_team:
		engine.helpers = GameManager.monster_team.create_party().players
	if settings.allows_surprise:
		engine.opening = opening
	stage = (settings.stage if settings.stage else default_stage).instantiate() as BattleStage3D
	add_child(stage)
	move_child(stage, 0)
	stage.setup(engine.players, engine.enemies, settings.enemies)
	ui.setup(stage, engine.players)
	stage.play_opening(engine.opening)
	Audio.play_music(settings.music if settings.music else Audio.sounds.battle_music)

## Plays the battle and returns how it ended.
func run() -> BattleEngine.Result:
	set_speed(GameSettings.get_battle_speed())
	var result: BattleEngine.Result = await engine.run()
	set_speed(1.0)
	return result

## Everything moves with it, and the music doesn't.
func set_speed(value: float) -> void:
	Engine.time_scale *= value / speed
	speed = value

func _exit_tree() -> void:
	set_speed(1.0)
