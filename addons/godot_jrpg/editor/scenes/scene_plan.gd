## When each command of an event happens, and where the camera and everybody are at any second of it. It has no
## screen and doesn't need the editor. The game scripts don't run here, so it only reads their properties; the
## places come from [SceneMath], like in the game.
@tool
class_name JRPGScenePlan extends RefCounted

const DEMO_PARTY := "res://addons/godot_jrpg/demo/actors/party.tres"
const PLAYER := "player"
const THIS := "this"
const CAMERA_LANE := "Camera"
const WORDS_LANE := "Words"
const SOUND_LANE := "Sound"
const STORY_LANE := "Story"
## The property that says how long a command takes.
const TIMES: Dictionary[StringName, StringName] = {
	&"CommandMoveCamera": &"time", &"CommandReturnCamera": &"time", &"CommandFade": &"time",
	&"CommandCameraShake": &"duration", &"CommandWait": &"duration", &"CommandEmote": &"time",
}
## The time to read a line: some seconds, and more for each letter. The player decides, so it is only a guess.
const LINE_TIME := 0.9
const LETTER_TIME := 0.045
const CHOICE_TIME := 2.5
const FOV := 50.0
## Between the player and who they talk to, in metres.
const TALK_DISTANCE := 1.3
const HEIGHT := 1.8

## Someone in the scene.
class Role extends RefCounted:
	var name: String
	## Null is the player, who isn't on the map yet.
	var node: Node3D
	## A copy to show, or null for something that isn't a character.
	var model: Node3D
	var position: Vector3
	var yaw: float
	## What they do, from the first to the last.
	var steps: Array[Dictionary] = []

	func get_height() -> float:
		return model.get("height") * model.scale.y if model and model.get("height") else 1.0

	func get_player() -> AnimationPlayer:
		return model.find_child("AnimationPlayer", true, false) as AnimationPlayer if model else null

	## The name that the model gives to an animation, or empty if it has none.
	func get_animation(animation: StringName) -> StringName:
		var player := get_player()
		var names: Variant = model.get("animation_names") if model else null
		var own: StringName = names.get(animation, animation) if names is Dictionary else animation
		return own if player and player.has_animation(own) else &""

	func get_length(animation: StringName) -> float:
		var own := get_animation(animation)
		return get_player().get_animation(own).length if own else 0.0

	## Where they are at a second: [code]position[/code], [code]yaw[/code], [code]animation[/code] and
	## [code]moment[/code], the second of the animation.
	func get_state(time: float) -> Dictionary:
		var state := {position = position, yaw = yaw, animation = &"idle", moment = time}
		for step in steps:
			var part: float = time - step.start
			if part < 0.0:
				break
			match step.kind:
				&"walk":
					state.position = SceneMath.get_point(step.path, part * step.speed)
					state.yaw = get_walk_yaw(step, part)
					var is_going: bool = part < step.length
					state.animation = (&"run" if step.speed > 3.0 else &"walk") if is_going else &"idle"
					state.moment = part if is_going else time
				&"turn":
					state.yaw = lerp_angle(step.from, step.to, clampf(part / SceneMath.TURN_TIME, 0.0, 1.0))
				&"play":
					var is_on: bool = step.stays or part < step.length
					state.animation = step.animation if is_on else &"idle"
					state.moment = part if is_on else time
		return state

	func get_walk_yaw(step: Dictionary, time: float) -> float:
		var angle: float = step.from
		for i in range(1, step.path.size()):
			var way: Vector3 = step.path[i] - step.path[i - 1]
			var leg: float = way.length() / step.speed
			if leg > 0.001:
				angle = lerp_angle(angle, atan2(way.x, way.z), 1.0 - exp(-SceneMath.TURN_SPEED * clampf(time, 0.0, leg)))
			time -= leg
			if time <= 0.0:
				break
		return angle

var event: Node3D
var map: Node
## To stop the cameras at the walls. It can be null.
var space: PhysicsDirectSpaceState3D
## The copies of the characters, kept from one plan to the next.
var models: Dictionary[String, Node3D] = {}
## The commands: [code]command[/code], [code]index[/code], [code]lane[/code], [code]start[/code], [code]length[/code],
## and [code]is_open[/code] for one that ends when the player wants.
var blocks: Array[Dictionary] = []
var lanes: PackedStringArray = []
var actors: Dictionary[String, Role] = {}
var shots: Array[Dictionary] = []
var words: Array[Dictionary] = []
var fades: Array[Dictionary] = []
## The bubbles over the heads: [code]who[/code], a [Role], [code]start[/code], [code]length[/code] and [code]emote[/code].
var emotes: Array[Dictionary] = []
var shakes: Array[Dictionary] = []
var length: float = 0.0

