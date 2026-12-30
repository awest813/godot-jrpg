## What a victory gave: the money, the things and the XP of everybody, and then a page for each one who learned something.
## It reads only the [BattleEvent]s.
class_name BattleVictory extends Control

signal continued

const PANEL_TIME := 0.25

## In seconds, or 0 to wait for the player. For the tests, which don't press anything.
static var auto_time: float = 0.0

@export var member_scene: PackedScene
@export var row_scene: PackedScene

@onready var banner: Label = %Banner
@onready var results: PanelContainer = %Results
@onready var member_list: VBoxContainer = %Members
@onready var money_label: Label = %MoneyLabel
@onready var item_list: VBoxContainer = %Items
@onready var news: PanelContainer = %News
@onready var news_face: TextureRect = %Face
@onready var news_title: Label = %Title
@onready var stats_view: StatsView = %Stats
@onready var learned: RichTextLabel = %Learned

var is_waiting: bool = false

func _ready() -> void:
	results.hide()
	news.hide()

## Ends when the player has seen everything.
func play(events: Array[BattleEvent]) -> void:
	var growths: Array[BattleGrowth] = []
	var money := 0
	var found: Dictionary[Stuff, int] = {}
	for event in events:
		match event.type:
			BattleEvent.Type.XP_EARNED:
				growths = event.growths
			BattleEvent.Type.MONEY_EARNED:
				money = event.amount
			BattleEvent.Type.ITEM_FOUND:
				found[event.stuff] = found.get(event.stuff, 0) + 1
	show_banner()
	money_label.text = "+%d %s" % [money, tr(GameManager.money_name)]
	for stuff in found:
		var row: Button = row_scene.instantiate()
		row.focus_mode = Control.FOCUS_NONE
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.text = tr(stuff.display_name)
		row.icon = stuff.icon
		row.get_node("Price").text = "x%d" % found[stuff] if found[stuff] > 1 else ""
		item_list.add_child(row)
	for growth in growths:
		var member := member_scene.instantiate() as VictoryMember
		member_list.add_child(member)
		member.setup(growth)
	appear(results)
	if money > 0:
		Audio.play_sfx(Audio.sounds.money)
	for member: VictoryMember in member_list.get_children():
		member.fill()
	await wait_for_player()
	if member_list.get_children().any(func(member: VictoryMember): return member.is_filling()):
		# The first press only hurries.
		for member: VictoryMember in member_list.get_children():
			member.finish()
		await wait_for_player()
	for growth in growths:
		await show_news(growth.player, growth, events)
	for event in events:
		if event.type == BattleEvent.Type.CLASS_LEVELED_UP and not growths.any(func(growth: BattleGrowth): return growth.player == event.battler):
			await show_news(event.battler as Player, null, events)

func show_banner() -> void:
	banner.pivot_offset = banner.size / 2.0
	var tween := create_tween().set_parallel()
	tween.tween_property(banner, "scale", Vector2.ONE, PANEL_TIME).from(Vector2.ONE * 1.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween.tween_property(banner, "modulate:a", 1.0, PANEL_TIME).from(0.0)

func appear(panel: Control) -> void:
	panel.show()
	var tween := panel.create_tween().set_parallel()
	tween.tween_property(panel, "position:y", panel.position.y, PANEL_TIME).from(panel.position.y + 20.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(panel, "modulate:a", 1.0, PANEL_TIME).from(0.0)

## Nothing, if the player learned nothing.
func show_news(player: Player, growth: BattleGrowth, events: Array[BattleEvent]) -> void:
	var titles: PackedStringArray = []
	var lines: PackedStringArray = []
	var has_level := growth != null and growth.level > growth.old_level
	if has_level:
		titles.append(tr("%s reached level %d!") % [tr(player.name), growth.level])
	for event in events:
		if event.battler != player:
			continue
		match event.type:
			BattleEvent.Type.SKILL_POINTS_EARNED:
				lines.append(tr("%d more skill points") % event.amount)
			BattleEvent.Type.CLASS_LEVELED_UP:
				titles.append(tr("%s: %s level %d!") % [tr(player.name), tr(event.player_class.name), event.amount])
				for skill in event.skills:
					lines.append(tr("Learned %s") % tr(skill.display_name))
	if titles.is_empty():
		return
	results.hide()
	banner.hide()
	news_face.texture = player.face
	news_title.text = "\n".join(titles)
	stats_view.visible = has_level
	if has_level:
		stats_view.show_values(growth.old_stats, growth.stats)
	learned.text = "\n".join(lines)
	learned.visible = not lines.is_empty()
	appear(news)
	Audio.play_jingle(Audio.sounds.level_up)
	await wait_for_player()

func wait_for_player() -> void:
	is_waiting = true
	if auto_time > 0.0:
		get_tree().create_timer(auto_time).timeout.connect(go_on, CONNECT_ONE_SHOT)
	await continued

func go_on() -> void:
	if is_waiting:
		is_waiting = false
		continued.emit()

func _input(event: InputEvent) -> void:
	if not is_waiting or UI.is_locked:
		return
	if event.is_action_pressed("action") or event.is_action_pressed("ui_accept") \
			or event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		go_on()
