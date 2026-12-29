## Ready-made scenes and shots, without needing the editor. The tools add them with undo.
@tool
class_name JRPGScenes extends RefCounted

const SHOTS := "Shots"
const TEMPLATES: Array[Dictionary] = [
	{id = &"talk", title = "Two people talk", tooltip = "The camera goes beside them."},
	{id = &"approach", title = "Someone comes and talks", tooltip = "They walk to the player first."},
	{id = &"arrive", title = "Show a place", tooltip = "From black, the camera travels from the view of the editor. It makes two shots."},
	{id = &"surprise", title = "Something happens", tooltip = "The ground shakes, and everybody looks."},
]

static func make_shot(target: String, time: float) -> Resource:
	return JRPGPeople.make(&"CommandMoveCamera", {target = target, time = time})

static func make_walk(character: String, points: Array) -> Resource:
	return JRPGPeople.make(&"CommandMoveCharacter", {character = character, points = Array(points, TYPE_STRING, &"", null)})

## Goes on at the same time as the next command.
static func with_next(command: Resource) -> Resource:
	command.set("is_wait", false)
	return command

static func make_talk(speaker: String, text: String) -> Resource:
	return JRPGPeople.make(&"CommandTalk", {
		lines = JRPGTalk.make_lines([JRPGTalk.make_line(speaker, text)]), shows_speakers = true,
	})

static func make_shot_marker(map: Node, base: String, view: Transform3D) -> Marker3D:
	var marker := Marker3D.new()
	marker.name = JRPGPeople.get_free_name(map, base)
	marker.transform = ((map as Node3D).global_transform if map is Node3D else Transform3D.IDENTITY).affine_inverse() * view.orthonormalized()
	return marker

## The commands of a template and the markers that the map needs for them. [param view] is what the editor shows now.
static func make_template(id: StringName, map: Node, event: Node, view: Transform3D) -> Dictionary:
	var speaker := String(event.name) if JRPGLibrary.is_a(event, &"NPC3D") else ""
	match id:
		&"talk":
			return {markers = [], commands = [make_talk(speaker, "...")]}
		&"approach":
			return {markers = [], commands = [
				with_next(JRPGPeople.make(&"CommandMoveCamera", {target = "this", time = 0.8, distance = 4.5})),
				make_walk("this", ["player"]),
				make_talk(speaker, "Wait!"),
			]}
		&"arrive":
			var first := make_shot_marker(map, String(event.name) + "Shot", view)
			# The names have to be different before they are on the map.
			var last := make_shot_marker(map, String(event.name) + "ShotEnd", view.translated_local(Vector3(0, 0, -4.0)))
			return {markers = [first, last], commands = [
				JRPGPeople.make(&"CommandFade", {kind = 0, time = 0.3}),
				make_shot(first.name, 0.0),
				with_next(JRPGPeople.make(&"CommandFade", {kind = 1, time = 1.0})),
				make_shot(last.name, 4.0),
				JRPGPeople.make(&"CommandWait", {duration = 0.8}),
			]}
		&"surprise":
			return {markers = [], commands = [
				with_next(JRPGPeople.make(&"CommandCameraShake", {intensity = 0.2, duration = 1.2})),
				JRPGPeople.make(&"CommandWait", {duration = 0.6}),
				JRPGPeople.make(&"CommandTurnCharacter", {character = "player", towards = "this"}),
				make_talk(speaker, "What was that?"),
			]}
	return {markers = [], commands = []}

## The names that a command can use: the player, the event, and the people of the map.
static func find_people(map: Node, event: Node) -> PackedStringArray:
	var names: PackedStringArray = [JRPGScenePlan.PLAYER]
	for node in map.find_children("*", "Node3D", true, false) if map else []:
		if node == event or JRPGLibrary.is_a(node, &"MapEvent3D") and JRPGPeople.get_visual(node):
			names.append(JRPGScenePlan.THIS if node == event else String(node.name))
	return names

## Where a command that is dragged to a second goes: before the first one that starts later than that.
static func get_index_at(blocks: Array[Dictionary], time: float) -> int:
	for block in blocks:
		if block.start + block.length * 0.5 > time:
			return block.index
	return blocks[-1].index + 1 if blocks else 0
