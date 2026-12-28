class_name CommandStartBattle extends Command

const EDITOR_MENU := "Battle/Start a battle"
const EDITOR_TEXT := "Battle: {settings}"
const EDITOR_REQUIRED: PackedStringArray = ["settings"]

@export var settings: BattleSettings
@export var fade_pattern: Texture2D
## In seconds, before the battle and at its start.
@export var fade_time: float = SceneFlow.BATTLE_FADE_TIME

static func create(_settings: BattleSettings, _fade_pattern: Texture2D = null) -> CommandStartBattle:
	var cmd = CommandStartBattle.new()
	cmd.settings = _settings
	cmd.fade_pattern = _fade_pattern
	cmd.is_wait = true
	return cmd

## The commands after the battle only run when the party won it, not when it escaped.
func execute(context: CommandContext) -> void:
	var result: BattleEngine.Result = await SceneFlow.start_battle(settings, fade_pattern, fade_time)
	if result != BattleEngine.Result.VICTORY:
		context.cancel()