func _init(_event: Node3D, _map: Node, commands: Array, _models: Dictionary[String, Node3D] = {}, _space: PhysicsDirectSpaceState3D = null) -> void:
	event = _event
	map = _map
	models = _models
	space = _space
	place_player()
	var time := 0.0
	for i in commands.size():
		if commands[i] == null:
			continue
		var block := {command = commands[i], index = i, lane = STORY_LANE, start = time, length = 0.0, is_open = false}
		read(block)
		blocks.append(block)
		length = maxf(length, time + block.length)
		if commands[i].get("is_wait"):
			time += block.length
	for lane: String in [CAMERA_LANE] + actors.keys() + [WORDS_LANE, SOUND_LANE, STORY_LANE]:
		if blocks.any(func(block: Dictionary): return block.lane == lane):
			lanes.append(lane)

# --- People ---
## The player isn't on the map of the editor. This is where they must be for the event to start.
func place_player() -> void:
	var player := Role.new()
	player.name = PLAYER
	player.model = get_model(PLAYER, null)
	var trigger: int = event.get("trigger") if event and event.get("trigger") != null else 0
	var spawn := map.get("default_spawn") as Node3D if map else null
	if trigger == 2 and spawn:
		player.position = spawn.global_position
		player.yaw = spawn.global_rotation.y + PI
	elif event:
		var body := JRPGPeople.get_visual(event)
		var front := (body if body else event).global_basis.z
		front.y = 0.0
		player.position = event.global_position + (front.normalized() * TALK_DISTANCE if trigger == 0 else Vector3.ZERO)
		player.yaw = atan2(-front.x, -front.z)
	actors[PLAYER] = player

## By the name that the commands use. Null if the map has nobody called like that.
func find_actor(title: String) -> Role:
	if title == PLAYER:
		return actors[PLAYER]
	var node := event if title == THIS else JRPGPeople.find_marker(map, title)
	if node == null:
		return null
	var key := String(node.name)
	if not actors.has(key):
		var actor := Role.new()
		actor.name = key
		actor.node = node
		var body := JRPGPeople.get_visual(node)
		if body == null and JRPGLibrary.is_a(node, &"CharacterVisual3D"):
			body = node
		actor.model = get_model(key, body) if body else null
		actor.position = node.global_position
		# A marker looks to -Z, and a character to +Z.
		actor.yaw = (body if body else node).global_rotation.y + (PI if node is Marker3D else 0.0)
		actors[key] = actor
	return actors[key]

## Who says the words of a dialogue: someone of the map, or the player.
func find_speaker(speaker: String) -> Role:
	if speaker == "":
		return null
	var leader := get_leader()
	if leader and leader.get("name") == speaker:
		return actors[PLAYER]
	return find_actor(speaker.to_pascal_case())

static func get_leader() -> Resource:
	var party := ProjectOptions.get_resource(ProjectOptions.STARTING_PARTY, load(DEMO_PARTY))
	for player: Resource in party.get("players") if party else []:
		if player and player.get("visual"):
			return player
	return null

func get_model(key: String, body: Node3D) -> Node3D:
	var source := ""
	if body:
		source = str(body.get_instance_id())
	if models.has(key) and is_instance_valid(models[key]) and models[key].get_meta(&"source") == source:
		return models[key]
	if models.has(key) and is_instance_valid(models[key]):
		models[key].queue_free()
	var model: Node3D = null
	if body:
		model = body.duplicate()
	elif get_leader():
		model = (get_leader().get("visual") as PackedScene).instantiate()
	if model:
		model.set_meta(&"source", source)
		models[key] = model
	return model

