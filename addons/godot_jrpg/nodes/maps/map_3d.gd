## A place where the player walks. Inherit [code]map_3d.tscn[/code] and add the scenery, the lights, the
## [MapEvent3D]s and one [Marker3D] for each place where the player can appear.
class_name Map3D extends Node3D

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

@onready var player_camera: PhantomCamera3D = $PlayerCamera
@onready var follow_camera: FollowCamera3D = $FollowCamera
@onready var name_label: Label = %MapName

var player: FieldPlayer3D
## Used by the events. See [CommandMoveCamera].
var scene_camera: SceneCamera3D
var random_encounters: RandomEncounters
## Null if the map doesn't show them.
var followers: PartyFollowers3D
## Who plays a member of the party in a scene, while the player and the followers are hidden. See [CampScene3D].
var stand_ins: Dictionary[Player, CharacterVisual3D] = {}

func _ready() -> void:
	GameManager.change_game_state(GameManager.GameStates.MAP)
	scene_camera = SceneCamera3D.new()
	add_child(scene_camera)
	add_player()
	if day_look:
		add_child(DayLight3D.new(day_look, self))
	Audio.play_music(music)
	show_name()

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

## What the party can say now: about the map, and then anywhere.
func get_party_talks() -> Array[PartyTalk]:
	var talks: Array[PartyTalk] = []
	for list: PartyTalkList in [party_talks, GameManager.party_talks]:
		if list:
			talks.append_array(list.get_available())
	return talks

func show_name() -> void:
	name_label.text = display_name
	name_label.modulate.a = 0.0
	if display_name == "":
		return
	var tween := create_tween()
	tween.tween_interval(1.0)
	tween.tween_property(name_label, "modulate:a", 1.0, 0.5)
	tween.tween_interval(2.0)
	tween.tween_property(name_label, "modulate:a", 0.0, 0.8)
