extends TestCase

const DEMO := "res://addons/godot_jrpg/demo/world/pieces/"

func test_the_pieces_of_the_demo_are_complete() -> void:
	var pieces := JRPGPieces.find_pieces()
	check(pieces.size() > 50, "there are %d" % pieces.size())
	check_eq(JRPGPieces.get_groups(pieces), JRPGPieces.GROUPS, "in their order")
	for piece in pieces:
		var node := (load(piece.path) as PackedScene).instantiate() as Node3D
		var box := JRPGPieces.get_box(node)
		check(JRPGPieces.is_on_water(piece.path) or box.size.length() > 0.2 and box.position.y > -0.8 and box.position.y < 0.1, "%s stands on the ground: %s" % [piece.title, box])
		check(absf(box.get_center().x) < 0.8, "%s is in its middle" % piece.title)
		for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			for i in mesh.mesh.get_surface_count():
				var material := mesh.get_active_material(i)
				if not mesh.owner or mesh.owner.name != "Torch":
					check(material is ShaderMaterial and material.shader.resource_path.contains("/ps2/"), "%s has the look of the PS2" % piece.title)
		for body: CollisionObject3D in node.find_children("*", "CollisionObject3D", true, false):
			check_eq(body.collision_layer, 1, "%s is a part of the world" % piece.title)
		node.free()

func test_groups() -> void:
	check_eq(JRPGPieces.get_group("res://game/pieces/castle/gate.glb"), "castle", "of a game")
	check_eq(JRPGPieces.get_group("res://game/pieces/castle/towers/big.glb"), "castle", "deeper")
	check_eq(JRPGPieces.get_group("res://game/pieces/gate.glb"), JRPGPieces.OTHERS, "without one")
	check(JRPGPieces.is_natural("nature") and JRPGPieces.get_grid("nature") == 0.0, "trees are free")
	check_eq(JRPGPieces.get_grid("castle"), 1.0, "and the rest is on the grid")

func test_walls_make_a_row_and_floors_fill() -> void:
	var wall := JRPGPieces.get_step(AABB(Vector3.ZERO, Vector3(4.9, 3.6, 0.9)), 1.0)
	check_eq(wall, Vector2(4, 0), "walls share their posts")
	check_eq(JRPGPieces.get_step(AABB(Vector3.ZERO, Vector3(4, 0, 4)), 1.0), Vector2(4, 4), "floors")
	var row := JRPGPieces.get_places(Vector3.ZERO, Vector3.ZERO, Vector3(12.5, 0, 1.5), 0.0, wall)
	check_eq(row, [Vector3.ZERO, Vector3(4, 0, 0), Vector3(8, 0, 0), Vector3(12, 0, 0)] as Array[Vector3], "in a straight line")
	row = JRPGPieces.get_places(Vector3.ZERO, Vector3.ZERO, Vector3(0, 0, -8), PI / 2.0, wall)
	check_eq(row.size(), 3, "turned")
	check(row[2].distance_to(Vector3(0, 0, -8)) < 0.01, "it goes along itself: %s" % row[2])
	check_eq(JRPGPieces.get_places(Vector3.ZERO, Vector3(0, 0, 0), Vector3(4, 0, 4), 0.0, Vector2(4, 4)).size() >= 2, true, "floors go both ways")
	check_eq(JRPGPieces.snap(Vector3(1.4, 0.3, -2.6), 1.0), Vector3(1, 0.3, -3), "the height is kept")
	check_eq(JRPGPieces.snap(Vector3(1.4, 0.3, -2.6), 0.0), Vector3(1.4, 0.3, -2.6), "free")

func test_what_goes_on_top() -> void:
	var expected := {"things/table.glb": true, "paths_and_floors/platform.glb": true, "nature/hill.glb": true, "nature/tree.glb": false,
			"buildings/house.glb": false, "walls_and_fences/stone_wall.glb": false}
	for path: String in expected:
		var node := (load(DEMO + path) as PackedScene).instantiate() as Node3D
		check_eq(JRPGPieces.can_hold(JRPGPieces.get_box(node)), expected[path], path)
		node.free()

func test_finds_the_piece_below_the_mouse() -> void:
	var container := Node3D.new()
	add_child(container)
	var made: Dictionary[String, Node3D] = {}
	for path: String in ["paths_and_floors/stone_floor.glb", "things/crate.glb"]:
		made[path] = (load(DEMO + path) as PackedScene).instantiate()
		container.add_child(made[path])
	made["things/crate.glb"].position = Vector3(1, 0, 1)
	made["things/crate.glb"].rotation.y = 0.5
	check_eq(JRPGPieces.find_piece(container, Vector3(1, 5, 1), Vector3.DOWN), made["things/crate.glb"], "the crate is on top")
	check_eq(JRPGPieces.find_piece(container, Vector3(-1, 5, -1), Vector3.DOWN), made["paths_and_floors/stone_floor.glb"], "a floor has nothing to collide with")
	check_eq(JRPGPieces.find_piece(container, Vector3(9, 5, 9), Vector3.DOWN), null, "nothing")
	var path := DEMO + "things/crate.glb"
	check(JRPGPieces.is_taken(container, path, made["things/crate.glb"].transform), "the same place")
	check(not JRPGPieces.is_taken(container, path, Transform3D(Basis.IDENTITY, Vector3(1, 0, 1))), "turned in another way")
	container.free()
