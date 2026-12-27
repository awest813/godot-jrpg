class_name CommandStartBattle extends Command

@export var settings: BattleSettings
@export var fade_pattern: Texture2D

static func create(_settings: BattleSettings, _fade_pattern: Texture2D = null) -> CommandStartBattle:
	var cmd = CommandStartBattle.new()
	cmd.settings = _settings
	cmd.fade_pattern = _fade_pattern
	cmd.is_wait = true
	return cmd

func resolve():
	print("[CommandStartBattle] Starting battle.")
	var tree := Engine.get_main_loop() as SceneTree
	var previous_state: GameManager.GameStates = GameManager.game_state
	# Keeps the player from walking or firing other events during the fade.
	GameManager.change_game_state(GameManager.GameStates.MAP_ACT)
	await Fade.fade_out(2.0, Color(0,0,0,1), fade_pattern, false, true).finished

	var battle_scene: Battle = load("uid://bgyg5l0h0l00g").instantiate()
	battle_scene.initialize(settings)
	var parent: Node = Director.instance if Director.instance else tree.root
	var map := Director.get_active_scene()
	parent.remove_child(map)
	parent.add_child(battle_scene)
	if not Director.instance:
		tree.current_scene = battle_scene
	await Fade.fade_in(2.0, Color(0,0,0,1), fade_pattern, false, true).finished
	if not is_instance_valid(battle_scene):
		return
	await battle_scene.battle_finished

	battle_scene.queue_free()
	parent.add_child(map)
	if not Director.instance:
		tree.current_scene = map
	GameManager.change_game_state(previous_state)
	print("[CommandStartBattle] Finished battle.")
	finished.emit()
