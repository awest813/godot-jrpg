## A playing card. It draws itself, so there are no pictures. The number is one of [PokerHand].
class_name CardView extends Button

const LETTERS: Dictionary[int, String] = {11: "J", 12: "Q", 13: "K", 14: "A"}
const PAPER := Color(0.98, 0.96, 0.9)
const RED := Color(0.8, 0.13, 0.18)
const BLACK := Color(0.13, 0.12, 0.2)
const BACK := Color(0.55, 0.13, 0.2)
const GOLD := Color(1.0, 0.82, 0.35)
const FLIP_TIME := 0.09

var card: int = PokerHand.JOKER
var is_face_up: bool = false
var is_kept: bool = false:
	set(value):
		is_kept = value
		queue_redraw()
## A dark one was not chosen.
var is_dim: bool = false:
	set(value):
		is_dim = value
		modulate = Color(0.55, 0.55, 0.6) if value else Color.WHITE
var tween: Tween

func _ready() -> void:
	flat = true
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	focus_exited.connect(_on_focus_exited)

func _on_focus_exited() -> void:
	if not Audio.is_sound_canceled:
		Audio.play_sfx(Audio.sounds.cursor)

## Shows a card at once.
func show_card(_card: int, _is_face_up: bool = true) -> void:
	card = _card
	is_face_up = _is_face_up
	is_kept = false
	is_dim = false
	queue_redraw()

## Turns it around after some seconds. Use it with [code]await[/code], or not.
func flip_to(_card: int, delay: float = 0.0) -> void:
	pivot_offset = size / 2.0
	if tween:
		tween.kill()
	scale.x = 1.0
	tween = create_tween()
	if delay > 0.0:
		tween.tween_interval(delay)
	if is_face_up:
		tween.tween_property(self, "scale:x", 0.0, FLIP_TIME)
		tween.tween_callback(func():
			is_face_up = false
			queue_redraw())
		tween.tween_property(self, "scale:x", 1.0, FLIP_TIME)
	tween.tween_property(self, "scale:x", 0.0, FLIP_TIME)
	tween.tween_callback(func():
		Audio.play_sfx(Audio.sounds.card)
		show_card(_card))
	tween.tween_property(self, "scale:x", 1.0, FLIP_TIME)
	await tween.finished

func _draw() -> void:
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(6)
	box.bg_color = PAPER if is_face_up else BACK
	box.border_color = GOLD if has_focus() or is_kept else Color(0.3, 0.2, 0.25)
	box.set_border_width_all(4 if has_focus() else 3 if is_kept else 1)
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	if not is_face_up:
		draw_back()
		return
	var middle := size / 2.0
	if card == PokerHand.JOKER:
		draw_crown(middle + Vector2(0, -4), size.x * 0.3)
		draw_centered("JOKER", Vector2(middle.x, size.y - 16.0), 12, RED)
		return
	var value := PokerHand.get_value(card)
	var suit := PokerHand.get_suit(card)
	var color := RED if suit == PokerHand.Suit.HEARTS or suit == PokerHand.Suit.DIAMONDS else BLACK
	draw_centered(LETTERS.get(value, str(value)), Vector2(size.x * 0.27, size.y * 0.2), 22, color)
	draw_suit(suit, Vector2(size.x * 0.27, size.y * 0.42), size.x * 0.1, color)
	draw_suit(suit, Vector2(size.x * 0.62, size.y * 0.68), size.x * 0.24, color)

func draw_back() -> void:
	var inside := Rect2(Vector2.ZERO, size).grow(-7.0)
	draw_rect(inside, GOLD, false, 1.5)
	var step := 11.0
	for x in range(1, int(inside.size.x / step)):
		for y in range(1, int(inside.size.y / step)):
			if (x + y) % 2 == 0:
				var at := inside.position + Vector2(x, y) * step
				draw_colored_polygon([at + Vector2(0, -4), at + Vector2(4, 0), at + Vector2(0, 4), at + Vector2(-4, 0)], Color(GOLD, 0.55))

func draw_centered(words: String, at: Vector2, font_size: int, color: Color) -> void:
	var font := get_theme_default_font()
	var width := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var up := (font.get_ascent(font_size) - font.get_descent(font_size)) / 2.0
	draw_string(font, at + Vector2(-width / 2.0, up), words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

func draw_crown(at: Vector2, radius: float) -> void:
	var points: PackedVector2Array = []
	for point: Vector2 in [Vector2(-1, 0.7), Vector2(-1.1, -0.6), Vector2(-0.5, 0.05), Vector2(0, -0.95), Vector2(0.5, 0.05), Vector2(1.1, -0.6), Vector2(1, 0.7)]:
		points.append(at + point * radius)
	draw_colored_polygon(points, Color(0.9, 0.62, 0.15))
	for point: Vector2 in [Vector2(-1.1, -0.65), Vector2(0, -1.0), Vector2(1.1, -0.65)]:
		draw_circle(at + point * radius, radius * 0.17, RED)

## Of about [param radius] on each side of its middle.
func draw_suit(suit: PokerHand.Suit, at: Vector2, radius: float, color: Color) -> void:
	match suit:
		PokerHand.Suit.DIAMONDS:
			draw_colored_polygon([at + Vector2(0, -radius * 1.2), at + Vector2(radius * 0.85, 0), at + Vector2(0, radius * 1.2), at + Vector2(-radius * 0.85, 0)], color)
		PokerHand.Suit.HEARTS:
			draw_heart(at, radius, color, 1.0)
		PokerHand.Suit.SPADES:
			draw_heart(at, radius, color, -1.0)
			draw_stem(at, radius, color)
		PokerHand.Suit.CLUBS:
			for point: Vector2 in [Vector2(0, -0.55), Vector2(-0.55, 0.25), Vector2(0.55, 0.25)]:
				draw_circle(at + point * radius, radius * 0.5, color)
			draw_stem(at, radius, color)

## A spade is one upside down.
func draw_heart(at: Vector2, radius: float, color: Color, up: float) -> void:
	for side: float in [-1.0, 1.0]:
		draw_circle(at + Vector2(side * 0.47, -0.35 * up) * radius, radius * 0.53, color)
	draw_colored_polygon([at + Vector2(-0.95, -0.12 * up) * radius, at + Vector2(0, -0.6 * up) * radius, at + Vector2(0.95, -0.12 * up) * radius, at + Vector2(0, 1.05 * up) * radius], color)

func draw_stem(at: Vector2, radius: float, color: Color) -> void:
	draw_colored_polygon([at + Vector2(0, 0.1) * radius, at + Vector2(0.4, 1.1) * radius, at + Vector2(-0.4, 1.1) * radius], color)
