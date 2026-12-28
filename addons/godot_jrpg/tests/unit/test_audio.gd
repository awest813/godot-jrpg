## The music, the short tunes and the sounds. Without speakers, everything runs the same.
extends TestCase

const MUSIC := "res://addons/godot_jrpg/resources/audio/music/"

var town: Music = load(MUSIC + "town.tres")
var battle: Music = load(MUSIC + "battle.tres")
var item_found: Music = load(MUSIC + "item_found.tres")

func after_each() -> void:
	Audio.stop_music(0.0)
	Audio.play_ambience(null, 0.0)

func count_players() -> int:
	return Audio.get_children().filter(func(node: Node): return node is AudioStreamPlayer and not node.is_queued_for_deletion()).size()

func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func test_the_same_music_goes_on() -> void:
	Audio.play_music(town)
	var player := Audio.music_player
	Audio.play_music(town)
	Audio.play_music(null)
	check_eq(Audio.music_player, player, "it doesn't start again")
	Audio.play_music(battle, 0.1)
	check(Audio.music_player != player, "another one does")
	await wait(0.3)
	check(not is_instance_valid(player), "the first one went away")

func test_music_goes_on_where_it_was() -> void:
	Audio.play_music(town, 0.0, 12.0)
	await wait(0.2)
	var state := Audio.get_music_state()
	check(state.position >= 12.0, "the position")
	Audio.play_music(battle, 0.0)
	Audio.restore_music(state, 0.0)
	await wait(0.1)
	check_eq(Audio.music, town, "the music")
	check(Audio.music_player.get_playback_position() >= 12.0, "it goes on")
	Audio.stop_music(0.0)
	state = Audio.get_music_state()
	Audio.play_music(battle)
	Audio.restore_music(state, 0.0)
	check(Audio.music == null, "silence comes back too")

func test_short_tunes_lower_the_music() -> void:
	Audio.play_music(town)
	Audio.play_jingle(item_found)
	await wait(0.3)
	check_near(Audio.music_player.volume_db, town.volume_db + Audio.JINGLE_VOLUME, "lower", 0.5)
	# The first one must also end for whoever waits for it.
	var ended: Array[bool] = [false]
	var play := func() -> void:
		await Audio.play_jingle(item_found)
		ended[0] = true
	play.call()
	Engine.time_scale = 10.0
	Audio.play_jingle(item_found)
	await wait(item_found.stream.get_length() + 1.5)
	Engine.time_scale = 1.0
	check(ended[0], "the one that was replaced ended")
	check_near(Audio.music_player.volume_db, town.volume_db, "as before", 0.5)
	check_eq(count_players(), 1, "only the music is left")

func test_sounds_at_the_same_time_are_one() -> void:
	var sfx := (load("res://addons/godot_jrpg/resources/audio/sfx/battle/hit.tres") as SFX).duplicate() as SFX
	var before := count_players()
	for i in 4:
		Audio.play_sfx(sfx)
	Audio.play_sfx(null)
	check_eq(count_players(), before + 1, "one player")

func test_loops() -> void:
	var stream := town.get_stream() as AudioStreamOggVorbis
	check(stream.loop, "the town repeats")
	check_near(stream.loop_offset, town.loop_start, "from here", 0.001)
	check(not (item_found.get_stream() as AudioStreamOggVorbis).loop, "a short tune doesn't")
	for file in DirAccess.get_files_at(MUSIC):
		if file.ends_with(".tres"):
			var music: Music = load(MUSIC + file)
			check(not music.loop or music.loop_start < music.stream.get_length() - 5.0, "%s starts again inside it" % file)

func test_the_game_has_all_its_sounds() -> void:
	for property in Audio.sounds.get_property_list():
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var sound: Resource = Audio.sounds.get(property.name)
			check(sound != null and sound.stream != null, property.name)

func test_commands() -> void:
	var context := CommandContext.new()
	var play := CommandPlayMusic.new()
	play.music = battle
	play.execute(context)
	check_eq(Audio.music, battle, "play")
	CommandStopMusic.new().execute(context)
	check(Audio.music == null, "stop")
