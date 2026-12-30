## Conversations written in the events, and how the editor reads and writes them.
extends TestCase

func read(lines: Array[TalkLine]) -> Array:
	var said := []
	var dialogue := TalkLine.make_dialogue(lines)
	var line := await dialogue.get_next_dialogue_line("start")
	while line:
		said.append([line.character, line.text.replace(TalkLine.INVISIBLE, ""), line.get_tag_value("mood"), line.get_tag_value("animation")])
		line = await dialogue.get_next_dialogue_line(line.next_id)
	return said

func test_any_words_can_be_said() -> void:
	var texts: PackedStringArray = ["- I'll go: now", "if you say so", "~ waves", "# one", "=> there", "50% off", "% of what?", "do it", "else what", "at 10:30", "Note: closed", "go => on", "[sigh]", "100"]
	for speaker: String in ["", "Lyra"]:
		for text in texts:
			var said := await read([TalkLine.create(speaker, text)])
			check_eq(said, [[speaker, text, "", ""]], "\"%s\" by \"%s\"" % [text, speaker])

func test_lines_have_a_mood_and_a_gesture() -> void:
	var said := await read([TalkLine.create("Lyra", "One\ntwo", &"sad", &"cast"), null, TalkLine.new(), TalkLine.create("Brandt", "")])
	check_eq(said, [["Lyra", "One[br]two", "sad", "cast"], ["Brandt", "...", "", ""]], "the empty one is left out")
	check(TalkLine.make_dialogue([TalkLine.new()]) == null, "nothing to say")

func test_scripts_are_read() -> void:
	var lines := JRPGTalk.read_script("Lyra: Who: me?\n\n  It can't be. [#animation=item]\nOld Man: \"Go: now\" [#mood=angry]\nA door opens.")
	check_eq(lines.map(func(line: TalkLine): return [line.speaker, line.text]),
			[["Lyra", "Who: me?\nIt can't be."], ["Old Man", "\"Go: now\"\nA door opens."]], "the names and the words")
	check_eq([lines[0].animation, lines[1].mood], [&"item", &"angry"], "the tags")
	check_eq(JRPGTalk.read_script("It rains.\nBob: Yes.").map(func(line: TalkLine): return line.speaker), ["", "Bob"], "nobody")
	check_eq(JRPGTalk.read_script("\n \n"), [], "nothing")

func test_who_answers() -> void:
	var lines := JRPGTalk.make_lines(["Lyra", "Brandt", "Brandt"].map(func(speaker: String): return JRPGTalk.make_line(speaker)))
	check_eq(JRPGTalk.guess_speaker(lines, 3), "Lyra", "the other one")
	check_eq(JRPGTalk.guess_speaker(lines, 1), "Lyra", "alone")
	check_eq(JRPGTalk.guess_speaker(lines, 0, "Tam"), "Tam", "the first one")

func test_faces() -> void:
	var speakers := JRPGTalk.find_speakers()
	check(JRPGTalk.get_face(speakers, "Maro", &"") != null and JRPGTalk.get_face(speakers, "Lyra", &"unknown") != null, "faces of the cast and of the party")
	check(JRPGTalk.get_face(speakers, "A sign", &"") == null, "no face")

func test_the_validator_reads_party_talks() -> void:
	var validator := JRPGValidator.new()
	var talk := PartyTalk.new()
	talk.lines = [TalkLine.create("Maro", "Hello"), TalkLine.create("Lyra", " ")]
	var list := PartyTalkList.new()
	list.talks = [talk, PartyTalk.new()]
	validator.check_resource(list)
	check_eq(validator.problems.size(), 3, "an empty talk, a line without words, and someone who can't be there")

func test_emotes_and_effects_of_the_letters() -> void:
	var line := TalkLine.create("Lyra", "Oh!", &"", &"", &"surprise")
	check(line.to_script_line().ends_with("[#emote=surprise]"), "the tag")
	check_eq(JRPGTalk.read_script("Lyra: Oh! [#emote=love]")[0].emote, &"love", "it is read from a script")
	for emote in JRPGTalk.get_emotes():
		check(JRPGTalk.get_emote_picture(emote) != null, "%s has a picture" % emote)
	var wave: Dictionary = JRPGTalk.EFFECTS.filter(func(effect: Dictionary): return effect.start.begins_with("[wave"))[0]
	check_eq(JRPGTalk.add_effect("a big wave", wave, 2, 5), "a [wave amp=26 freq=5]big[/wave] wave", "around some words")
	check_eq(JRPGTalk.add_effect("big", wave, 0, 0), "[wave amp=26 freq=5]big[/wave]", "around everything")
	check_eq(JRPGTalk.add_effect("Oh. Well.", {start = "[wait=0.6]"}, 3, 3), "Oh.[wait=0.6] Well.", "a pause")
