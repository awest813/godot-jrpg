extends Node

enum GameStates {INTRO, TITLE, MAP, MAP_ACT, MENU, BATTLE, BATTLE_ACT, DIALOGUE, GAME_OVER}
var game_state: GameStates = GameStates.INTRO
var last_game_state: GameStates = GameStates.INTRO

enum Languages {EN,PT,ES}
@export var language: Languages = Languages.PT

enum Difficulties {HARD, NIGHTMARE, HELL}
@export var difficulty: Difficulties = Difficulties.HARD

## The party being played. The one set in the editor is the starting party: it is copied when a game
## starts, so it never changes.
@export var party: Party
## The current switches. Like [member party], the ones set in the editor are the starting values.
@export var switches: Dictionary[String, Switch]
@export var money_name: String
@export var map_player: PackedScene

var steps_walked: int = 0
## The time played in seconds
var time_played: int = 0
var can_open_menu: bool = false
var can_act: bool = true
var pending_player_position: Vector2 = Vector2.ZERO
var _has_pending_player_position: bool = false

var starting_party: Party
var starting_switches: Dictionary[String, Switch]

func _ready() -> void:
	starting_party = party
	starting_switches = switches
	start_new_game()

func change_game_state(state: GameStates):
	last_game_state = game_state
	game_state = state
	match_game_state()
	print("[GameManager] Current game state: ", game_state)
	print("[GameManager] Last game state: ", last_game_state)
	print("[GameManager] Can open menu: ", can_open_menu)
	print("[GameManager] Can act: ", can_act)

func get_back_to_last_game_state():
	change_game_state(last_game_state)

func match_game_state():
	match game_state:
		GameStates.INTRO:
			can_open_menu = false
		GameStates.TITLE:
			can_open_menu = false
		GameStates.MAP:
			can_open_menu = true
			can_act = true
		GameStates.MAP_ACT:
			can_open_menu = false
			can_act = false
		GameStates.MENU:
			can_open_menu = false
			can_act = false
		GameStates.BATTLE:
			can_open_menu = false
		GameStates.BATTLE_ACT:
			can_open_menu = false
		GameStates.DIALOGUE:
			can_open_menu = false
			can_act = false
		GameStates.GAME_OVER:
			can_open_menu = false

func pop_pending_player_position() -> Vector2:
	if not _has_pending_player_position:
		return Vector2.ZERO
	_has_pending_player_position = false
	return pending_player_position

func has_pending_position() -> bool:
	return _has_pending_player_position

## Starts over with a fresh copy of the party and switches set in the editor.
func start_new_game() -> void:
	party = starting_party.create_runtime_copy()
	switches = {}
	for switch_name in starting_switches:
		switches[switch_name] = starting_switches[switch_name].duplicate()
	steps_walked = 0
	time_played = 0

func save_game(path: String):
	var save := SaveState.new()

	save.store_party(party)
	save.store_switches(switches)
	save.game_state = game_state
	save.last_game_state = last_game_state
	save.language = language
	save.difficulty = difficulty

	var scene := Director.get_active_scene()
	save.current_scene_path = scene.scene_file_path

	for player in get_tree().get_nodes_in_group("player"):
		if scene.is_ancestor_of(player):
			save.player_position = player.position

	if path == "":
		path = save.get_next_save_path()

	save.write_save(path)
	
## Loads a save file and opens its map. Returns false, changing nothing, if the file can't be used.
func load_game(path: String) -> bool:
	# Without the cache, otherwise a file that was saved again would load its old content.
	var save = SafeResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as SaveState

	if save == null or not save.is_compatible():
		push_error("[GameManager]: Error loading save file: " + path)
		return false

	party = save.restore_party(starting_party)
	switches = save.restore_switches(starting_switches)
	game_state = save.game_state
	last_game_state = save.last_game_state
	language = save.language
	difficulty = save.difficulty

	pending_player_position = save.player_position
	_has_pending_player_position = true

	if save.current_scene_path != "":
		if Director.instance:
			Director.instance.replace_scene(load(save.current_scene_path).instantiate())
		else:
			get_tree().change_scene_to_file(save.current_scene_path)
	
	print("[GameManager]: Game loaded.", path)
	return true
