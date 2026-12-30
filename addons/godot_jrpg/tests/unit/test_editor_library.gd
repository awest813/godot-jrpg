## The part of the editor tools that doesn't need the editor.
extends TestCase

const ENEMY_PATH := "res://addons/godot_jrpg/demo/actors/enemies/skeleton.tres"

func test_finds_resources_by_class() -> void:
	var enemies := JRPGLibrary.find_resources(&"Enemy")
	check(ENEMY_PATH in enemies, "the enemies of the demo")
	check(not Array(enemies).any(func(path: String): return path.contains("/tests/")), "the tests are ignored")
	check("res://addons/godot_jrpg/demo/items/iron_axe.tres" in JRPGLibrary.find_resources(&"Stuff"), "subclasses count")
	check(not JRPGLibrary.get_concrete_classes(&"Stuff").has(&"Stuff"), "abstract classes can't be created")

func test_finds_scenes_by_the_class_of_their_root() -> void:
	check("res://addons/godot_jrpg/demo/maps/town.tscn" in JRPGLibrary.find_scenes(&"Map3D"), "an inherited scene")
	check("res://addons/godot_jrpg/demo/characters/knight.tscn" in JRPGLibrary.find_scenes(&"CharacterVisual3D"), "a character")

func test_finds_who_uses_a_file() -> void:
	var users := JRPGLibrary.find_users(ENEMY_PATH)
	check("res://addons/godot_jrpg/demo/battle/road_1.tres" in users, "a battle uses the skeleton")
	check(not ENEMY_PATH in users, "a file doesn't use itself")
	check(JRPGLibrary.find_users("res://addons/godot_jrpg/demo/battle/ruins_2.tres").size() == 1, "only the ruins use this battle")

func test_describes_commands() -> void:
	var give := CommandGive.new()
	give.money = 30
	check_eq(JRPGLibrary.describe(give), "Give 30 money", "the empty part is not there")
	give.stuff = load("res://addons/godot_jrpg/demo/items/tonic.tres")
	give.money = 0
	check_eq(JRPGLibrary.describe(give), "Give Tonic x1", "a resource by its name")
	var variable := CommandSetVariable.new()
	variable.operation = CommandSetVariable.Operation.ADD
	check_eq(JRPGLibrary.describe(variable), "Variable \"?\": add 0", "an enum by its name, and what is missing")
	var condition := CommandIf.new()
	condition.condition = ConditionSwitch.new()
	condition.condition.switch_name = "a {value} b"
	check_eq(JRPGLibrary.describe(condition), "If switch \"a {value} b\" is on", "a condition inside, and texts with braces")
	check_eq(JRPGLibrary.describe(null), "(empty)", "nothing")

func test_every_command_has_a_place_in_the_menu() -> void:
	for type in JRPGLibrary.get_concrete_classes(&"Command"):
		var script := JRPGLibrary.get_script_of(type)
		if script.resource_path.contains("/resources/"):
			check(JRPGLibrary.get_constant(script, "EDITOR_MENU") != null, "%s has EDITOR_MENU" % type)
			for part in RegEx.create_from_string("\\{(\\w+)\\}").search_all(JRPGLibrary.get_constant(script, "EDITOR_TEXT", "")):
				check(part.get_string(1) in JRPGLibrary.create(type), "%s.%s exists" % [type, part.get_string(1)])

func test_branches() -> void:
	var branches := JRPGLibrary.get_branches(CommandIf.new())
	check_eq(branches.map(func(branch: Dictionary): return branch.property), ["then", "otherwise"], "both, although they are empty")
	var ask := CommandShowChoices.new()
	ask.choices.append(Choice.new())
	check_eq(JRPGLibrary.get_branches(ask).map(func(branch: Dictionary): return branch.title), ["\"Yes\""], "one for each choice")
	check(JRPGLibrary.get_branches(CommandRunList.new()).is_empty(), "a shared list is not a part of the command")

func test_free_paths() -> void:
	check_eq(JRPGLibrary.get_free_path("res://nowhere", "Warden's Mail"), "res://nowhere/wardens_mail.tres", "a file name")
	check_eq(JRPGLibrary.get_free_path(ENEMY_PATH.get_base_dir(), "Skeleton"), ENEMY_PATH.replace("skeleton", "skeleton_2"), "never over a file")