# --- Commands ---
func read(block: Dictionary) -> void:
	var command: Resource = block.command
	var type := JRPGLibrary.get_class_of(command)
	if TIMES.has(type):
		block.length = maxf(command.get(TIMES[type]), 0.0)
	match type:
		&"CommandMoveCamera":
			block.lane = CAMERA_LANE
			var actor := find_actor(command.get("target"))
			if actor:
				add_shot(block.start, block.length, get_view_of(actor, block.start, command.get("distance")), command.get("fov"))
		&"CommandReturnCamera":
			block.lane = CAMERA_LANE
			add_shot(block.start, block.length, null, FOV)
		&"CommandCameraShake":
			block.lane = CAMERA_LANE
			shakes.append({start = block.start, length = block.length, strength = command.get("intensity")})
		&"CommandFade":
			block.lane = CAMERA_LANE
			fades.append({start = block.start, length = block.length, is_out = command.get("kind") == 0, color = command.get("color")})
		&"CommandMoveCharacter":
			read_walk(block)
		&"CommandTurnCharacter":
			var who := find_actor(command.get("character"))
			var goal := find_actor(command.get("towards"))
			if who and goal:
				block.lane = who.name
				var way: Vector3 = goal.get_state(block.start).position - who.get_state(block.start).position
				if Vector2(way.x, way.z).length() > 0.01:
					block.length = SceneMath.TURN_TIME
					who.steps.append({kind = &"turn", start = block.start, from = who.get_state(block.start).yaw, to = atan2(way.x, way.z)})
		&"CommandPlayAnimation":
			var who := find_actor(command.get("character"))
			if who:
				block.lane = who.name
				# With "stays", the next command doesn't wait for the animation.
				block.length = 0.0 if command.get("stays") else who.get_length(command.get("animation"))
				play(who, block.start, command.get("animation"), command.get("stays"))
		&"CommandEmote":
			var who := find_actor(command.get("character"))
			if who:
				block.lane = who.name
				emotes.append({who = who, start = block.start, length = block.length, emote = command.get("emote")})
		&"CommandTalk":
			read_words(block, command.get("lines").map(func(line: Resource):
				return {speaker = line.get("speaker"), text = line.get("text"), animation = line.get("animation"), emote = line.get("emote")} if line else {}))
		&"CommandStartDialogue":
			read_words(block, read_dialogue(command.get("dialogue"), command.get("title")))
		&"CommandShowMessage":
			read_words(block, [{speaker = "", text = command.get("text"), animation = &""}])
		&"CommandShowChoices":
			read_words(block, [{speaker = command.get("speaker"), text = command.get("text"), animation = &""}])
			block.length = maxf(block.length, CHOICE_TIME)
		&"CommandPlaySFX", &"CommandPlayMusic", &"CommandStopMusic", &"CommandPlayJingle", &"CommandMapMusic":
			block.lane = SOUND_LANE

func read_walk(block: Dictionary) -> void:
	var command: Resource = block.command
	var walker := find_actor(command.get("character"))
	if walker == null:
		return
	block.lane = walker.name
	var state := walker.get_state(block.start)
	var path: Array[Vector3] = []
	var points: Array = command.get("points")
	var offset: Vector3 = command.get("offset")
	for point: String in points:
		var target := find_actor(point)
		if target:
			path.append(target.get_state(block.start).position)
			if point == points.back() and offset == Vector3.ZERO and (point == PLAYER or JRPGLibrary.is_a(target.node, &"MapEvent3D")):
				SceneMath.stop_before(path, state.position)
	if offset != Vector3.ZERO:
		path.append((path.back() if path else state.position) + offset)
	path.push_front(state.position)
	for i in path.size():
		path[i].y = path[0].y
	var speed := SceneMath.RUN_SPEED if command.get("runs") else SceneMath.WALK_SPEED
	block.length = SceneMath.get_length(path) / speed
	if block.length > 0.0:
		walker.steps.append({kind = &"walk", start = block.start, length = block.length, path = path, speed = speed, from = state.yaw})

func read_words(block: Dictionary, lines: Array) -> void:
	block.lane = WORDS_LANE
	block.is_open = true
	if block.command.get("shows_speakers") and event:
		var player: Vector3 = actors[PLAYER].get_state(block.start).position
		var other: Vector3 = find_actor(THIS).get_state(block.start).position
		add_shot(block.start, SceneMath.TALK_CAMERA_TIME,
				SceneMath.get_view_of_talk(space, player, other, get_camera(block.start).view.origin), 0.0)
	var time: float = block.start
	for line: Dictionary in lines:
		if line.is_empty() or line.text == "" and line.speaker == "":
			continue
		var seconds: float = LINE_TIME + LETTER_TIME * line.text.length()
		words.append({start = time, length = seconds, speaker = line.speaker, text = line.text})
		var emote: StringName = line.get("emote", &"")
		var who := find_speaker(line.speaker) if line.animation or emote else null
		if who and line.animation:
			play(who, time, line.animation, false)
		if who and emote:
			emotes.append({who = who, start = time, length = seconds, emote = emote})
		time += seconds
	block.length = time - block.start

