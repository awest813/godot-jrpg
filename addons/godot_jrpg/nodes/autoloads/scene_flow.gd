## The only place that changes what is being played: maps, menus that fill the screen, battles and loaded
## games. It does the fades, and tells the next map where the player appears.
##
## Scenes go inside the [Director] when there is one. Without it, like when a single scene is run from the
## editor, they replace the current scene of the tree.
extends Node

## Emitted when a change of scene ended, fades included.
signal transition_finished

# Loaded when needed: these scenes use this autoload.
const BATTLE_SCENE := "uid://bgyg5l0h0l00g"
const GAME_OVER_SCENE := "uid://dt4asa3fn4vxc"
const BATTLE_TRANSITION := "uid://btrswirljrpg"
## To the map, and from there, in seconds.
const BATTLE_END_TIME := 0.4
const DEFEAT_FADE_TIME := 1.2
const TRAVEL_FADE_TIME := 0.8
## When the party flies, the screen goes through white.
const FLIGHT_FADE_TIME := 0.35

## True during a change of scene. The player can't press anything, and another change is refused.
var is_changing: bool = false
var has_arrival: bool = false
var arrival_transform: Transform3D
var arrival_spawn_point: StringName = &""
## The place for whoever comes from the last map, when the change didn't ask for one.
var way_back: StringName = &""
## The map that waits during a visit to another one.
var visited_from: Node

func get_active_scene() -> Node:
	return Director.instance.current_scene if Director.instance else get_tree().current_scene

## Replaces the current scene. [param spawn_point] is the name of the [Marker3D] of the new map where
## the player appears. Without it, it is the one called "From" and the name of the map that ends, if the
## new one has it, or else its default place.
func change_scene(scene: PackedScene, fade_time: float = 0.0, spawn_point: StringName = &"") -> void:
	if not begin_transition():
		return
	if fade_time > 0.0:
		await Fade.fade_out(fade_time).finished
	set_arrival(spawn_point)
	way_back = MapExit3D.get_arrival_name(get_active_scene().scene_file_path) if get_active_scene() is Map3D else &""
	await replace_scene(scene)
	if fade_time > 0.0:
		await Fade.fade_in(fade_time).finished
	end_transition()

## Goes to a place of the world map, wherever the party is.
func travel(world: WorldMap, place: WorldPlace) -> void:
	await change_scene(load(world.map), TRAVEL_FADE_TIME, place.get_arrival())

## The same with a spell or a thing: the party goes up in the sky, and comes down there. See [EffectTravel].
func fly(world: WorldMap, place: WorldPlace) -> void:
	var from := get_active_scene() as Map3D
	if from == null or not begin_transition():
		return
	from.player.riding.stop_now()
	var flight := PartyFlight3D.new(from)
	from.add_child(flight)
	await flight.leave()
	await Fade.fade_out(FLIGHT_FADE_TIME, Color.WHITE).finished
	set_arrival(place.get_arrival())
	way_back = &""
	await replace_scene(load(world.map))
	var map := get_active_scene() as Map3D
	flight = PartyFlight3D.new(map)
	map.add_child(flight)
	Fade.fade_in(FLIGHT_FADE_TIME, Color.WHITE)
	await flight.arrive()
	flight.queue_free()
	end_transition()

## Opens the map of a saved game at once, with the player in the saved position.
func open_saved_map(path: String, player_position: Vector3, player_rotation: float = 0.0) -> void:
	has_arrival = true
	way_back = &""
	# Models look to +Z, but the marker of a spawn point to -Z.
	arrival_transform = Transform3D(Basis(Vector3.UP, player_rotation + PI), player_position)
	arrival_spawn_point = &""
	replace_scene(load(path))

## Plays a battle and returns how it ended. The map waits outside the tree and comes back after a
## victory or an escape. A defeat opens the game over screen instead, where the player can try again: then the party
## is as before, and this goes on until the battle ends in another way. [param opening] tells who acts first. With
## [param can_be_lost] a defeat comes back to the map too, with everybody down, and the caller has to heal somebody. [param team] fights in the place of
## the party, like the one of a [MonsterTeam]: nothing happens to the party then.
func start_battle(settings: BattleSettings, opening: BattleEngine.Opening = BattleEngine.Opening.NORMAL, can_be_lost: bool = false, team: Party = null) -> BattleEngine.Result:
	if not begin_transition():
		return BattleEngine.Result.NONE
	var previous_state: GameManager.GameStates = GameManager.game_state
	GameManager.change_game_state(GameManager.GameStates.BATTLE)
	var music := Audio.get_music_state()
	var backup := BattleBackup.new(GameManager.party) if settings.can_retry and not can_be_lost else null
	var parent: Node = Director.instance if Director.instance else get_tree().root
	var map := get_active_scene()
	var place := get_place_name(map)
	var battle := await open_battle(settings, opening, team)
	var result: BattleEngine.Result = await battle.run()
	while result == BattleEngine.Result.DEFEAT and not can_be_lost:
		keep_waiting(map)
		await change_scene(load(GAME_OVER_SCENE), DEFEAT_FADE_TIME)
		# Without its type: it uses this autoload.
		var game_over := get_active_scene()
		if backup == null or not await game_over.call("ask_to_retry"):
			if is_instance_valid(map):
				map.queue_free()
			if Director.instance:
				Director.instance.waiting_scene = null
			return result
		backup.restore()
		GameManager.change_game_state(GameManager.GameStates.BATTLE)
		begin_transition()
		# Losing once is enough of a surprise.
		battle = await open_battle(settings, BattleEngine.Opening.NORMAL if opening == BattleEngine.Opening.ENEMIES_FIRST else opening, team)
		game_over.queue_free()
		if Director.instance:
			Director.instance.current_scene = map
			Director.instance.waiting_scene = null
		result = await battle.run()

	var enemies: Array[Enemy] = []
	enemies.assign(battle.engine.files.values())
	GameManager.monsters.add_battle(enemies, place, result == BattleEngine.Result.VICTORY and team == null)
	if result == BattleEngine.Result.VICTORY and team == null:
		GameManager.quests.count_defeated(enemies)
		GameManager.bonds.add_battle(battle.engine.fought)
	if team == null:
		GameManager.party.digest()
	begin_transition()
	await Fade.fade_out(BATTLE_END_TIME).finished
	Audio.restore_music(music)
	battle.queue_free()
	parent.add_child(map)
	if not Director.instance:
		get_tree().current_scene = map
	GameManager.change_game_state(previous_state)
	await Fade.fade_in(BATTLE_END_TIME).finished
	end_transition()
	return result

