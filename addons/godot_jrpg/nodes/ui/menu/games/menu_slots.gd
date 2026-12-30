## A [SlotMachine]. A button for each number of lines turns the reels, and then each press stops one.
class_name MenuSlots extends Control

const LINE_COLORS: Array[Color] = [Color(1.0, 0.32, 0.3), Color(0.35, 0.65, 1.0), Color(0.3, 0.85, 0.45), Color(1.0, 0.72, 0.2), Color(0.85, 0.45, 1.0)]
## The reels stop alone after this, in seconds.
const TURN_TIME := 1.6
const NEXT_TIME := 0.7

@export var bet_scene: PackedScene

@onready var title: Label = %Title
@onready var tokens_label: Label = %Tokens
@onready var reel_box: HBoxContainer = %Reels
@onready var lines_view: Control = %Lines
@onready var prizes: GridContainer = %Prizes
@onready var text: Label = %Text
@onready var bets: HBoxContainer = %Bets

## Set it before it opens.
var game: SlotMachine
var party: Party = GameManager.party
var rng := RandomNumberGenerator.new()
var reels: Array[SlotReel] = []
var spin: SlotMachine.Spin
var line_count: int = 1
var is_spinning: bool = false
## Of the reels that stopped or are stopping.
var stopped_count: int = 0
var time_left: float = 0.0
var blink: float = 0.0

func _ready() -> void:
	MenuManager.register_menu(self)
	title.text = tr(game.display_name)
	for i in SlotMachine.REELS:
		var reel := reel_box.get_child(i) as SlotReel
		reel.symbols = game.symbols
		reel.strip = game.make_reel(i)
		reel.place = rng.randi_range(0, reel.strip.size() - 1)
		reel.stopped.connect(_on_reel_stopped)
		reels.append(reel)
	for symbol in game.symbols:
		add_prize(symbol, SlotMachine.REELS, symbol.three)
		if symbol.two > 0:
			add_prize(symbol, 2, symbol.two)
	for count in SlotMachine.LINE_CHOICES:
		var button: Button = bet_scene.instantiate()
		button.text = "%s: %d" % [tr("1 line") if count == 1 else tr("%d lines") % count, game.get_price(count)]
		button.pressed.connect(play.bind(count))
		button.focus_entered.connect(show_lines.bind(count))
		bets.add_child(button)
	lines_view.draw.connect(_on_lines_draw)
	update_tokens()
	text.text = tr("How many lines?")
	bets.get_child(0).grab_focus()

func _exit_tree() -> void:
	MenuManager.unregister_menu(self)

## Nobody leaves while it turns.
func handle_back() -> bool:
	return is_spinning

func add_prize(symbol: SlotSymbol, count: int, tokens: int) -> void:
	var icons := HBoxContainer.new()
	icons.add_theme_constant_override("separation", 1)
	for i in count:
		var icon := TextureRect.new()
		icon.texture = symbol.icon
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.custom_minimum_size = Vector2.ONE * 24.0
		icons.add_child(icon)
	prizes.add_child(icons)
	var label := Label.new()
	label.text = "x%d" % tokens
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	prizes.add_child(label)

func update_tokens() -> void:
	tokens_label.text = Shop.name_tokens(party.tokens)
	for i in bets.get_child_count():
		(bets.get_child(i) as Button).modulate.a = 1.0 if party.tokens >= game.get_price(SlotMachine.LINE_CHOICES[i]) else 0.45

func show_lines(count: int) -> void:
	line_count = count
	spin = null
	lines_view.queue_redraw()

# --- A turn ---
func play(count: int) -> void:
	if is_spinning:
		return
	show_lines(count)
	if party.tokens < game.get_price(count):
		Audio.play_sfx(Audio.sounds.denied)
		text.text = tr("You don't have enough %s.") % tr(Shop.TOKEN_NAME)
		return
	party.add_tokens(-game.get_price(count))
	update_tokens()
	spin = game.spin(rng, count)
	is_spinning = true
	stopped_count = 0
	time_left = TURN_TIME
	text.text = tr("Press %s to stop them.") % ButtonNames.get_for(&"ui_accept")
	for reel in reels:
		reel.start()
	Audio.play_sfx(Audio.sounds.reels)
	lines_view.queue_redraw()

func stop_next() -> void:
	if stopped_count < reels.size():
		reels[stopped_count].stop(spin.stops[stopped_count])
		stopped_count += 1
		time_left = NEXT_TIME

func _process(delta: float) -> void:
	if is_spinning:
		time_left -= delta
		if time_left <= 0.0:
			stop_next()
	elif spin and spin.lines:
		blink += delta
		lines_view.queue_redraw()

func _input(event: InputEvent) -> void:
	if not is_spinning:
		return
	var is_click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if event.is_action_pressed("ui_accept") or is_click:
		stop_next()
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventMouseButton:
		# The cancel key still goes to the MenuManager, which asks handle_back().
		if not event.is_action("cancel"):
			get_viewport().set_input_as_handled()

func _on_reel_stopped() -> void:
	Audio.play_sfx(Audio.sounds.reel_stop)
	if is_spinning and stopped_count == reels.size() and not reels.any(func(reel: SlotReel): return reel.is_turning or reel.tween.is_running() and reel != reels.back()):
		finish()

func finish() -> void:
	is_spinning = false
	blink = 0.0
	party.add_tokens(spin.prize)
	update_tokens()
	lines_view.queue_redraw()
	if spin.prize == 0:
		text.text = tr("Nothing this time.")
		return
	var is_jackpot := game.is_jackpot(spin.prize)
	Audio.play_sfx(Audio.sounds.jackpot if is_jackpot else Audio.sounds.tokens)
	text.text = (tr("Jackpot! You win %s!") if is_jackpot else tr("You win %s!")) % Shop.name_tokens(spin.prize)

## The lines of the bet, or the ones that won.
func _on_lines_draw() -> void:
	if is_spinning:
		return
	var is_result := spin != null
	for i in line_count:
		if is_result and not spin.lines.has(i):
			continue
		var points: PackedVector2Array = []
		for reel in SlotMachine.REELS:
			var box := reels[reel].get_rect()
			points.append(box.position + Vector2(box.size.x / 2.0, box.size.y * (SlotMachine.LINES[i][reel] + 0.5) / SlotMachine.ROWS))
		points.insert(0, points[0].lerp(points[1], -0.42))
		points.append(points[-1].lerp(points[-2], -0.42))
		var strength := 0.75 + 0.25 * sin(blink * 9.0) if is_result else 0.45
		lines_view.draw_polyline(points, Color(0.1, 0.05, 0.1, strength * 0.7), 8.0, true)
		lines_view.draw_polyline(points, Color(LINE_COLORS[i], strength), 5.0, true)
