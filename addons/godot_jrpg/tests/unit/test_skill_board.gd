## The hexagons that characters learn with skill points.
extends TestCase

func make_panel(id: int, place: Vector2i, cost: int, is_start: bool = false) -> SkillPanel:
	var panel := SkillPanel.new()
	panel.id = id
	panel.place = place
	panel.cost = cost
	panel.is_start = is_start
	panel.stat = Stat.ID.ATTACK
	panel.amount = id
	return panel

## Three in a line, with a skill at the end, and one alone.
func make_board() -> SkillBoard:
	var board := SkillBoard.new()
	board.panels = [make_panel(1, Vector2i(0, 0), 2, true), make_panel(2, Vector2i(1, 0), 3), make_panel(3, Vector2i(2, 0), 1), make_panel(4, Vector2i(0, 3), 1)]
	board.panels[2].skill = Skill.new()
	board.points_per_level = 3
	return board

func make_member(level: int) -> Player:
	var player := make_player()
	player.skill_board = make_board()
	player.level = level
	return player

func test_panels_are_learned_in_order() -> void:
	var player := make_member(3)
	var panels := player.skill_board.panels
	var attack := player.get_attack()
	check_eq(player.get_skill_points(), 6, "of two levels")
	check(not player.learn_panel(panels[1]) and not player.learn_panel(panels[3]), "far from the start")
	check(player.learn_panel(panels[0]) and player.learn_panel(panels[1]), "one after the other")
	check(not player.learn_panel(panels[0]), "only once")
	check_eq([player.get_skill_points(), player.get_attack()], [1, attack + 3], "points and attack")
	check(not player.get_skills().has(panels[2].skill), "not yet")
	check(player.can_learn_something() and player.learn_panel(panels[2]), "the last point")
	check(player.get_skills().has(panels[2].skill), "the skill")
	check(not player.can_learn_something(), "nothing else")
	player.forget_panels()
	check_eq([player.get_skill_points(), player.get_attack(), player.get_skills().has(panels[2].skill)], [6, attack, false], "all back")

func test_a_level_pays_for_a_panel() -> void:
	var player := make_member(1)
	check(not player.can_learn_something(), "no points")
	player.bonus_skill_points = 2
	check(player.can_learn_something(), "a gift")
	player.bonus_skill_points = 0
	player.raise_to_level(2)
	check(player.learn_panel(player.skill_board.panels[0]), "a level")

func test_copies_and_boards_that_change() -> void:
	var player := make_member(5)
	for i in 2:
		player.learn_panel(player.skill_board.panels[i])
	var copy := player.create_runtime_copy() as Player
	check_eq([copy.skill_board, copy.get_attack(), copy.create_draft().get_attack()], [player.skill_board, player.get_attack(), player.get_attack()], "a copy knows the same")
	copy.forget_panels()
	check_eq(player.learned_panels.size(), 2, "and is apart")
	player.skill_board.panels.remove_at(1)
	player.refresh_traits()
	check_eq(player.get_skill_points(), 10, "a panel that is gone gives its points back")

func test_traits_of_a_panel() -> void:
	var player := make_member(5)
	var _trait := TraitChargeRate.new()
	_trait.multiplier = 2.0
	player.skill_board.panels[0].traits = TraitList.new()
	player.skill_board.panels[0].traits.entries.append(_trait)
	player.learn_panel(player.skill_board.panels[0])
	check_eq(player.trait_aggregator.get_charge_rate(), 2.0, "the trait")

func test_hexagons() -> void:
	for x in range(-3, 4):
		for y in range(-3, 4):
			var place := Vector2i(x, y)
			for corner in HexGrid.get_corners(HexGrid.to_point(place, 20.0), 18.0):
				check_eq(HexGrid.to_place(corner, 20.0), place, "the place of a point")
	var line: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 2)]
	check_eq(HexGrid.find_next(line, Vector2i.ZERO, Vector2.RIGHT), Vector2i(1, 0), "right")
	check_eq(HexGrid.find_next(line, Vector2i.ZERO, Vector2.LEFT), Vector2i(-1, 1), "left, on the next row")
	check_eq(HexGrid.find_next(line, HexGrid.find_next(line, Vector2i.ZERO, Vector2.DOWN), Vector2.DOWN), Vector2i(-1, 2), "straight down")
	check_eq(HexGrid.find_next(line, Vector2i.ZERO, Vector2.UP), Vector2i.ZERO, "nothing there")

func test_the_cursor_reaches_every_panel_of_the_demo() -> void:
	for path in JRPGLibrary.find_resources(&"SkillBoard"):
		var places: Array[Vector2i] = []
		for panel in (load(path) as SkillBoard).panels:
			places.append(panel.place)
		var reached: Array[Vector2i] = [places[0]]
		for place in reached:
			for way: Vector2 in SkillBoardView.WAYS.values():
				var next := HexGrid.find_next(places, place, way)
				if not reached.has(next):
					reached.append(next)
		check_eq(reached.size(), places.size(), path.get_file())

func test_the_validator_reads_boards() -> void:
	var board := make_board()
	var validator := JRPGValidator.new()
	board.panels[1].id = 1
	board.panels[2].skill = null
	board.panels[2].amount = 0
	validator.check_resource(board)
	check_eq(validator.problems.size(), 3, "one alone, the same id, and nothing to learn")
	check_eq(JRPGBoards.get_full_level(make_board()), 4, "the level that pays for all")
	validator.problems.clear()
	validator.check_resource(JRPGLibrary.create_filled(&"SkillBoard", "New"))
	check(validator.problems.is_empty(), "a new one works")
