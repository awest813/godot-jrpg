## Plays the sounds, the music and the sound of the places.
##
## The music goes on when the same one is asked again, and changes with a fade. A battle keeps the state of the
## music with [method get_music_state], so the map goes on where it was.
extends Node

const FADE_TIME := 0.8
## A sound that starts again so soon is only louder, not another one: a spell on four enemies.
const SHORTEST_GAP := 0.04
const JINGLE_VOLUME := -30.0
const SILENCE := -60.0

## See [ProjectOptions].
@export var sounds: SystemSounds

## Null is silence.
var music: Music
var music_player: AudioStreamPlayer
var ambience: Music
var ambience_player: AudioStreamPlayer
var jingle_player: AudioStreamPlayer
var duck_tween: Tween
var is_sound_canceled: bool
## When each sound started, in milliseconds.
var last_times: Dictionary[SFX, int] = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	sounds = ProjectOptions.get_resource(ProjectOptions.SOUNDS, sounds) as SystemSounds

# --- Sounds ---
## Returns when it ended. Null does nothing.
func play_sfx(sfx: SFX, volume_db: float = 0.0, pitch_scale: float = 1.0) -> void:
	if sfx == null or not can_play(sfx):
		return
	var player := AudioStreamPlayer.new()
	player.bus = sfx.bus
	player.stream = sfx.stream
	player.volume_db = sfx.volume_db + volume_db
	player.pitch_scale = sfx.get_pitch() * pitch_scale
	add_child(player)
	player.play()
	await player.finished
	player.queue_free()

## Plays a sound at a position of the map. It frees itself at the end.
func play_sfx_3d(sfx: SFX, position: Vector3, parent: Node = null) -> void:
	if sfx == null or not can_play(sfx):
		return
	var player := AudioStreamPlayer3D.new()
	player.stream = sfx.stream
	player.bus = sfx.bus
	player.volume_db = sfx.volume_db
	player.pitch_scale = sfx.get_pitch()
	player.finished.connect(player.queue_free)
	(parent if parent else SceneFlow.get_active_scene()).add_child(player)
	player.global_position = position
	player.play()

func can_play(sfx: SFX) -> bool:
	if sfx.stream == null:
		push_warning("[Audio] The SFX has no stream.")
		return false
	var now := Time.get_ticks_msec()
	if now - last_times.get(sfx, -1000) < SHORTEST_GAP * 1000.0:
		return false
	last_times[sfx] = now
	return true

## This function is used to cancel sounds played by UIButton when exiting or entering focus. Use Audio.cancel_sound() on the UIButton object to deny the sound.
func cancel_sound() -> void:
	is_sound_canceled = true
	await get_tree().process_frame
	is_sound_canceled = false

# --- Music ---
## Null does nothing: see [method stop_music]. [param from] is in seconds.
func play_music(new_music: Music, fade_time: float = FADE_TIME, from: float = 0.0) -> void:
	if new_music == null or new_music == music:
		return
	stop_music(fade_time)
	if new_music.stream == null:
		push_warning("[Audio] The music has no stream.")
		return
	music = new_music
	# From the start, a tune begins at once: a fade would hide its first notes.
	music_player = start(music, fade_time if from > 0.0 else 0.0, from)
	if jingle_player:
		duck(JINGLE_VOLUME, 0.0)

func stop_music(fade_time: float = FADE_TIME) -> void:
	if duck_tween:
		duck_tween.kill()
	if music_player:
		fade_out(music_player, fade_time)
	music_player = null
	music = null

## What is playing, to come back to it with [method restore_music].
func get_music_state() -> Dictionary:
	return {music = music, position = music_player.get_playback_position() if music_player else 0.0}

func restore_music(state: Dictionary, fade_time: float = FADE_TIME) -> void:
	if state.music:
		play_music(state.music, fade_time, state.position)
	else:
		stop_music(fade_time)

## Plays a short tune while the music waits in silence. Returns when it ended.
func play_jingle(jingle: Music) -> void:
	if jingle == null or jingle.stream == null:
		return
	if jingle_player:
		jingle_player.stop()
	var player := start(jingle, 0.0)
	jingle_player = player
	duck(JINGLE_VOLUME, 0.15)
	# The time of the game, which can be faster than the one of the sound.
	await get_tree().create_timer(jingle.stream.get_length() / jingle.pitch_scale).timeout
	player.queue_free()
	# Another one may have started.
	if jingle_player == player:
		jingle_player = null
		duck(0.0, 0.8)

## Changes the volume of the music, from its own one.
func duck(volume_db: float, time: float) -> void:
	if duck_tween:
		duck_tween.kill()
	if music_player == null:
		return
	if time <= 0.0:
		music_player.volume_db = music.volume_db + volume_db
		return
	duck_tween = create_tween()
	duck_tween.tween_property(music_player, "volume_db", music.volume_db + volume_db, time)

# --- Places ---
## The sound of a place, below the music. Null is silence.
func play_ambience(new_ambience: Music, fade_time: float = FADE_TIME) -> void:
	if new_ambience == ambience:
		return
	if ambience_player:
		fade_out(ambience_player, fade_time)
	ambience_player = null
	ambience = new_ambience
	if ambience and ambience.stream:
		ambience_player = start(ambience, fade_time, 0.0, &"SFX")

# --- Players ---
func start(tune: Music, fade_time: float, from: float = 0.0, bus: StringName = &"") -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = bus if bus else tune.bus
	player.stream = tune.get_stream()
	player.pitch_scale = tune.pitch_scale
	player.volume_db = tune.volume_db
	add_child(player)
	player.play(from)
	if fade_time > 0.0:
		player.volume_linear = 0.0
		player.create_tween().tween_property(player, "volume_linear", db_to_linear(tune.volume_db), fade_time)
	return player

func fade_out(player: AudioStreamPlayer, time: float) -> void:
	if time <= 0.0:
		player.stop()
		player.queue_free()
		return
	var tween := player.create_tween()
	tween.tween_property(player, "volume_db", SILENCE, time)
	tween.tween_callback(player.queue_free)