## Opens another map for a moment, like for an [Outing], and returns it. The one before waits outside of the tree, with
## everything as it was, until [method end_visit]. The screen has to be dark. [param spawn_point] is where the player appears.
func start_visit(path: String, spawn_point: StringName) -> Map3D:
	var parent: Node = Director.instance if Director.instance else get_tree().root
	visited_from = get_active_scene()
	parent.remove_child(visited_from)
	set_arrival(spawn_point)
	var map := (load(path) as PackedScene).instantiate() as Map3D
	set_active_scene(map)
	if Director.instance:
		Director.instance.waiting_scene = visited_from
	parent.add_child(map)
	if not Director.instance:
		get_tree().current_scene = map
	# Nothing of that map starts by itself.
	GameManager.change_game_state(GameManager.GameStates.MAP_ACT)
	return map

func end_visit() -> void:
	var parent: Node = Director.instance if Director.instance else get_tree().root
	var map := get_active_scene()
	parent.remove_child(map)
	map.queue_free()
	parent.add_child(visited_from)
	set_active_scene(visited_from)
	if Director.instance:
		Director.instance.waiting_scene = null
	else:
		get_tree().current_scene = visited_from
	visited_from = null

func set_active_scene(scene: Node) -> void:
	if Director.instance:
		Director.instance.current_scene = scene

## The region of the map where the player is, or else the map.
func get_place_name(scene: Node) -> String:
	var map := scene as Map3D
	return "" if map == null else map.region if map.region else map.display_name

## The next change of scene doesn't free it.
func keep_waiting(map: Node) -> void:
	if Director.instance:
		Director.instance.waiting_scene = map
		Director.instance.current_scene = null

## Takes the active scene out of the tree, without freeing it, and puts a battle in its place.
func open_battle(settings: BattleSettings, opening: BattleEngine.Opening, team: Party = null) -> Battle:
	Audio.stop_music(0.4)
	var transition := get_battle_transition(settings)
	Audio.play_sfx(transition.sound if transition.sound else Audio.sounds.encounter)
	var screen := ScreenTransition.open(transition)
	await screen.cover()

	var battle := (load(BATTLE_SCENE) as PackedScene).instantiate() as Battle
	var parent: Node = Director.instance if Director.instance else get_tree().root
	parent.remove_child(get_active_scene())
	parent.add_child(battle)
	if not Director.instance:
		get_tree().current_scene = battle
	battle.setup(settings, opening, team)
	Audio.play_sfx(transition.reveal_sound)
	await screen.reveal()
	end_transition()
	return battle

## The one of the battle, or else the one of the game. See [ProjectOptions].
func get_battle_transition(settings: BattleSettings) -> BattleTransition:
	if settings.transition:
		return settings.transition
	return ProjectOptions.get_resource(ProjectOptions.BATTLE_TRANSITION, load(BATTLE_TRANSITION)) as BattleTransition

func begin_transition() -> bool:
	if is_changing:
		push_warning("[SceneFlow] Ignored a change of scene, because another one is running.")
		return false
	is_changing = true
	UI.set_ui_lock(true)
	return true

func end_transition() -> void:
	is_changing = false
	UI.set_ui_lock(false)
	transition_finished.emit()

func replace_scene(scene: PackedScene) -> void:
	if Director.instance:
		Director.instance.replace_scene(scene.instantiate())
	else:
		get_tree().change_scene_to_packed(scene)
		await get_tree().scene_changed

# --- Arrival ---
func set_arrival(spawn_point: StringName) -> void:
	has_arrival = spawn_point != &""
	arrival_spawn_point = spawn_point

## Where the player appears in the map that is opening, and where they look (-Z). [param default_spawn]
## is used when nothing else was asked.
func take_arrival(map: Node3D, default_spawn: Marker3D = null) -> Transform3D:
	var default_transform := map.global_transform.affine_inverse() * default_spawn.global_transform if default_spawn else Transform3D.IDENTITY
	if not has_arrival:
		var place := map.find_child(way_back, true, false) as Marker3D if way_back else null
		way_back = &""
		return map.global_transform.affine_inverse() * place.global_transform if place else default_transform
	has_arrival = false
	if arrival_spawn_point == &"":
		return arrival_transform
	var marker := map.find_child(arrival_spawn_point, true, false) as Marker3D
	if marker == null:
		push_error("[SceneFlow] The map %s has no spawn point named %s." % [map.name, arrival_spawn_point])
		return default_transform
	return map.global_transform.affine_inverse() * marker.global_transform