## The new things of the database work without touching anything else.
func test_new_things_can_fight() -> void:
	var party: Party = JRPGLibrary.create_filled(&"Party")
	for i in 3:
		party.players.append(JRPGLibrary.create_filled(&"Player", "Hero %d" % i))
		party.players[i].player_class = JRPGLibrary.create_filled(&"PlayerClass", "Class")
		var controller := PlayerNPCController.new()
		controller.brain = BrainRandom.new()
		party.players[i].controller = controller
	var settings: BattleSettings = JRPGLibrary.create_filled(&"BattleSettings")
	settings.can_escape = false
	for i in 3:
		settings.enemies.append(EnemySettings.new())
		settings.enemies[i].enemy = JRPGLibrary.create_filled(&"Enemy", "Slime")
	var copy := party.create_runtime_copy()
	for player in copy.players:
		player.fill_up()
	var engine := BattleEngine.new(settings, copy, HeadlessPresenter.new(), 1)
	check_eq(await engine.run(), BattleEngine.Result.VICTORY, "three against three")
	check(engine.turn_number > 1, "it is a fight")
	copy.players[0].add_xp(1000)
	check(copy.players[0].get_attack() > party.players[0].get_attack(), "levels make them stronger")

func test_everything_in_the_database_can_be_created() -> void:
	for base: StringName in [&"Skill", &"Stuff", &"Status", &"Element", &"PlayerClass", &"BattleSettings"]:
		for type in JRPGLibrary.get_concrete_classes(base):
			check(JRPGLibrary.create_filled(type, "Test") != null, type)

func test_guesses_the_animations_of_a_model() -> void:
	var names := JRPGCharacterImport.guess_names(["Armature|Idle", "Grunt", "Running_A", "Running_Backwards", "1H_Slash", "Death_A", "Walking"])
	check_eq(names, {&"idle": &"Armature|Idle", &"walk": &"Walking", &"run": &"Running_A", &"attack": &"1H_Slash",
			&"ko": &"Death_A"} as Dictionary[StringName, StringName], "names")

func test_imported_character_works() -> void:
	var names: Dictionary[StringName, StringName] = {&"idle": &"walk", &"attack": &"cast"}
	var path := JRPGCharacterImport.import("res://addons/godot_jrpg/demo/characters/knight.glb", "user://tests/characters", "Test", 3.0, names)
	var visual := (load(path) as PackedScene).instantiate() as CharacterVisual3D
	add_child(visual)
	check_eq(visual.animation_player.current_animation, "walk", "idle plays the animation that was chosen")
	check(visual.get_length(CharacterVisual3D.ATTACK) == visual.get_length(CharacterVisual3D.CAST), "so does attack")
	check(absf(JRPGCharacterImport.get_height(visual) - 3.0) < 0.05, "it has the height that was asked")
	visual.free()
	DirAccess.remove_absolute(path)

func test_ps2_material_keeps_the_texture() -> void:
	var old := StandardMaterial3D.new()
	old.albedo_texture = load("res://addons/godot_jrpg/demo/world/textures/meadow.png")
	old.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	var material := JRPGCharacterImport.make_material(old)
	check_eq(material.get_shader_parameter("albedo_texture"), old.albedo_texture, "texture")
	check(material.shader.resource_path.ends_with("ps2_cutout.gdshader"), "holes need the shader with cutout")

func test_new_parts_know_their_file() -> void:
	var skill: Skill = load("res://addons/godot_jrpg/demo/skills/fire.tres").duplicate(true)
	var file := "res://addons/godot_jrpg/tests/not_saved.tres"
	skill.resource_path = file
	skill.effects.entries.append(EffectStatusAdd.new())
	var icon := skill.icon.resource_path if skill.icon else ""
	JRPGLibrary.name_parts(skill)
	var paths := skill.effects.entries.map(func(effect: Effect): return effect.resource_path)
	for path: String in paths + [skill.effects.resource_path]:
		check(path.begins_with(file + "::"), "%s is in the file" % path)
	check(paths[0] != paths[1], "each part has its own path")
	JRPGLibrary.name_parts(skill)
	check_eq(skill.effects.entries.map(func(effect: Effect): return effect.resource_path), paths, "they stay the same")
	check_eq(skill.icon.resource_path if skill.icon else "", icon, "other files are left alone")
	var alone := EffectStatusAdd.new()
	JRPGLibrary.name_parts(alone)
	check_eq(alone.resource_path, "", "nothing without a file")
