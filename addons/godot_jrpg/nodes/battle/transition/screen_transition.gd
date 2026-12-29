## Covers the map with its own picture, does something to it, and uncovers the battle that opened meanwhile.
## [codeblock]
## var screen := ScreenTransition.open(transition)
## await screen.cover()
## # The scene changes here.
## await screen.reveal() # It is freed when it ends.
## [/codeblock]
class_name ScreenTransition extends CanvasLayer

const LAYER := 90
const SHADER := preload("res://addons/godot_jrpg/resources/shaders/screen_transition.gdshader")
const FLASH_TIME := 0.09
## Where the glass breaks, as a part of the screen.
const IMPACT := Vector2(0.5, 0.45)
const SPOKES := 13
const RINGS: Array[float] = [0.1, 0.24, 0.44, 0.75, 1.3]
const SLICE_COUNT := 7

var transition: BattleTransition
var picture: Texture2D
var board: Control
var light: ColorRect
## From 0 to 1 it covers, and from 1 to 2 it uncovers.
var progress: float = 0.0
var pieces: Array[PackedVector2Array] = []
## A number for each piece, from 0 to 1.
var chances: PackedFloat32Array = []

static func open(_transition: BattleTransition) -> ScreenTransition:
	var screen := ScreenTransition.new()
	screen.transition = _transition
	screen.layer = LAYER
	screen.picture = take_picture()
	(Engine.get_main_loop() as SceneTree).root.add_child(screen)
	return screen

## What the player sees now. Null without a screen.
static func take_picture() -> Texture2D:
	if DisplayServer.get_name() == "headless":
		return null
	var image := (Engine.get_main_loop() as SceneTree).root.get_texture().get_image()
	return ImageTexture.create_from_image(image) if image else null

func _ready() -> void:
	board = Control.new()
	add_child(board)
	board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	board.mouse_filter = Control.MOUSE_FILTER_STOP
	board.draw.connect(_on_board_draw)
	if is_in_pieces():
		pieces = make_slices(board.size, SLICE_COUNT) if transition.style == BattleTransition.Style.SLICES else make_shards(board.size)
		for i in pieces.size():
			chances.append(fposmod(sin(i * 12.9898) * 43758.5453, 1.0))
	else:
		var material := ShaderMaterial.new()
		material.shader = SHADER
		material.set_shader_parameter(&"style", transition.style)
		material.set_shader_parameter(&"color", transition.color)
		material.set_shader_parameter(&"aspect", board.size.x / maxf(board.size.y, 1.0))
		if transition.pattern:
			material.set_shader_parameter(&"pattern", transition.pattern)
		board.material = material
	light = ColorRect.new()
	light.color = Color(1, 1, 1, 0)
	add_child(light)
	light.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	light.mouse_filter = Control.MOUSE_FILTER_IGNORE

func is_in_pieces() -> bool:
	return transition.style in [BattleTransition.Style.SHATTER, BattleTransition.Style.SLICES]

## Returns when nothing of the map moves any more. It can be freed.
func cover() -> void:
	flash(transition.flashes)
	await go_to(1.0, transition.cover_time)

## Shows what is behind.
func reveal() -> void:
	if is_in_pieces():
		flash(1)
	await go_to(2.0, transition.reveal_time)
	queue_free()

func go_to(goal: float, seconds: float) -> void:
	var tween := create_tween()
	tween.tween_method(set_progress, progress, goal, seconds)
	await tween.finished

func set_progress(value: float) -> void:
	progress = value
	if board.material:
		(board.material as ShaderMaterial).set_shader_parameter(&"progress", value)
	else:
		board.queue_redraw()

func flash(count: int) -> void:
	if count <= 0:
		return
	var tween := create_tween()
	for i in count:
		tween.tween_property(light, "color:a", 0.75, FLASH_TIME * 0.3)
		tween.tween_property(light, "color:a", 0.0, FLASH_TIME)

# --- Pieces ---
## Breaks a screen like glass: rings around the blow, cut by lines that leave it. Together they fill it.
static func make_shards(size: Vector2) -> Array[PackedVector2Array]:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var center := size * IMPACT
	var corners: Array[PackedVector2Array] = []
	for ring in RINGS.size():
		var points: PackedVector2Array = []
		for spoke in SPOKES:
			var angle := TAU * (spoke + rng.randf_range(-0.28, 0.28)) / SPOKES
			# The last ring is out of the screen.
			var far := size.x * RINGS[ring] * (rng.randf_range(0.8, 1.2) if ring < RINGS.size() - 1 else 1.0)
			points.append(center + Vector2.from_angle(angle) * far)
		corners.append(points)
	var shards: Array[PackedVector2Array] = []
	for spoke in SPOKES:
		var next := (spoke + 1) % SPOKES
		add_piece(shards, [center, corners[0][spoke], corners[0][next]], size)
		for ring in RINGS.size() - 1:
			# Two triangles always fit, and four corners could cross.
			add_piece(shards, [corners[ring][spoke], corners[ring + 1][spoke], corners[ring + 1][next]], size)
			add_piece(shards, [corners[ring][spoke], corners[ring + 1][next], corners[ring][next]], size)
	return shards

