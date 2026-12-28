## Turns a 3D model with animations into a character: a [CharacterVisual3D] scene with the PS2 materials,
## the right size, and the names of its animations.
@tool
class_name JRPGCharacterImport extends RefCounted

const SHADERS := "res://addons/godot_jrpg/resources/shaders/ps2/"
## Words to look for in the animations of the model, for each standard one. The first words count more.
## Not packed arrays: Godot 4.7 reads the wrong memory with those inside a constant.
const WORDS: Dictionary[StringName, Array] = {
	&"idle": ["idle", "stand"],
	&"battle_idle": ["battle_idle", "combat_idle", "fight_idle"],
	&"walk": ["walk"],
	&"run": ["run", "sprint", "jog"],
	&"attack": ["attack", "slash", "swing", "chop", "stab", "punch"],
	&"cast": ["cast", "spell", "magic"],
	&"item": ["item", "throw", "interact", "pickup", "use"],
	&"hit": ["hit", "hurt", "damage"],
	&"defend": ["defend", "block", "guard"],
	&"ko": ["ko", "death", "die", "dead", "defeat"],
	&"block": ["block_hit"],
	&"dodge": ["dodge", "evade"],
	&"get_up": ["get_up", "standup", "stand_up"],
	&"victory": ["victory", "win", "cheer", "celebrate", "dance"],
	&"sit": ["sit_floor_idle", "sit_idle", "sitting", "sit"],
}

## The animations of the model.
static func get_animations(model: Node) -> PackedStringArray:
	var player := find_player(model)
	return player.get_animation_list() if player else PackedStringArray()

static func find_player(model: Node) -> AnimationPlayer:
	var players := model.find_children("*", "AnimationPlayer", true, false)
	return players[0] if players else null

## The animation of the model that looks like each standard one. What isn't found is not there.
static func guess_names(animations: PackedStringArray) -> Dictionary[StringName, StringName]:
	var names: Dictionary[StringName, StringName] = {}
	for standard in WORDS:
		var found := guess(standard, animations)
		if found:
			names[standard] = found
	return names

static func guess(standard: StringName, animations: PackedStringArray) -> StringName:
	if animations.has(standard):
		return standard
	for word: String in WORDS[standard]:
		var found := Array(animations).filter(func(animation: String): return has_word(animation, word))
		if found:
			found.sort_custom(func(a: String, b: String): return a.length() < b.length())
			return found[0]
	return &""

## "Running_A" has "run", but "Grunt" doesn't.
static func has_word(animation: String, word: String) -> bool:
	return ("_" + animation.to_snake_case().replace("|", "_").replace(" ", "_").replace("-", "_")).contains("_" + word)

## The height of the model in metres, in its first pose.
static func get_height(model: Node3D) -> float:
	var top := 0.0
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var transform := Transform3D.IDENTITY
		var node: Node = mesh
		while node != model and node is Node3D:
			transform = (node as Node3D).transform * transform
			node = node.get_parent()
		top = maxf(top, (transform * mesh.get_aabb()).end.y)
	return top

## Writes the scene and returns its path. [param height] is the one it gets.
static func import(model_path: String, folder: String, title: String, height: float, names: Dictionary[StringName, StringName], is_backwards: bool = false) -> String:
	var root := Node3D.new()
	root.name = title.to_pascal_case().validate_node_name()
	root.set_script(JRPGLibrary.get_script_of(&"CharacterVisual3D"))
	root.set("height", height)
	var own_names: Dictionary[StringName, StringName] = {}
	for standard in names:
		if names[standard] and names[standard] != standard:
			own_names[standard] = names[standard]
	root.set("animation_names", own_names)
	var model := (load(model_path) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	model.name = "Model"
	var model_height := get_height(model)
	if model_height > 0.0:
		model.scale = Vector3.ONE * height / model_height
	if is_backwards:
		model.rotation.y = PI
	root.add_child(model)
	model.owner = root
	if apply_materials(model):
		# Otherwise the changes inside the model are not saved.
		root.set_editable_instance(model, true)

	DirAccess.make_dir_recursive_absolute(folder)
	var path := JRPGLibrary.get_free_path(folder, title, "tscn")
	var scene := PackedScene.new()
	scene.pack(root)
	ResourceSaver.save(scene, path)
	root.free()
	return path

## Gives the PS2 shaders to the surfaces that use Godot's own material. Returns whether it changed any.
static func apply_materials(model: Node3D) -> bool:
	var made: Dictionary[Material, ShaderMaterial] = {}
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count() if mesh.mesh else 0:
			var old := mesh.get_active_material(surface) as BaseMaterial3D
			if old == null:
				continue
			if not made.has(old):
				made[old] = make_material(old)
			mesh.set_surface_override_material(surface, made[old])
	return not made.is_empty()

static func make_material(old: BaseMaterial3D) -> ShaderMaterial:
	var is_cutout := old.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
	var material := ShaderMaterial.new()
	material.shader = load(SHADERS + ("ps2_cutout.gdshader" if is_cutout else "ps2.gdshader"))
	material.set_shader_parameter("albedo_texture", old.albedo_texture)
	material.set_shader_parameter("albedo_color", old.albedo_color)
	if old.emission_enabled:
		material.set_shader_parameter("glow_color", old.emission)
		material.set_shader_parameter("glow_energy", old.emission_energy_multiplier)
	return material
