## Keeps the rules apart from what shows them.
extends TestCase

## Everything that a battle without a screen uses.
const DIRS: PackedStringArray = ["core", "resources/actors", "resources/battle", "resources/effects",
	"resources/formulas", "resources/skills", "resources/status", "resources/stuff", "resources/traits"]
const FORBIDDEN := "\\b(Control|CanvasItem|Node|Node2D|Node3D|Camera2D|Camera3D|Viewport|get_tree|get_node|create_timer|Input|Audio|UI|VFXManager|MenuManager|GameManager|SceneFlow|EventRunner|Director|Battle|BattleUI)\\b"
## These describe where a command runs. Commands do use nodes.
const EXCEPTIONS: PackedStringArray = ["command_context.gd"]

func test_the_rules_do_not_know_the_screen() -> void:
	var regex := RegEx.create_from_string(FORBIDDEN)
	var count: int = 0
	for dir in DIRS:
		for path in find_scripts("res://addons/godot_jrpg".path_join(dir)):
			count += 1
			for line in FileAccess.get_file_as_string(path).split("\n"):
				var code := line.get_slice("#", 0)
				if path.get_file() not in EXCEPTIONS and regex.search(code):
					check(false, "%s: %s" % [path.get_file(), line.strip_edges()])
	check(count > 100, "the scripts were found")

func find_scripts(dir: String) -> PackedStringArray:
	var result: PackedStringArray = []
	for file in DirAccess.get_files_at(dir):
		if file.get_extension() == "gd":
			result.append(dir.path_join(file))
	for child in DirAccess.get_directories_at(dir):
		result.append_array(find_scripts(dir.path_join(child)))
	return result
