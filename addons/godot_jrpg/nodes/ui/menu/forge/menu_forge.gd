## The anvil. The player chooses a blow, and then where it goes, until every bar is in the green or they stop. The rules
## are in [ForgeWork].
class_name MenuForge extends Control

## Before it closes, in seconds.
const END_TIME := 1.6

@export var row_scene: PackedScene

@onready var icon_rect: TextureRect = %Icon
@onready var title: Label = %Title
@onready var hint: Label = %Hint
@onready var blows: VBoxContainer = %Blows
@onready var focus_label: Label = %FocusLabel
@onready var focus_bar: ProgressBar = %Focus
@onready var heat_label: Label = %HeatLabel
@onready var heat_bar: ProgressBar = %Heat
@onready var parts: GridContainer = %Parts
@onready var description: Label = %Description

## Set them before it opens.
var item: ItemEquippable
var works: int = 0
var rng := RandomNumberGenerator.new()

## How it turned out: 2 is "+2".
var plus: int = 0
var work: ForgeWork
## By their place in the list.
var known: Array[ForgeWork.Blow] = []
var blow: ForgeWork.Blow = ForgeWork.Blow.STRIKE
var part: int = 0
var is_choosing_part: bool = false
var is_done: bool = false

func _ready() -> void:
	MenuManager.register_menu(self)
	work = ForgeWork.new(item.get_slot_name(), works, rng)
	icon_rect.texture = item.icon
	title.text = tr(item.display_name)
	parts.columns = work.shape.x
	for i in work.goals.size():
		var button := ForgePart.new(work, i)
		button.pressed.connect(_on_part_pressed.bind(i))
		button.focus_entered.connect(_on_part_focused.bind(i))
		parts.add_child(button)
	for kind: ForgeWork.Blow in ForgeWork.BLOWS:
		if work.is_known(kind):
			var row := add_row(tr(ForgeWork.BLOWS[kind].name), str(ForgeWork.BLOWS[kind].cost))
			row.pressed.connect(_on_blow_pressed.bind(kind))
			row.focus_entered.connect(_on_blow_focused.bind(kind))
			known.append(kind)
	var stop := add_row(tr("It is done"), "")
	stop.pressed.connect(finish)
	stop.focus_entered.connect(_on_stop_focused)
	MemberMenu.close_list(blows)
	keep_focus_in_parts()
	show_state()
	go_to_blows()

func _exit_tree() -> void:
	MenuManager.unregister_menu(self)

## Leaving in the middle is the same as saying that it is done.
func handle_back() -> bool:
	if is_choosing_part:
		go_to_blows()
	elif not is_done:
		(blows.get_child(-1) as Control).grab_focus()
	return true

func _unhandled_input(event: InputEvent) -> void:
	if UI.is_locked or is_done or not is_choosing_part:
		return
	for action: String in ["previous", "next"]:
		if event.is_action_pressed(action):
			get_viewport().set_input_as_handled()
			blow = known[posmod(known.find(blow) + (1 if action == "next" else -1), known.size())]
			show_blow()

func add_row(text: String, side: String) -> Button:
	var row: Button = row_scene.instantiate()
	row.text = text
	row.get_node("Price").text = side
	blows.add_child(row)
	return row

func keep_focus_in_parts() -> void:
	var buttons := parts.get_children()
	for i in buttons.size():
		var button := buttons[i] as Control
		var column := i % work.shape.x
		for pair: Array in [["left", i - 1, column > 0], ["right", i + 1, column < work.shape.x - 1], ["top", i - work.shape.x, i >= work.shape.x],
				["bottom", i + work.shape.x, i + work.shape.x < buttons.size()]]:
			button.set("focus_neighbor_" + pair[0], (buttons[pair[1]] if pair[2] else button).get_path())

func go_to_blows() -> void:
	is_choosing_part = false
	hint.text = tr("How will you hit it?")
	show_reach()
	(blows.get_child(known.find(blow)) as Control).grab_focus()

func go_to_parts() -> void:
	is_choosing_part = true
	(parts.get_child(part) as Control).grab_focus()
	show_blow()

# --- What it shows ---
func show_state() -> void:
	focus_label.text = tr("Focus: %d") % work.focus
	focus_bar.value = float(work.focus) / work.max_focus
	heat_label.text = tr("Heat: %d%%") % roundi(work.heat * 100.0)
	heat_bar.value = work.heat
	for i in known.size():
		(blows.get_child(i) as Control).modulate.a = 1.0 if work.can_do(known[i]) else 0.45

func show_blow() -> void:
	hint.text = "%s  (%d)" % [tr(ForgeWork.BLOWS[blow].name), ForgeWork.BLOWS[blow].cost]
	description.text = tr(ForgeWork.BLOWS[blow].about) + " " + tr("The light part shows where it can get.")
	show_reach()

func show_reach() -> void:
	var reached: Array[int] = []
	if is_choosing_part and work.can_do(blow):
		reached = work.get_reached(blow, part)
	for button: ForgePart in parts.get_children():
		button.reach = work.get_range(blow) if button.part in reached else Vector2.ZERO

# --- Signals ---
func _on_blow_focused(kind: ForgeWork.Blow) -> void:
	is_choosing_part = false
	blow = kind
	description.text = tr(ForgeWork.BLOWS[kind].about)
	show_reach()

func _on_stop_focused() -> void:
	is_choosing_part = false
	show_reach()
	description.text = tr("As it is now, it will be: %s") % tr(item.get_improved(maxi(work.get_plus(), item.plus)).display_name)

func _on_blow_pressed(kind: ForgeWork.Blow) -> void:
	if is_done:
		return
	blow = kind
	if not work.can_do(kind):
		refuse()
	elif kind == ForgeWork.Blow.HEAT:
		do_blow()
		_on_blow_focused(kind)
	else:
		go_to_parts()

func _on_part_focused(index: int) -> void:
	# The mouse can come here from the blows.
	is_choosing_part = true
	part = index
	show_blow()

func _on_part_pressed(index: int) -> void:
	if is_done:
		return
	part = index
	if not work.can_do(blow):
		refuse()
		return
	do_blow()

func refuse() -> void:
	Audio.play_sfx(Audio.sounds.denied)
	description.text = tr("The metal can't get hotter.") if blow == ForgeWork.Blow.HEAT and work.heat >= 1.0 else tr("There isn't enough focus left for it.")

func do_blow() -> void:
	var reached := work.get_reached(blow, part)
	var perfect: Array[int] = work.hit(blow, part)
	Audio.play_sfx(Audio.sounds.hammer_perfect if perfect else Audio.sounds.hammer)
	for index in reached:
		(parts.get_child(index) as ForgePart).show_blow()
	show_state()
	show_blow()
	if perfect:
		description.text = tr("Just right!")
	if work.is_over():
		finish()

func finish() -> void:
	if is_done:
		return
	is_done = true
	plus = work.get_plus()
	hint.text = ""
	description.text = tr("Beautiful work: %s!") % tr(item.get_improved(plus).display_name) if plus > item.plus else tr("It is done.")
	await get_tree().create_timer(END_TIME).timeout
	queue_free()
