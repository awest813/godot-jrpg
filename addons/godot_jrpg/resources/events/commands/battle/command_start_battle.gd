## Starts a battle. The commands go on when the party wins.
class_name CommandStartBattle extends Command

const EDITOR_MENU := "Battle/Start a battle"
const EDITOR_TEXT := "Battle: {settings}"
const EDITOR_REQUIRED: PackedStringArray = ["settings"]

@export var settings: BattleSettings
## Who acts first, unless the battle doesn't allow it.
@export var opening: BattleEngine.Opening = BattleEngine.Opening.NORMAL

static func create(_settings: BattleSettings, _opening: BattleEngine.Opening = BattleEngine.Opening.NORMAL) -> CommandStartBattle:
	var cmd = CommandStartBattle.new()
	cmd.settings = _settings
	cmd.opening = _opening
	cmd.is_wait = true
	return cmd

## The commands after the battle only run when the party won it, not when it escaped.
func execute(context: CommandContext) -> void:
	var result: BattleEngine.Result = await SceneFlow.start_battle(settings, opening)
	if result != BattleEngine.Result.VICTORY:
		context.cancel()
