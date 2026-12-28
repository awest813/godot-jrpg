## What the party can talk about: on a map ([member Map3D.party_talks]), or anywhere in the game (the project
## setting "Party Talks"). The first ones go first.
class_name PartyTalkList extends Resource

@export var talks: Array[PartyTalk] = []

func get_available() -> Array[PartyTalk]:
	return talks.filter(func(talk: PartyTalk): return talk and talk.is_available())
