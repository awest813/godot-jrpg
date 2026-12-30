## Takes the pictures of the faces of the enemies, for the folder "faces". It needs a window:
## [codeblock]
## godot --path . --scene res://addons/godot_jrpg/demo/characters/source/make_faces.tscn
## [/codeblock]
extends Node

const CHARACTER := "res://addons/godot_jrpg/demo/characters/%s.tscn"
const FACE := "res://addons/godot_jrpg/demo/characters/faces/%s.png"
const NAMES: Array[String] = ["skeleton_minion", "skeleton_rogue", "skeleton_mage"]
const SIZE := 96
const BACKGROUND := Color8(41, 51, 87)

func _ready() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i.ONE * SIZE * 4
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = BACKGROUND
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.7, 0.75, 0.9)
	viewport.add_child(world)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35.0, 30.0, 0.0)
	viewport.add_child(light)
	var camera := Camera3D.new()
	camera.fov = 30.0
	viewport.add_child(camera)
	for title in NAMES:
		var visual := (load(CHARACTER % title) as PackedScene).instantiate() as CharacterVisual3D
		viewport.add_child(visual)
		visual.play(CharacterVisual3D.IDLE)
		await get_tree().create_timer(0.3).timeout
		var head := visual.height * 0.7
		camera.look_at_from_position(Vector3(0.55, head + 0.1, 2.5), Vector3(0.0, head, 0.0))
		await get_tree().create_timer(0.3).timeout
		var picture := viewport.get_texture().get_image()
		picture.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
		picture.save_png(FACE % title)
		visual.queue_free()
		await visual.tree_exited
	get_tree().quit()
