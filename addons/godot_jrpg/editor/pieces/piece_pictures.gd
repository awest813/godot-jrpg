## Takes a small picture of each piece, one at a time, so the editor doesn't stop.
@tool
extends SubViewport

signal picture_taken(path: String, picture: Texture2D)

const ANGLE := 32.0
## Half would be the ball around the piece, which leaves a lot of air.
const CLOSER := 0.42

var pictures: Dictionary[String, Texture2D] = {}
var waiting: PackedStringArray = []
var current: String = ""
var is_drawn: bool = false
var model: Node3D
var camera: Camera3D

func _ready() -> void:
	size = Vector2i.ONE * int(96 * EditorInterface.get_editor_scale())
	own_world_3d = true
	transparent_bg = true
	render_target_update_mode = UPDATE_DISABLED
	camera = Camera3D.new()
	camera.fov = ANGLE
	add_child(camera)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-46, 32, 0)
	add_child(light)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.62, 0.64, 0.7)
	add_child(world)
	RenderingServer.frame_post_draw.connect(_on_frame_post_draw)

## Null until it is ready. Then [signal picture_taken] has it.
func get_picture(path: String) -> Texture2D:
	if not pictures.has(path) and path != current and not waiting.has(path):
		waiting.append(path)
		if current == "":
			begin()
	return pictures.get(path)

## The file changed.
func forget(paths: PackedStringArray) -> void:
	for path in paths:
		pictures.erase(path)

func begin() -> void:
	current = ""
	while current == "" and waiting:
		var path := waiting[0]
		waiting.remove_at(0)
		var scene := load(path) as PackedScene
		model = scene.instantiate() as Node3D if scene else null
		if model:
			current = path
	if current == "":
		return
	add_child(model)
	var box := JRPGPieces.get_box(model)
	var reach := maxf(box.size.length() * CLOSER, 0.1)
	camera.position = box.get_center() + Vector3(0.55, 0.6, 1.0).normalized() * reach / sin(deg_to_rad(ANGLE * 0.5))
	camera.look_at(box.get_center())
	is_drawn = false
	render_target_update_mode = UPDATE_ONCE

func _on_frame_post_draw() -> void:
	if current == "":
		return
	# The first time is the end of the frame that asked for the picture.
	if not is_drawn:
		is_drawn = true
		return
	var picture := ImageTexture.create_from_image(get_texture().get_image())
	pictures[current] = picture
	model.free()
	render_target_update_mode = UPDATE_DISABLED
	picture_taken.emit(current, picture)
	begin()
