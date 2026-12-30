## A place where the player walks. Inherit [code]map_3d.tscn[/code] and add the scenery, the lights, the
## [MapEvent3D]s and one [Marker3D] for each place where the player can appear.
class_name Map3D extends Node3D

## Before the name of a place appears, in seconds.
const NAME_DELAY := 1.0
## A path, because the menus use the maps.
const MAP_MENU := "res://addons/godot_jrpg/nodes/ui/menu/map/menu_map.tscn"

## Shown when the player arrives. Leave it empty to show nothing.
@export var display_name: String
## Empty goes on with the one of the map before.
@export var music: Music
## The sound of the place, like birds or wind.
@export var ambience: Music
## Replaces the ambience at night. Empty keeps the same one.
@export var night_ambience: Music
## The steps of the player. Empty is the one of [SystemSounds].
@export var footstep: SFX
## The random battles of the whole map. An [EncounterZone3D] has its own.
@export var encounters: EncounterTable
## Changes the light with the time of the day. Empty has always the same one, like a cave.
@export var day_look: DayLook
## How many minutes of the game pass in each second while the player can walk. 0 stops the time, and with 2 a day
## takes 12 minutes.
@export_range(0.0, 60.0, 0.1) var time_speed: float = 0.0
## From here the player can go to a place of the [WorldMap] that they know. Turn it off inside of a dungeon.
@export var allows_travel: bool = true
## A spell or a thing with an [EffectTravel] can take the party away from here, also out of a dungeon.
@export var allows_flight: bool = true
## The rest of the party walks behind the player.
@export var shows_party: bool = true
## The player can ride here. Turn it off inside of houses and caves.
@export var allows_mount: bool = true
## What the party says about this place. What they say anywhere is in the project settings.
@export var party_talks: PartyTalkList
## Tells what the action button does, over the thing in front of the player.
@export var shows_prompts: bool = true
## Where the player appears when nothing else was asked. The player looks where the marker looks (-Z).
@export var default_spawn: Marker3D

@export_group("Corner map")
## The small map in a corner of the screen, if the player wants it. See [CornerMap].
@export var shows_corner_map: bool = true
## Your own picture for it. Without one, the game takes it from above when the player arrives.
@export var map_picture: Texture2D
## What your picture shows, in metres: X and Z.
@export var map_picture_area: Rect2 = Rect2(-32, -32, 64, 64)
## For a place with a roof: the picture shows only what is lower than this, in metres. 0 shows all.
@export_range(0.0, 50.0, 0.1) var map_ceiling: float = 0.0

@onready var player_camera: PhantomCamera3D = $PlayerCamera
@onready var follow_camera: FollowCamera3D = $FollowCamera
@onready var name_label: Label = %MapName

var player: FieldPlayer3D
## Used by the events. See [CommandMoveCamera].
var scene_camera: SceneCamera3D
var random_encounters: RandomEncounters
var roaming: RoamingEnemies
var name_tween: Tween
## The name of the [EncounterZone3D] where the player is.
var region: String = ""
## Null if the map doesn't show them.
var followers: PartyFollowers3D
## Who plays a member of the party in a scene, while the player and the followers are hidden. See [CampScene3D].
var stand_ins: Dictionary[Player, CharacterVisual3D] = {}

func _ready() -> void:
	GameManager.change_game_state(GameManager.GameStates.MAP)
	if scene_file_path:
		GameManager.set_switch(WorldPlace.get_visit_switch(scene_file_path))
	add_child(PieceBatches.new(self))
	scene_camera = SceneCamera3D.new()
	add_child(scene_camera)
	add_player()
	if day_look:
		add_child(DayLight3D.new(day_look, self))
	# Without its type: it knows the people, and they need the GameManager.
	var corner_map := get_node_or_null("UI/CornerMap")
	if corner_map and player and shows_corner_map:
		corner_map.call("start", self)
	Audio.play_music(music)
	show_name(display_name)
	for zone: EncounterZone3D in get_tree().get_nodes_in_group("encounter_zone"):
		if is_ancestor_of(zone) and zone.display_name:
			zone.body_entered.connect(_on_region_entered.bind(zone))
			zone.body_exited.connect(_on_region_exited.bind(zone))