## The lines of a dialogue file that follow each other from a title, until a question or the end.
static func read_dialogue(dialogue: Resource, title: String) -> Array:
	var found: Array = []
	if dialogue == null or not dialogue.get("lines") is Dictionary:
		return found
	var lines: Dictionary = dialogue.get("lines")
	var id: String = str((dialogue.get("cues") as Dictionary).get(title, "")) if dialogue.get("cues") else ""
	var seen: Dictionary = {}
	while lines.has(id) and not seen.has(id):
		seen[id] = true
		var line: Dictionary = lines[id]
		if line.get("text", "") and line.get("type", "") == "dialogue":
			found.append({speaker = line.get("character", ""), text = line.text, animation = &""})
		id = str(line.get("next_id", ""))
	return found

func play(who: Role, start: float, animation: StringName, stays: bool) -> void:
	if who.get_animation(animation):
		who.steps.append({kind = &"play", start = start, length = who.get_length(animation), animation = animation, stays = stays})

## The emote over the head of someone at a second, or empty.
func get_emote(who: Role, time: float) -> StringName:
	for shown in emotes:
		if shown.who == who and time >= shown.start and time < shown.start + shown.length:
			return shown.emote
	return &""

# --- Camera ---
func get_view_of(actor: Role, time: float, distance: float) -> Transform3D:
	if actor.node is Marker3D:
		return actor.node.global_transform.orthonormalized()
	var state := actor.get_state(time)
	return SceneMath.get_view_of(space, state.position, Vector3.BACK.rotated(Vector3.UP, state.yaw), actor.get_height(), distance)

## A shot without a [param view] goes back to the player. A [param fov] of 0 doesn't change it.
func add_shot(start: float, seconds: float, view: Variant, fov: float) -> void:
	var before := get_camera(start)
	shots.append({start = start, length = seconds, from = before.view, to = view, from_fov = before.fov, fov = fov if fov > 0.0 else before.fov})

## The [code]view[/code] and the [code]fov[/code] of the camera at a second.
func get_camera(time: float) -> Dictionary:
	var shot: Dictionary = {}
	for other in shots:
		if other.start <= time:
			shot = other
	if shot.is_empty():
		return {view = get_player_view(time), fov = FOV}
	var weight := SceneMath.ease_camera((time - shot.start) / shot.length) if shot.length > 0.0 else 1.0
	var goal: Transform3D = shot.to if shot.to != null else get_player_view(time)
	return {view = (shot.from as Transform3D).interpolate_with(goal, weight), fov = lerpf(shot.from_fov, shot.fov, weight)}

## The camera of the game while the player walks: behind them, as they were at the start.
func get_player_view(time: float) -> Transform3D:
	var player := actors[PLAYER]
	var own := map.get_node_or_null("PlayerCamera") as Node3D if map else null
	var pitch := own.rotation.x if own else deg_to_rad(-18.0)
	var far: float = own.get("spring_length") if own and own.get("spring_length") else 6.4
	var point: Vector3 = player.get_state(time).position + Vector3.UP * 1.3
	return SceneMath.get_view(space, point, Basis.from_euler(Vector3(pitch, player.yaw + PI, 0.0)).z, far)

func get_shake(time: float) -> Vector2:
	var sum := Vector2.ZERO
	for shake in shakes:
		var part: float = time - shake.start
		if part >= 0.0 and part < shake.length:
			sum += Vector2(sin(part * 61.0), sin(part * 73.0)) * shake.strength * (1.0 - part / shake.length)
	return sum

# --- Screen ---
func get_fade(time: float) -> Color:
	var color := Color(0, 0, 0, 0)
	for fade in fades:
		if fade.start <= time:
			var weight: float = clampf((time - fade.start) / fade.length, 0.0, 1.0) if fade.length > 0.0 else 1.0
			color = Color(fade.color, weight if fade.is_out else 1.0 - weight)
	return color

## What is being said, or an empty dictionary.
func get_words(time: float) -> Dictionary:
	for line in words:
		if time >= line.start and time < line.start + line.length:
			return line
	return {}

func find_block(command: Object) -> Dictionary:
	for block in blocks:
		if block.command == command:
			return block
	return {}
