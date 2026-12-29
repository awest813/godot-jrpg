## A character or a thing in 3D, inside of a form. Drag it to turn it around.
@tool
extends SubViewportContainer

var viewport: SubViewport
var camera: Camera3D
var model: Node3D
var path: String

func _ready() -> void:
	stretch = true
	custom_minimum_size.y = 120 * EditorInterface.get_editor_scale()
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.handle_input_locally = false
	add_child(viewport)
	camera = Camera3D.new()
	camera.fov = 32.0
	viewport.add_child(camera)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, 30, 0)
	viewport.add_child(light)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.6, 0.62, 0.7)
	viewport.add_child(world)
	gui_input.connect(_on_gui_input)
	resized.connect(func(): if model: frame())

## Returns whether the model is a new one.
func show_model(scene_path: String) -> bool:
	if scene_path == path and (model != null or path == ""):
		return false
	path = scene_path
	if model:
		model.free()
		model = null
	if path:
		model = (load(path) as PackedScene).instantiate() as Node3D
	if model:
		viewport.add_child(model)
		frame()
		if get_player() and get_player().has_animation(&"idle"):
			get_player().play(&"idle")
	return true

## Puts the camera where all of it is seen.
func frame() -> void:
	var box := AABB()
	for part: Node in model.find_children("*", "MeshInstance3D", true, false) + [model]:
		if part is MeshInstance3D and part.mesh:
			var own: AABB = part.global_transform * part.get_aabb()
			box = own if box.size == Vector3.ZERO else box.merge(own)
	var reach := maxf(box.size.y, box.size.x)
	# Someone small looks small, next to the others.
	if JRPGLibrary.is_a(model, &"CharacterVisual3D"):
		reach = maxf(reach, 1.9)
	# The angle of the camera is for the shorter side of the view.
	camera.keep_aspect = Camera3D.KEEP_WIDTH if size.x < size.y else Camera3D.KEEP_HEIGHT
	if size.x > 0 and size.x < size.y:
		reach = maxf(reach * size.x / size.y, box.size.x)
	camera.position = box.get_center() + Vector3(0, reach * 0.1, reach * 2.1 + box.size.z / 2.0)
	camera.look_at(box.get_center())

func get_player() -> AnimationPlayer:
	return model.find_child("AnimationPlayer", true, false) as AnimationPlayer if model else null

func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT and model:
		model.rotate_y(event.relative.x * 0.01)