## Also after a battle, which takes the map out of the tree.
func _enter_tree() -> void:
	GameManager.clock.hour_changed.connect(update_ambience)
	GameManager.clock.jumped.connect(update_ambience)
	update_ambience()

func _process(delta: float) -> void:
	if time_speed > 0.0 and GameManager.can_act and not SceneFlow.is_changing:
		GameManager.clock.advance(time_speed * delta)

func update_ambience() -> void:
	Audio.play_ambience(night_ambience if night_ambience and GameManager.clock.is_night() else ambience)

func _exit_tree() -> void:
	GameManager.clock.hour_changed.disconnect(update_ambience)
	GameManager.clock.jumped.disconnect(update_ambience)
	Audio.play_ambience(null)

func add_player() -> void:
	if GameManager.map_player == null:
		push_error("[Map3D] GameManager.map_player is not set.")
		return
	var spawn: Transform3D = SceneFlow.take_arrival(self, default_spawn)
	player = GameManager.map_player.instantiate() as FieldPlayer3D
	player.transform = Transform3D(Basis.IDENTITY, spawn.origin)
	add_child(player)
	player.look_towards(-spawn.basis.z)
	if footstep:
		player.footstep = footstep
	player_camera.follow_target = player
	player_camera.set_third_person_rotation(Vector3(player_camera.rotation.x, spawn.basis.get_euler().y, 0.0))
	player_camera.teleport_position()
	follow_camera.player = player
	player.riding.start_on_map(allows_mount)
	if shows_party:
		followers = PartyFollowers3D.new()
		followers.player = player
		add_child(followers)
	if shows_prompts:
		var prompt := ActionPrompt3D.new()
		prompt.player = player
		add_child(prompt)
	add_child(PartyChat.new(self))
	random_encounters = RandomEncounters.new(self)
	add_child(random_encounters)
	player.walked.connect(random_encounters._on_player_walked)
	roaming = RoamingEnemies.new(self)
	add_child(roaming)

## What the party can say now: about the map, and then anywhere.
func get_party_talks() -> Array[PartyTalk]:
	var talks: Array[PartyTalk] = []
	for list: PartyTalkList in [party_talks, GameManager.party_talks]:
		if list:
			talks.append_array(list.get_available())
	return talks

## Writes the name of a place for a moment.
func show_name(text: String) -> void:
	if name_tween:
		name_tween.kill()
	name_label.text = text
	name_label.modulate.a = 0.0
	if text == "":
		return
	name_tween = create_tween()
	name_tween.tween_interval(NAME_DELAY)
	name_tween.tween_property(name_label, "modulate:a", 1.0, 0.5)
	name_tween.tween_interval(2.0)
	name_tween.tween_property(name_label, "modulate:a", 0.0, 0.8)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("map") and GameManager.can_open_menu and GameManager.can_act and not SceneFlow.is_changing and not UI.is_locked:
		get_viewport().set_input_as_handled()
		if GameManager.world_map and GameManager.world_map.shows(scene_file_path):
			GameManager.change_game_state(GameManager.GameStates.MENU)
			get_tree().root.add_child((load(MAP_MENU) as PackedScene).instantiate())
		else:
			Audio.play_sfx(Audio.sounds.cancel)

## The name of the map goes first, when the player arrives.
## The area where the player is, if it has a name, or the map.
func get_place_name() -> String:
	return region if region else display_name if display_name else scene_file_path.get_file().get_basename().capitalize()

func _on_region_entered(body: Node3D, zone: EncounterZone3D) -> void:
	if body != player or region == zone.display_name:
		return
	region = zone.display_name
	if name_tween == null or not name_tween.is_running():
		show_name(region)

func _on_region_exited(body: Node3D, zone: EncounterZone3D) -> void:
	if body == player and region == zone.display_name:
		region = ""
