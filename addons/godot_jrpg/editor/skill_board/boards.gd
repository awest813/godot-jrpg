## What the editor and the validator know about a [SkillBoard], without needing the editor.
@tool
class_name JRPGBoards extends RefCounted

static func get_panels(board: Resource) -> Array:
	return (board.get("panels") as Array).filter(func(panel: Resource): return panel != null) if board else []

static func to_panels(panels: Array) -> Array:
	return Array(panels, TYPE_OBJECT, &"Resource", JRPGLibrary.get_script_of(&"SkillPanel"))

static func find_at(board: Resource, place: Vector2i) -> Resource:
	for panel: Resource in get_panels(board):
		if panel.get("place") == place:
			return panel
	return null

## The one that saves never saw before.
static func get_new_id(board: Resource) -> int:
	var id: int = board.get("last_id")
	for panel: Resource in get_panels(board):
		id = maxi(id, panel.get("id"))
	return id + 1

## The first one is the start.
static func make_panel(board: Resource, place: Vector2i) -> Resource:
	var panel := JRPGLibrary.create(&"SkillPanel")
	panel.set("id", get_new_id(board))
	panel.set("place", place)
	panel.set("is_start", get_panels(board).is_empty())
	return panel

static func get_title(panel: Resource) -> String:
	if panel.get("name"):
		return panel.get("name")
	if panel.get("skill"):
		return JRPGLibrary.get_title(panel.get("skill"))
	if panel.get("amount"):
		return "%s %+d" % [SkillPanel.STAT_NAMES[panel.get("stat")], panel.get("amount")]
	return ""

static func does_something(panel: Resource) -> bool:
	var traits: Resource = panel.get("traits")
	return panel.get("skill") != null or panel.get("amount") != 0 or traits != null and not (traits.get("entries") as Array).is_empty()

## The panels that no start leads to.
static func find_unreachable(board: Resource) -> Array:
	var rest := get_panels(board)
	var reached: Array = rest.filter(func(panel: Resource): return panel.get("is_start"))
	rest = rest.filter(func(panel: Resource): return not panel.get("is_start"))
	while reached:
		var from: Resource = reached.pop_back()
		for panel: Resource in rest.duplicate():
			if HexGrid.are_neighbours(from.get("place"), panel.get("place")):
				rest.erase(panel)
				reached.append(panel)
	return rest

static func get_total_cost(board: Resource) -> int:
	var total: int = 0
	for panel: Resource in get_panels(board):
		total += panel.get("cost")
	return total

## The level that pays for everything, or 0 if none does.
static func get_full_level(board: Resource) -> int:
	var missing: int = get_total_cost(board) - board.get("starting_points")
	var each: int = board.get("points_per_level")
	if missing <= 0:
		return 1
	return 1 + ceili(float(missing) / each) if each > 0 else 0
