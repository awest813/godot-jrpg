## The party talks when the player asks them.
extends TestCase

var director: Director
var map: Map3D

func before_each() -> void:
	director = (load("res://addons/godot_jrpg/nodes/director/director.tscn") as PackedScene).instantiate()
	director.splash_screen = load("res://addons/godot_jrpg/demo/maps/town.tscn")
	GameManager.start_new_game()
	GameManager.set_switch("town/Events/Opening", true)
	add_child(director)
	await wait_until(func(): return director.current_scene is Map3D and not SceneFlow.is_changing)
	map = director.current_scene

func after_each() -> void:
	for balloon in get_tree().root.find_children("*", "DialogueBalloon", true, false):
		balloon.free()
	director.queue_free()
	await director.tree_exited
	GameManager.start_new_game()

func get_balloon() -> DialogueBalloon:
	var found := get_tree().root.find_children("*", "DialogueBalloon", true, false)
	return found[0] if found else null

func get_chat() -> PartyChat:
	return map.get_node("PartyChat")

func press(action: String) -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		get_viewport().push_input(event)

func make_talk(speaker: String, text: String, condition: Condition = null) -> PartyTalk:
	var talk := PartyTalk.new()
	talk.lines = [TalkLine.create(speaker, text)]
	talk.condition = condition
	return talk

func test_the_button_starts_a_talk() -> void:
	press("party_talk")
	check(await wait_until(func(): return get_balloon() and get_balloon().line), "they talk")
	check(not GameManager.can_act and map.followers.is_talking, "the player waits, and the party looks at them")
	press("party_talk")
	var lines := map.party_talks.talks[1].lines
	check_eq(get_balloon().line.text, lines[0].text, "by day, not about the lamps")
	check(get_balloon().face.visible, "with a face")
	for i in lines.size():
		var line := get_balloon().line
		press("action")
		press("action")
		if i < lines.size() - 1:
			check(await wait_until(func(): return get_balloon() and get_balloon().line and get_balloon().line != line), "the next line")
	check(await wait_until(func(): return GameManager.can_act), "it ends")
	check(not map.followers.is_talking, "and they look ahead")
	check(not map.party_talks.talks[1].is_new(), "it was said")

func test_what_is_new_goes_first() -> void:
	var chat := get_chat()
	map.party_talks = PartyTalkList.new()
	GameManager.party_talks = PartyTalkList.new()
	check(chat.find_next() == null, "nothing to say")
	var night := ConditionTime.new()
	night.from_hour = 20
	night.to_hour = 6
	map.party_talks.talks = [make_talk("Lyra", "The lamps!", night), make_talk("Brandt", "Hm.")]
	GameManager.party_talks.talks = [make_talk("Maro", "I'm not here."), make_talk("Rowan", "Let's go.")]
	var order := []
	for i in 4:
		chat.last = chat.find_next()
		GameManager.set_switch(chat.last.get_switch_name())
		order.append(chat.last.lines[0].text)
	check_eq(order, ["Hm.", "Let's go.", "Hm.", "Let's go."], "then they repeat")
	GameManager.clock.set_time(22.0)
	check_eq(chat.find_next().lines[0].text, "The lamps!", "at night")
	map.party_talks.talks[1].lines[0].text = "Hm?"
	check(map.party_talks.talks[1].is_new(), "other words are new")
	var lyra := GameManager.party.get_members().filter(func(member: Player): return member.name == "Lyra")[0] as Player
	GameManager.party.leave(lyra)
	check(not map.party_talks.talks[0].is_available(), "she isn't in the party")
	GameManager.party_talks = load("res://addons/godot_jrpg/demo/dialogues/party_talks.tres")

func test_a_mark_tells_that_there_is_something_new() -> void:
	var chat := get_chat()
	check(await wait_until(func(): return chat.mark.visible), "the mark")
	chat.mark_time = 0.05
	check(await wait_until(func(): return not chat.mark.visible), "only for a while")

func test_a_question_with_a_speaker() -> void:
	var command := CommandShowChoices.new()
	command.speaker = "Maro"
	command.text = "- Ready: yes?"
	var choice := Choice.new()
	command.choices = [choice]
	command.execute(CommandContext.new(null, map))
	check(await wait_until(func(): return get_balloon() and get_balloon().line), "asks")
	check_eq([get_balloon().line.character, get_balloon().line.text, get_balloon().line.responses.size()], ["Maro", "- Ready: yes?", 1], "who and what")
