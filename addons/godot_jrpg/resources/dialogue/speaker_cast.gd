## Everybody who talks in a game. A member of the party doesn't need to be here, unless they have moods.
class_name SpeakerCast extends Resource

@export var speakers: Array[Speaker] = []

func find(speaker_name: String) -> Speaker:
	for speaker in speakers:
		if speaker and speaker.name == speaker_name:
			return speaker
	return null
