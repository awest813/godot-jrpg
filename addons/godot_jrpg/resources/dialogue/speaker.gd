## Someone who talks in the dialogues: their face and their colour.
class_name Speaker extends Resource

## Like the dialogues write it, before the ":".
@export var name: String
@export var face: Texture2D
## Other faces, for [code][#mood=angry][/code] in a line.
@export var moods: Dictionary[StringName, Texture2D] = {}
## The colour of the name.
@export var color: Color = Color(1.0, 0.86, 0.45)
## The voice of the letters: 0.6 is deep, 1.5 is high, and 0 is silent.
@export_range(0.0, 2.0, 0.05) var voice_pitch: float = 1.0

func get_face(mood: StringName) -> Texture2D:
	return moods.get(mood, face)
