## What the party can talk about: on a map ([member Map3D.party_talks]), or anywhere in the game (the project
## setting "Party Talks"). The first ones go first.
class_name PartyTalkList extends Resource

@export var talks: Array[PartyTalk] = []

func get_available() -> Array[PartyTalk]:
	return talks.filter(func(talk: PartyTalk): return talk and talk.is_available())

## The first new one, or the one after [param last]. Null if there is none.
static func find_next(available: Array[PartyTalk], last: PartyTalk) -> PartyTalk:
	for talk in available:
		if talk.is_new():
			return talk
	return available[(available.find(last) + 1) % available.size()] if available else null
