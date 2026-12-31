extends Node

enum GameStates {INTRO, TITLE, MAP, MAP_ACT, MENU, BATTLE, BATTLE_ACT, DIALOGUE, GAME_OVER}
var game_state: GameStates = GameStates.INTRO
var last_game_state: GameStates = GameStates.INTRO

enum Languages {EN,PT,ES}
@export var language: Languages = Languages.PT

## How hard this game is, or null. The player chooses it at the start. See [DifficultyList].
var difficulty: Difficulty

## The party being played. The one set in the editor is the starting party: it is copied when a game
## starts, so it never changes.
@export var party: Party
## The current switches. Like [member party], the ones set in the editor are the starting values.
@export var switches: Dictionary[String, Switch]
## Numbers of the story. One that doesn't exist is 0.
@export var variables: Dictionary[String, int]
@export var money_name: String
## The scene of the player in the maps. Its root is a [FieldPlayer3D].
@export var map_player: PackedScene
## The faces of the dialogues. See [ProjectOptions].
@export var cast: SpeakerCast
## What the party says anywhere, when the player asks them. See [PartyChat].
@export var party_talks: PartyTalkList
## Where the player sees the way. See [ProjectOptions].
@export var world_map: WorldMap
## What the player can read about the enemies. See [ProjectOptions].
@export var monster_book: MonsterBook
## Who the hero can get closer to. See [ProjectOptions].
@export var bond_book: BondBook

## The fish that the player can look for. See [ProjectOptions].
@export var fish_book: FishBook

var quests := QuestLog.new()
var fish := FishLog.new()
var monsters := MonsterLog.new()
var bonds := BondLog.new()
var monster_team := MonsterTeam.new()
## Always the same object, so nodes can listen to it.
var clock := GameClock.new()
var steps_walked: int = 0
## The time played in seconds
var time_played: int = 0
var can_open_menu: bool = false
var can_act: bool = true

## Emitted when a switch gets another value.
signal switch_changed(switch_name: String)
signal variable_changed(variable_name: String)
signal game_state_changed

var starting_party: Party
var starting_switches: Dictionary[String, Switch]
var starting_variables: Dictionary[String, int]

func _ready() -> void:
	starting_party = ProjectOptions.get_resource(ProjectOptions.STARTING_PARTY, party) as Party
	cast = ProjectOptions.get_resource(ProjectOptions.CAST, cast) as SpeakerCast
	party_talks = ProjectOptions.get_resource(ProjectOptions.PARTY_TALKS, party_talks) as PartyTalkList
	world_map = ProjectOptions.get_resource(ProjectOptions.WORLD_MAP, world_map) as WorldMap
	monster_book = ProjectOptions.get_resource(ProjectOptions.MONSTER_BOOK, monster_book) as MonsterBook
	bond_book = ProjectOptions.get_resource(ProjectOptions.BONDS, bond_book) as BondBook
	fish_book = ProjectOptions.get_resource(ProjectOptions.FISH_BOOK, fish_book) as FishBook
	starting_switches = switches
	starting_variables = variables
	start_new_game()

func change_game_state(state: GameStates):
	last_game_state = game_state
	game_state = state
	match_game_state()
	game_state_changed.emit()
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
			# After an event, a battle or a menu, which can change anything.
			quests.check()
			bonds.apply_to(party)
		GameStates.MAP_ACT:
			can_open_menu = false
			can_act = false
		GameStates.MENU:
			can_open_menu = false
			can_act = false
		GameStates.BATTLE:
			can_open_menu = false
			can_act = false
		GameStates.BATTLE_ACT:
			can_open_menu = false
		GameStates.DIALOGUE:
			can_open_menu = false
			can_act = false
		GameStates.GAME_OVER:
			can_open_menu = false

## Starts over with a fresh copy of the party and switches set in the editor.
func start_new_game() -> void:
	party = starting_party.create_runtime_copy()
	for player in party.get_members():
		player.fill_up()
	variables = starting_variables.duplicate()
	switches = {}
	for switch_name in starting_switches:
		switches[switch_name] = starting_switches[switch_name].duplicate()
	quests = QuestLog.new()
	monsters = MonsterLog.new()
	fish = FishLog.new()
	monster_team = MonsterTeam.new()
	bonds = BondLog.new(bond_book)
	bonds.apply_to(party)
	difficulty = DifficultyList.get_for_game().get_default()
	clock.set_time(ProjectOptions.get_number(ProjectOptions.START_HOUR, 9.0))
	steps_walked = 0
	time_played = 0

# --- Switches ---
## A switch that doesn't exist yet is off.
func get_switch(switch_name: String) -> bool:
	return switches.has(switch_name) and switches[switch_name].value

func set_switch(switch_name: String, value: bool = true) -> void:
	if get_switch(switch_name) == value:
		return
	if not switches.has(switch_name):
		switches[switch_name] = Switch.new()
	switches[switch_name].value = value
	switch_changed.emit(switch_name)
	quests.check()

# --- Variables ---
func get_variable(variable_name: String) -> int:
	return variables.get(variable_name, 0)

func set_variable(variable_name: String, value: int) -> void:
	if get_variable(variable_name) != value:
		variables[variable_name] = value
		variable_changed.emit(variable_name)
		quests.check()

# --- Saves ---
func save_game(path: String):
	var save := SaveState.new()

	save.store_party(party)
	save.store_switches(switches)
	save.variable_data = variables.duplicate()
	save.store_quests(quests)
	save.store_monsters(monsters)
	save.store_bonds(bonds)
	save.store_fish(fish)
	save.store_monster_team(monster_team)
	save.language = language
	save.difficulty_id = save.get_id(difficulty)
	save.steps_walked = steps_walked
	save.time = clock.time
	save.day = clock.day
	save.time_played = time_played

	var scene: Node = SceneFlow.get_active_scene()
	save.current_scene_path = scene.scene_file_path
	save.place = scene.get_place_name() if scene is Map3D else ""

	for player in get_tree().get_nodes_in_group("player"):
		if scene.is_ancestor_of(player):
			save.player_position = player.position
			save.player_rotation = player.model.rotation.y

	if path == "":
		path = save.get_next_save_path()

	save.write_save(path)
	
## Loads a save file and opens its map. Returns false, changing nothing, if the file can't be used.
func load_game(path: String) -> bool:
	var save := SaveState.read(path)
	var saved_party: Party = null
	var saved_bonds: BondLog = null
	if save and save.is_compatible():
		saved_bonds = save.restore_bonds(bond_book)
		saved_party = save.restore_party(starting_party, saved_bonds)

	if saved_party == null:
		push_error("[GameManager]: Error loading save file: " + path)
		return false

	party = saved_party
	switches = save.restore_switches(starting_switches)
	variables = starting_variables.merged(save.variable_data, true)
	quests = save.restore_quests()
	monsters = save.restore_monsters()
	bonds = saved_bonds
	fish = save.restore_fish()
	monster_team = save.restore_monster_team()
	language = save.language as Languages
	difficulty = save.load_id(save.difficulty_id) as Difficulty
	if difficulty == null:
		difficulty = DifficultyList.get_for_game().get_default()

	steps_walked = save.steps_walked
	clock.set_time(save.time if save.time >= 0.0 else ProjectOptions.get_number(ProjectOptions.START_HOUR, 9.0), save.day)
	time_played = save.time_played
	SceneFlow.open_saved_map(save.current_scene_path, save.player_position, save.player_rotation)

	print("[GameManager]: Game loaded: ", path)
	return true
