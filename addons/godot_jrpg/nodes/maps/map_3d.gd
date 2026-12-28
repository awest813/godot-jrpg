## A place where the player walks. Inherit [code]map_3d.tscn[/code] and add the scenery, the lights, the
## [MapEvent3D]s and one [Marker3D] for each place where the player can appear.
class_name Map3D extends Node3D

## Shown when the player arrives. Leave it empty to show nothing.
@export var display_name: String
## Empty goes on with the one of the map before.
@export var music: Music
## The sound of the place, like birds or wind.
@export var ambience: Music
## The steps of the player. Empty is the one of [SystemSounds].
@export var footstep: SFX
## The random battles of the whole map. An [EncounterZone3D] has its own.
@export var encounters: EncounterTable
## The rest of the party walks behind the player.
@export var shows_party: bool = true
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

func _ready() -> void:
	GameManager.change_game_state(GameManager.GameStates.MAP)
	scene_camera = SceneCamera3D.new()
	add_child(scene_camera)
	add_player()
	Audio.play_music(music)
	show_name()

## Also after a battle, which takes the map out of the tree.
func _enter_tree() -> void:
	Audio.play_ambience(ambience)

func _exit_tree() -> void:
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
	if shows_party:
		followers = PartyFollowers3D.new()
		followers.player = player
		add_child(followers)
	if shows_prompts:
		var prompt := ActionPrompt3D.new()
		prompt.player = player
		add_child(prompt)
	random_encounters = RandomEncounters.new(self)
	add_child(random_encounters)
	player.walked.connect(random_encounters._on_player_walked)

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
