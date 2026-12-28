## Checks the game data that comes with the addon.
extends TestCase

const DIRS: PackedStringArray = ["demo", "nodes", "resources"]

func find_files(dir: String, extension: String) -> PackedStringArray:
	var result: PackedStringArray = []
	for file in DirAccess.get_files_at(dir):
		if file.get_extension() == extension:
			result.append(dir.path_join(file))
	for child in DirAccess.get_directories_at(dir):
		result.append_array(find_files(dir.path_join(child), extension))
	return result

func load_all(extension: String) -> Array:
	var result: Array = []
	for dir in DIRS:
		for path in find_files("res://addons/godot_jrpg".path_join(dir), extension):
			var resource := load(path)
			check(resource != null, "%s loads" % path)
			result.append(resource)
	return result

func test_every_resource_and_scene_loads() -> void:
	check(load_all("tres").size() > 50, "the resources were found")
	check(load_all("tscn").size() > 20, "the scenes were found")

func test_every_item_and_skill_can_be_used_in_battle() -> void:
	var engine := BattleEngine.new(BattleSettings.new(), PARTY.create_runtime_copy(), HeadlessPresenter.new())
	var count: int = 0
	for resource in load_all("tres"):
		if resource is Item or resource is Skill:
			# Something to mix does nothing by itself.
			if resource is Item and resource.effects == null and resource.ingredient_kinds:
				continue
			count += 1
			check(not resource.effects.entries.has(null), "%s has no empty effect" % resource.resource_path)
			for i in 20:
				resource.apply_effects(make_enemy(), make_player(), engine)
				resource.apply_effects(make_player(), make_player(), engine)
	check(count > 8, "the items and skills were found")
