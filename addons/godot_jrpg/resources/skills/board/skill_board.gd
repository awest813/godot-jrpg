## The hexagons that a character learns with skill points, each one next to another that they know already.
## Several characters can have the same one. See [method Player.learn_panel].
class_name SkillBoard extends Resource

@export var name: String
@export var panels: Array[SkillPanel] = []
## The skill points of each level after the first one.
@export_range(0, 99) var points_per_level: int = 3
## The skill points of a character at level 1.
@export_range(0, 999) var starting_points: int = 0
## The highest id that a panel ever had, so the saves never confuse a new one with one that was deleted.
@export_storage var last_id: int = 0

func get_points_for(level: int) -> int:
	return starting_points + points_per_level * (level - 1)

func get_panel(id: int) -> SkillPanel:
	for panel in panels:
		if panel.id == id:
			return panel
	return null

func get_panel_at(place: Vector2i) -> SkillPanel:
	for panel in panels:
		if panel.place == place:
			return panel
	return null