static func make_slices(size: Vector2, count: int) -> Array[PackedVector2Array]:
	var slices: Array[PackedVector2Array] = []
	var lean := size.y * 0.5
	var width := (size.x + lean) / count
	for i in count:
		var left := width * i
		add_piece(slices, [Vector2(left, 0), Vector2(left + width, 0), Vector2(left + width - lean, size.y), Vector2(left - lean, size.y)], size)
	return slices

## Only the part that is inside the screen.
static func add_piece(list: Array[PackedVector2Array], corners: Array[Vector2], size: Vector2) -> void:
	var screen: PackedVector2Array = [Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]
	for piece in Geometry2D.intersect_polygons(PackedVector2Array(corners), screen):
		if get_area(piece) > 0.5:
			list.append(piece)

static func get_area(piece: PackedVector2Array) -> float:
	var area := 0.0
	for i in piece.size():
		area += piece[i].cross(piece[(i + 1) % piece.size()])
	return absf(area) * 0.5

static func get_middle(piece: PackedVector2Array) -> Vector2:
	var sum := Vector2.ZERO
	for point in piece:
		sum += point
	return sum / piece.size()

func _on_board_draw() -> void:
	if not is_in_pieces():
		if picture:
			board.draw_texture_rect(picture, Rect2(Vector2.ZERO, board.size), false)
		else:
			board.draw_rect(Rect2(Vector2.ZERO, board.size), transition.color)
		return
	for i in pieces.size():
		if transition.style == BattleTransition.Style.SHATTER:
			draw_shard(pieces[i], chances[i])
		else:
			draw_slice(pieces[i], i)
	board.draw_set_transform_matrix(Transform2D.IDENTITY)

## The cracks run from the blow to the edges. Then the pieces fall towards the player, first the ones in the middle.
func draw_shard(piece: PackedVector2Array, chance: float) -> void:
	var middle := get_middle(piece)
	var center := board.size * IMPACT
	var far := middle.distance_to(center) / board.size.x
	var crack := smoothstep(far, far + 0.12, clampf(progress * 1.6 - 0.25, 0.0, 1.35))
	var start := far * 0.35 + chance * 0.12
	var fall := clampf((progress - 1.0 - start) / (1.0 - 0.47), 0.0, 1.0)
	if fall >= 1.0:
		return
	var way := (middle - center).normalized()
	var place := middle + way * crack * (1.5 + chance * 2.5)
	place += way * fall * board.size.x * (0.1 + 0.25 * chance) + Vector2.DOWN * fall * fall * board.size.y * 0.9
	var flip := cos(fall * (2.0 + chance * 5.0))
	var turn := (chance - 0.5) * (crack * 0.02 + fall * 3.0)
	board.draw_set_transform(place, turn, Vector2(flip, 1.0) * (1.0 + fall * (0.3 + chance * 0.9)))
	# The glass shines when it turns.
	var shine := 1.0 + crack * (chance - 0.4) * 0.25 + (1.0 - absf(flip)) * 0.8
	draw_piece(piece, middle, Color(shine, shine, shine, 1.0 - smoothstep(0.65, 1.0, fall)), crack * (1.0 - fall) * 0.7)

## The cuts go from one side to the other, and then the pieces leave, one up and one down.
func draw_slice(piece: PackedVector2Array, index: int) -> void:
	var middle := get_middle(piece)
	var cut := clampf(progress * 1.5 * pieces.size() - index, 0.0, 1.0)
	var part := clampf(progress - 1.0, 0.0, 1.0)
	var way := Vector2(-0.45, 0.9) * (1.0 if index % 2 else -1.0)
	var place := middle + way * (cut * board.size.y * 0.02 + part * part * board.size.y * 1.35)
	board.draw_set_transform(place)
	draw_piece(piece, middle, Color.WHITE, cut * (1.0 - part))

func draw_piece(piece: PackedVector2Array, middle: Vector2, tint: Color, edge: float) -> void:
	var points: PackedVector2Array = []
	var uvs: PackedVector2Array = []
	for point in piece:
		points.append(point - middle)
		uvs.append(point / board.size)
	if picture == null:
		tint = Color(transition.color, tint.a)
	board.draw_polygon(points, [tint], uvs, picture)
	if edge > 0.01:
		points.append(points[0])
		board.draw_polyline(points, Color(1, 1, 1, edge), 1.0)
