## The quests that the player knows, and how far each one is. [code]GameManager.quests[/code] is the one of the
## game being played.
##
## Where a quest is expected, the name of its file works too. This is for the dialogues:
## [code]if GameManager.quests.is_active("lost_soldier")[/code]
class_name QuestLog extends RefCounted

enum State {UNKNOWN, ACTIVE, DONE, FAILED}
enum News {STARTED, ADVANCED, COUNTED, DONE, FAILED}

class Entry:
	var state: State = State.ACTIVE
	## The place in [member Quest.steps].
	var step: int = 0
	## The enemies of the step that were defeated.
	var defeated: int = 0
	## When it was done.
	var day: int = 0

var entries: Dictionary[Quest, Entry] = {}
## What the player wasn't told yet: the [code]quest[/code], and the [code]kind[/code] from [enum News].
var news: Array[Dictionary] = []

# --- Questions ---
func find(quest: Variant) -> Quest:
	if quest is Quest:
		return quest
	for known in entries:
		if known.resource_path.get_file().get_basename() == str(quest):
			return known
	return null

func get_state(quest: Variant) -> State:
	var found := find(quest)
	return entries[found].state if entries.has(found) else State.UNKNOWN

func is_active(quest: Variant) -> bool:
	return get_state(quest) == State.ACTIVE

func is_done(quest: Variant) -> bool:
	return get_state(quest) == State.DONE

## The step being done, counted from 1. 0 when the quest isn't active.
func get_step_number(quest: Variant) -> int:
	return entries[find(quest)].step + 1 if is_active(quest) else 0

## The ones in progress, or the ones that ended. The main ones go first.
func get_quests(active: bool) -> Array[Quest]:
	var found: Array[Quest] = []
	for main: bool in [true, false]:
		for quest in entries:
			if quest.is_main == main and (entries[quest].state == State.ACTIVE) == active:
				found.append(quest)
	return found

# --- Changes ---
## Returns false if it was already known. With [param again], one that was done can start from the beginning.
func start(quest: Quest, again: bool = false) -> bool:
	if entries.has(quest) and not (again and is_done(quest)):
		return false
	# The last one that was taken goes at the end of the list.
	entries.erase(quest)
	entries[quest] = Entry.new()
	add_news(quest, News.STARTED)
	check()
	return true

## Ends the current step. The quest is done after the last one.
func advance(quest: Quest) -> void:
	if not is_active(quest):
		return
	var entry := entries[quest]
	if entry.step + 1 >= quest.steps.size():
		complete(quest)
		return
	entry.step += 1
	entry.defeated = 0
	add_news(quest, News.ADVANCED)
	check()

## Ends it from any step, and gives the rewards.
func complete(quest: Quest) -> void:
	if not is_active(quest):
		return
	entries[quest].state = State.DONE
	entries[quest].day = GameManager.clock.day
	quest.give_rewards(GameManager.party)
	add_news(quest, News.DONE)

## Whether the player can hand over what the step asks for, or came back when that was all that was left.
func can_hand_in(quest: Variant) -> bool:
	var step := get_step(find(quest)) if is_active(quest) else null
	return step != null and step.is_ready()

## Takes what the step asks for, and ends it. Returns false if something is missing.
func hand_in(quest: Quest) -> bool:
	if not can_hand_in(quest):
		return false
	var step := get_step(quest)
	if step.delivery:
		GameManager.party.inventory.remove_item(step.delivery, step.amount)
	advance(quest)
	return true

## Whether somebody asked for it, and there isn't enough yet.
func is_wanted(stuff: Stuff) -> bool:
	return get_quests(true).any(func(quest: Quest):
		var step := get_step(quest)
		return step != null and step.delivery == stuff and not step.is_ready())

func fail(quest: Quest) -> void:
	if is_active(quest):
		entries[quest].state = State.FAILED
		add_news(quest, News.FAILED)

## Ends the steps whose conditions are true now.
func check() -> void:
	for quest: Quest in entries.keys():
		if is_active(quest):
			var step := get_step(quest)
			if step and step.is_met(entries[quest].defeated):
				# It checks again for the next step.
				advance(quest)

## After a victory.
func count_defeated(enemies: Array[Enemy]) -> void:
	for quest: Quest in entries.keys():
		var step := get_step(quest) if is_active(quest) else null
		if step and step.enemy and entries[quest].defeated < step.amount and enemies.has(step.enemy):
			entries[quest].defeated = mini(entries[quest].defeated + enemies.count(step.enemy), step.amount)
			add_news(quest, News.COUNTED)
	check()

func get_step(quest: Quest) -> QuestStep:
	var index := entries[quest].step
	return quest.steps[index] if index < quest.steps.size() else null

# --- News ---
func add_news(quest: Quest, kind: News) -> void:
	# Only where the quest is now matters, not how it got there.
	news = news.filter(func(old: Dictionary): return old.quest != quest or old.kind == News.STARTED)
	news.append({quest = quest, kind = kind})

## The player read it somewhere else.
func forget_news(quest: Quest) -> void:
	news = news.filter(func(old: Dictionary): return old.quest != quest)

func get_step_text(quest: Quest) -> String:
	var step := get_step(quest)
	return step.get_text(entries[quest].defeated) if step else ""
