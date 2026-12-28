## Something that the party talks about when the player asks them. See [PartyTalkList].
class_name PartyTalk extends Resource

const EDITOR_TEXT := "{lines}"

## They only say it while this is true. Empty is always.
@export var condition: Condition
@export var lines: Array[TalkLine] = []

## Everybody who says something has to be in the party.
func is_available() -> bool:
	if lines.is_empty() or condition and not condition.is_met():
		return false
	var names: Array = GameManager.party.get_members().map(func(member: Player): return member.name)
	return lines.all(func(line: TalkLine): return line and (line.speaker == "" or names.has(line.speaker)))

## The switch that remembers that it was said. Other words are something new to say.
func get_switch_name() -> String:
	var words := ""
	for line in lines:
		words += "%s:%s\n" % [line.speaker, line.text]
	return "party_talk/%x" % words.hash()

func is_new() -> bool:
	return not GameManager.get_switch(get_switch_name())
