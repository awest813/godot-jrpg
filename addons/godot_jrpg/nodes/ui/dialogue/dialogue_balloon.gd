## The box where characters talk. Dialogue Manager opens it.
class_name DialogueBalloon extends CanvasLayer

@onready var box: PanelContainer = %Box
@onready var name_box: PanelContainer = %NameBox
@onready var name_label: Label = %NameLabel
@onready var dialogue_label: DialogueLabel = %DialogueLabel
@onready var progress: Label = %Progress
@onready var responses: VBoxContainer = %Responses
@onready var responses_box: PanelContainer = %ResponsesBox

var resource: DialogueResource
var extra_game_states: Array = []
var line: DialogueLine

func _ready() -> void:
	hide()

func _process(_delta: float) -> void:
	progress.visible = line != null and line.responses.is_empty() and not dialogue_label.is_typing
	progress.modulate.a = 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.008)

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
	dialogue_label.dialogue_line = line
	if line.text:
		dialogue_label.type_out()
		await dialogue_label.finished_typing
	if line == _line and line.responses:
		show_responses()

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

func _input(event: InputEvent) -> void:
	if line == null or UI.is_locked:
		return
	var is_pressed: bool = event.is_action_pressed("ui_accept") or event.is_action_pressed("action") \
			or event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if dialogue_label.is_typing:
		if is_pressed or event.is_action_pressed("cancel"):
			dialogue_label.skip_typing()
			get_viewport().set_input_as_handled()
	elif is_pressed and line.responses.is_empty():
		get_viewport().set_input_as_handled()
		var next_id := line.next_id
		line = null
		go_on(next_id)

func _on_response_pressed(response: DialogueResponse) -> void:
	line = null
	go_on(response.next_id)
