## Tells the news of the quests in a corner of the map, one after the other, when nothing else happens.
class_name QuestNotice extends PanelContainer

const TITLES: Dictionary[QuestLog.News, String] = {
	QuestLog.News.STARTED: "New quest",
	QuestLog.News.ADVANCED: "Quest",
	QuestLog.News.COUNTED: "Quest",
	QuestLog.News.DONE: "Quest complete",
	QuestLog.News.FAILED: "Quest failed",
}
const TIME := 3.2
const FADE_TIME := 0.25

@onready var title: Label = %Title
@onready var text: Label = %Text

var tween: Tween

func _ready() -> void:
	hide()

func _process(_delta: float) -> void:
	var is_free := GameManager.game_state == GameManager.GameStates.MAP and not SceneFlow.is_changing and MenuManager.stack.is_empty()
	if tween:
		# A menu or a dialogue would cover it. It goes on afterwards.
		visible = is_free
		if is_free:
			tween.play()
		else:
			tween.pause()
	elif is_free and GameManager.quests.news:
		var news: Dictionary = GameManager.quests.news.pop_front()
		show_news(news.quest, news.kind)

func show_news(quest: Quest, kind: QuestLog.News) -> void:
	title.text = "%s: %s" % [tr(TITLES[kind]), tr(quest.display_name)]
	match kind:
		QuestLog.News.DONE:
			text.text = quest.get_reward_text()
		QuestLog.News.FAILED:
			text.text = ""
		_:
			text.text = GameManager.quests.get_step_text(quest)
	if kind == QuestLog.News.DONE:
		Audio.play_jingle(Audio.sounds.quest_done)
	else:
		Audio.play_sfx(Audio.sounds.quest_news)
	text.visible = text.text != ""
	reset_size()
	modulate.a = 0.0
	show()
	tween = create_tween()
	tween.tween_property(self, "modulate:a", 1.0, FADE_TIME)
	tween.tween_interval(TIME)
	tween.tween_property(self, "modulate:a", 0.0, FADE_TIME)
	tween.tween_callback(finish)

func finish() -> void:
	hide()
	tween = null
