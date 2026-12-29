## The box where characters talk. Dialogue Manager opens it.
##
## The faces come from the [SpeakerCast] of the game, or from the party. A line can have tags:
## [code][#mood=angry][/code] shows another face of the speaker, and [code][#animation=victory][/code] plays an
## animation of their character on the map. Holding cancel goes fast, and up shows what was said.
class_name DialogueBalloon extends CanvasLayer

## A new line is on the screen.
signal line_shown(line: DialogueLine)

## How long cancel is held before the texts go fast, and how long each one stays then, in seconds.
const HOLD_TIME := 0.4
const FAST_LINE_TIME := 0.07
## How long a text stays when it goes on alone: always, and for each letter.
const AUTO_TIME := 1.0
const AUTO_LETTER_TIME := 0.045
## One of this many letters is heard.
const VOICE_STEP := 3
const LOG_SPEED := 260.0

@onready var box: PanelContainer = %Box
@onready var name_box: PanelContainer = %NameBox
@onready var name_label: Label = %NameLabel
@onready var dialogue_label: DialogueLabel = %DialogueLabel
@onready var progress: Label = %Progress
@onready var responses: VBoxContainer = %Responses
@onready var responses_box: PanelContainer = %ResponsesBox
@onready var face: TextureRect = %Face
@onready var log_box: PanelContainer = %LogBox
@onready var log_scroll: ScrollContainer = %LogScroll
@onready var log_label: Label = %LogLabel

var resource: DialogueResource
var extra_game_states: Array = []
var line: DialogueLine
## What was said, for the log.
var said: PackedStringArray = []
var voice_pitch: float = 1.0
var hold_time: float = 0.0
var shown_time: float = 0.0

func _ready() -> void:
	hide()
	dialogue_label.spoke.connect(_on_letter_spoken)

func _process(delta: float) -> void:
	progress.visible = is_waiting()
	progress.modulate.a = 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.008)
	if log_box.visible:
		log_scroll.scroll_vertical += int(Input.get_axis("up", "down") * LOG_SPEED * delta)
		return
	hold_time = hold_time + delta if Input.is_action_pressed("cancel") and not UI.is_locked else 0.0
	shown_time = shown_time + delta if is_waiting() else 0.0
	if hold_time > HOLD_TIME and line:
		if dialogue_label.is_typing:
			dialogue_label.skip_typing()
		elif is_waiting() and shown_time > FAST_LINE_TIME:
			go_to_next()
	elif GameSettings.auto_text and is_waiting() and shown_time > AUTO_TIME + AUTO_LETTER_TIME * dialogue_label.get_total_character_count():
		go_to_next()

## A whole text is on the screen, and it doesn't ask anything.
func is_waiting() -> bool:
	return line != null and line.responses.is_empty() and not dialogue_label.is_typing

func start(_resource: DialogueResource, title: String, _extra_game_states: Array = []) -> void:
	resource = _resource
	extra_game_states = [self] + _extra_game_states
	show_line(await resource.get_next_dialogue_line(title, extra_game_states))

func show_line(_line: DialogueLine) -> void:
	line = _line
	if line == null:
		queue_free()
		return
	show()
	name_box.visible = line.character != ""
	name_label.text = tr(line.character, "dialogue")
	responses_box.hide()
	show_speaker()
	line_shown.emit(line)
	dialogue_label.seconds_per_step = GameSettings.get_text_speed()
	dialogue_label.dialogue_line = line
	if line.text:
		dialogue_label.type_out()
		await dialogue_label.finished_typing
	if line == _line and line.responses:
		show_responses()

# --- Who talks ---
func show_speaker() -> void:
	var speaker := GameManager.cast.find(line.character) if GameManager.cast else null
	var member := find_member(line.character)
	voice_pitch = speaker.voice_pitch if speaker else 1.0
	face.texture = speaker.get_face(line.get_tag_value("mood")) if speaker else null
	if face.texture == null and member:
		face.texture = member.face
	face.visible = face.texture != null
	name_label.add_theme_color_override("font_color", speaker.color if speaker else Color(1.0, 0.86, 0.45))
	var animation := line.get_tag_value("animation")
	if animation:
		var body := find_body(member)
		if body:
			CharacterMover.play(body, animation)

func find_member(member_name: String) -> Player:
	for member: Player in GameManager.party.get_members():
		if member.name == member_name:
			return member
	return null

## The character of the map who says the line: the player, an event with the name of the speaker, or the event
## that is running.
func find_body(member: Player) -> Node3D:
	var map := SceneFlow.get_active_scene() as Map3D
	# A battle takes the map away, and shows its own characters.
	if map == null or not map.is_inside_tree():
		return null
	if member and map.stand_ins.has(member):
		return map.stand_ins[member]
	if member and member == map.player.leader:
		return map.player
	var found := map.find_child(line.character.to_pascal_case(), true, false) as Node3D if line.character else null
	if found:
		return found
	if member and map.followers and map.followers.get_visual(member):
		return map.followers.get_visual(member)
	return null if member else EventRunner.current_event

# --- Answers ---
func show_responses() -> void:
	for button in responses.get_children():
		responses.remove_child(button)
		button.queue_free()
	for response in line.responses:
		var button := Button.new()
		button.text = response.text
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.disabled = not response.is_allowed
		button.pressed.connect(_on_response_pressed.bind(response))
		responses.add_child(button)
	responses_box.show()
	for button: Button in responses.get_children():
		if not button.disabled:
			button.grab_focus()
			break

func go_on(next_id: String) -> void:
	show_line(await resource.get_next_dialogue_line(next_id, extra_game_states))

func go_to_next() -> void:
	var next_id := line.next_id
	remember("")
	line = null
	go_on(next_id)

# --- Log ---
func remember(answer: String) -> void:
	if line.text:
		var text := dialogue_label.get_parsed_text()
		said.append("%s: %s" % [tr(line.character, "dialogue"), text] if line.character else text)
	if answer:
		said.append("> " + answer)

func show_log() -> void:
	log_label.text = "\n".join(said)
	log_box.show()
	# The size of the text is known after the containers were sorted.
	await log_scroll.get_v_scroll_bar().changed
	log_scroll.scroll_vertical = int(log_scroll.get_v_scroll_bar().max_value)

func _input(event: InputEvent) -> void:
	if line == null or UI.is_locked:
		return
	var is_pressed: bool = event.is_action_pressed("ui_accept") or event.is_action_pressed("action") \
			or event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if log_box.visible:
		if is_pressed or event.is_action_pressed("cancel"):
			log_box.hide()
		get_viewport().set_input_as_handled()
	elif dialogue_label.is_typing:
		if is_pressed or event.is_action_pressed("cancel"):
			dialogue_label.skip_typing()
			get_viewport().set_input_as_handled()
	elif line.responses.is_empty():
		if is_pressed:
			get_viewport().set_input_as_handled()
			go_to_next()
		elif event.is_action_pressed("up") and said:
			get_viewport().set_input_as_handled()
			show_log()

func _on_letter_spoken(_letter: String, index: int, _speed: float) -> void:
	if index % VOICE_STEP == 0 and voice_pitch > 0.0:
		Audio.play_sfx(Audio.sounds.text, 0.0, voice_pitch)

func _on_response_pressed(response: DialogueResponse) -> void:
	Audio.play_sfx(Audio.sounds.select)
	remember(response.text)
	line = null
	go_on(response.next_id)
