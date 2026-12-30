## What the editors of conversations know, without needing the editor. See [TalkLine].
@tool
class_name JRPGTalk extends RefCounted

## What the letters can do. The ones without an end are a moment of the text.
const EFFECTS: Array[Dictionary] = [
	{title = "Another colour", start = "[color=#ffd966]", end = "[/color]"},
	{title = "Trembling", start = "[shake rate=18 level=9]", end = "[/shake]"},
	{title = "Waving", start = "[wave amp=26 freq=5]", end = "[/wave]"},
	{title = "Shouting", start = "[font_size=22]", end = "[/font_size]"},
	{title = "Whispering", start = "[font_size=11]", end = "[/font_size]"},
	{title = "Slowly", start = "[speed=0.35]", end = "[/speed]"},
	{title = "A pause here", start = "[wait=0.6]"},
]
const DEMO_CAST := "res://addons/godot_jrpg/demo/dialogues/cast.tres"

## Everybody with a face: the speakers of the game first, and then the characters who can be in the party.
## Each one has [code]name[/code], [code]face[/code], [code]moods[/code] and [code]visual[/code].
static func find_speakers() -> Array[Dictionary]:
	var speakers: Array[Dictionary] = []
	var cast := ProjectOptions.get_resource(ProjectOptions.CAST, load(DEMO_CAST))
	for speaker: Resource in cast.get("speakers") if cast else []:
		if speaker and speaker.get("name"):
			speakers.append({name = speaker.get("name"), face = speaker.get("face"), moods = speaker.get("moods"), visual = null})
	for path in JRPGLibrary.find_resources(&"Player"):
		var player := load(path) as Resource
		var found := find_speaker(speakers, player.get("name"))
		if found.is_empty():
			speakers.append({name = player.get("name"), face = player.get("face"), moods = {}, visual = player.get("visual")})
		else:
			found.visual = player.get("visual")
			found.face = found.face if found.face else player.get("face")
	return speakers

static func find_speaker(speakers: Array[Dictionary], speaker_name: String) -> Dictionary:
	for speaker in speakers:
		if speaker.name == speaker_name:
			return speaker
	return {}

static func get_face(speakers: Array[Dictionary], speaker_name: String, mood: StringName) -> Texture2D:
	var speaker := find_speaker(speakers, speaker_name)
	return speaker.moods.get(mood, speaker.face) if speaker else null

## The names of the emotes: the ones of the game, in the order of the list. See [Emote3D].
static func get_emotes() -> Array[StringName]:
	return Array(JRPGLibrary.get_script_of(&"Emote3D").get_script_constant_map().NAMES, TYPE_STRING_NAME, &"", null)

static func get_emote_picture(emote: StringName) -> Texture2D:
	var path := "%s%s.png" % [JRPGLibrary.get_script_of(&"Emote3D").get_script_constant_map().FOLDER, emote]
	return load(path) if emote and ResourceLoader.exists(path) else null

## In metres.
static func get_emote_size() -> float:
	return JRPGLibrary.get_script_of(&"Emote3D").get_script_constant_map().SIZE

## Puts an effect around the letters from [param from] to [param to], and returns the whole text. Without any letters
## between them it is around the whole text. A mark that has no end, like a pause, goes at [param to].
static func add_effect(text: String, effect: Dictionary, from: int, to: int) -> String:
	if not effect.has("end"):
		return text.insert(to, effect.start)
	if from == to:
		from = 0
		to = text.length()
	return text.substr(0, from) + effect.start + text.substr(from, to - from) + effect.end + text.substr(to)

static func make_line(speaker: String = "", text: String = "") -> Resource:
	var line := JRPGLibrary.create(&"TalkLine")
	line.set("speaker", speaker)
	line.set("text", text)
	return line

static func make_lines(lines: Array) -> Array:
	return Array(lines, TYPE_OBJECT, &"Resource", JRPGLibrary.get_script_of(&"TalkLine"))

## Who answers: the one who talked before this line. With one speaker, it is them again.
static func guess_speaker(lines: Array, index: int, default: String = "") -> String:
	if index <= 0 or index > lines.size() or lines[index - 1] == null:
		return default
	var last: String = lines[index - 1].get("speaker")
	for i in range(index - 2, -1, -1):
		if lines[i] and lines[i].get("speaker") != last:
			return lines[i].get("speaker")
	return last

## Lines written like in a theatre play: [code]Lyra: The stones are warm.[/code]
## What has no name in front goes on with the line before. The tags of the dialogue files work.
static func read_script(text: String) -> Array:
	var lines: Array = []
	var name_expression := RegEx.create_from_string("^([^:.!?,\"\\[]{1,30}): *(.*)$")
	var tag_expression := RegEx.create_from_string(" *\\[#(mood|animation|emote)=([^\\]]+)\\]")
	for row in text.split("\n"):
		row = row.strip_edges()
		if row == "":
			continue
		var found := name_expression.search(row)
		var tags := tag_expression.search_all(row)
		var words := tag_expression.sub(found.get_string(2) if found else row, "", true)
		var line: Resource = lines[-1] if lines and not found else null
		if line:
			line.set("text", line.get("text") + "\n" + words)
		else:
			line = make_line(found.get_string(1).strip_edges() if found else "", words)
			lines.append(line)
		for tag in tags:
			line.set(tag.get_string(1), StringName(tag.get_string(2).strip_edges()))
	return lines
