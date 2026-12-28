## The player presses [code]party_talk[/code] and the party says what they think about the place and the story. What is
## new goes first, and then they repeat what they said. A [Map3D] makes it.
class_name PartyChat extends Node

const ACTION := &"party_talk"
const MARK := "..."
## How long the mark is seen when there is something new to say, in seconds.
const MARK_TIME := 6.0
const MARK_FADE := 0.4
## Between two looks for something new, in seconds.
const INTERVAL := 0.5

var map: Map3D
## The last one that was said on this map.
var last: PartyTalk
## The one that the mark was shown for.
var announced: PartyTalk
var mark: FloatingText3D
var wait: float = INTERVAL
var mark_time: float = 0.0

func _init(_map: Map3D) -> void:
	map = _map
	name = "PartyChat"

func _ready() -> void:
	mark = FloatingText3D.new()
	mark.text = MARK
	mark.font_size = 90
	add_child(mark)

func _unhandled_input(event: InputEvent) -> void:
	if InputMap.has_action(ACTION) and event.is_action_pressed(ACTION) and GameManager.can_act and not SceneFlow.is_changing:
		get_viewport().set_input_as_handled()
		talk()

## The ones of the map, and then the ones of the game.
func get_available() -> Array[PartyTalk]:
	var talks: Array[PartyTalk] = []
	for list: PartyTalkList in [map.party_talks, GameManager.party_talks]:
		if list:
			talks.append_array(list.get_available())
	return talks

func find_next() -> PartyTalk:
	var talks := get_available()
	for talk in talks:
		if talk.is_new():
			return talk
	return talks[(talks.find(last) + 1) % talks.size()] if talks else null

func talk() -> void:
	var next := find_next()
	if next == null:
		Audio.play_sfx(Audio.sounds.cancel)
		return
	last = next
	mark_time = 0.0
	GameManager.set_switch(next.get_switch_name())
	if map.followers:
		map.followers.is_talking = true
	GameManager.change_game_state(GameManager.GameStates.MAP_ACT)
	await CommandTalk.create(next.lines).execute(CommandContext.new(null, map))
	if is_instance_valid(map) and map.followers:
		map.followers.is_talking = false
	if GameManager.game_state == GameManager.GameStates.MAP_ACT:
		GameManager.change_game_state(GameManager.GameStates.MAP)

# --- The mark ---
func _process(delta: float) -> void:
	if not GameManager.can_act or SceneFlow.is_changing:
		mark.hide()
		return
	wait -= delta
	if wait <= 0.0:
		wait = INTERVAL
		look_for_news()
	mark_time = maxf(mark_time - delta, 0.0)
	var visual := map.followers.get_first_visual() if map.followers and mark_time > 0.0 else null
	mark.visible = visual != null
	if visual:
		mark.modulate.a = minf(mark_time / MARK_FADE, 1.0)
		mark.outline_modulate.a = mark.modulate.a
		mark.global_position = visual.global_position + Vector3.UP * (visual.height + 0.1)

func look_for_news() -> void:
	var next := find_next()
	if next and next.is_new() and next != announced:
		announced = next
		mark_time = MARK_TIME
