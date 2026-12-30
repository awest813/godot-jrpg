## Something that someone says in a [CommandTalk] or a [PartyTalk].
class_name TalkLine extends Resource

const EDITOR_TEXT := "[{speaker}: ]{text}"
## What a dialogue file would take for something else when nobody says the line.
const SYNTAX: PackedStringArray = ["-", "~", "#", "%", "|", "$", "if ", "elif ", "else", "while ", "match ", "when ", "do ", "do! ", "set ", "import ", "using "]
## Nobody sees it, and the line doesn't start with those anymore.
const INVISIBLE := "\u200b"

## Who says it, like in the [SpeakerCast] or the party. Empty is nobody: a sign, or what happens.
@export var speaker: String
## [code]{{GameManager.clock.day}}[/code] and BBCode work, like in the dialogue files.
@export_multiline var text: String
## Another face of the speaker. See [member Speaker.moods].
@export var mood: StringName
## What the character does on the map while they say it.
@export var animation: StringName
## A small bubble over their head: the name of a picture of [Emote3D].
@export_custom(PROPERTY_HINT_ENUM_SUGGESTION, "surprise,question,silence,anger,love,song,worry,idea,sleep") var emote: StringName

static func create(_speaker: String, _text: String, _mood: StringName = &"", _animation: StringName = &"", _emote: StringName = &"") -> TalkLine:
	var line := TalkLine.new()
	line.speaker = _speaker
	line.text = _text
	line.mood = _mood
	line.animation = _animation
	line.emote = _emote
	return line

## The line as a dialogue file has it.
func to_script_line() -> String:
	var words := text.strip_edges().replace("\n", "[br]").replace("=>", "=%s>" % INVISIBLE)
	if speaker:
		words = "%s: %s" % [speaker, words if words else "..."]
	else:
		words = keep_words(words)
	if mood:
		words += " [#mood=%s]" % mood
	if animation:
		words += " [#animation=%s]" % animation
	if emote:
		words += " [#emote=%s]" % emote
	return words

## Without a speaker, a dialogue file could read some words as something else.
static func keep_words(words: String) -> String:
	words = words.replace(":", "\\:")
	for start in SYNTAX:
		if words.begins_with(start):
			return INVISIBLE + words
	return words

## Empty lines are left out. Returns null if nothing is left.
static func make_dialogue(lines: Array[TalkLine]) -> DialogueResource:
	var script: PackedStringArray = ["~ start"]
	for line in lines:
		if line and (line.speaker or line.text.strip_edges()):
			script.append(line.to_script_line())
	if script.size() == 1:
		return null
	script.append("=> END")
	return DialogueManager.create_resource_from_text("\n".join(script))
