## A row of [BattleVictory]: how the XP of a member grows.
class_name VictoryMember extends HBoxContainer

## In seconds, for a whole level.
const FILL_TIME := 0.7

@onready var face: TextureRect = %Face
@onready var name_label: Label = %Name
@onready var level_label: Label = %Level
@onready var xp_label: Label = %XPLabel
@onready var news_label: Label = %News
@onready var xp_bar: ProgressBar = %XPBar

var growth: BattleGrowth
var tween: Tween

func setup(_growth: BattleGrowth) -> void:
	growth = _growth
	face.texture = growth.player.face
	name_label.text = tr(growth.player.name)
	xp_label.text = tr("+%d XP") % growth.xp
	show_level(growth.old_level)
	xp_bar.value = growth.old_progress

func show_level(level: int) -> void:
	level_label.text = "%s %d" % [tr("Lv."), level]
	news_label.visible = level > growth.old_level

## The bar goes around once for each level.
func fill() -> void:
	tween = create_tween()
	var from := growth.old_progress
	for level in range(growth.old_level, growth.level):
		tween.tween_property(xp_bar, "value", 1.0, FILL_TIME * (1.0 - from))
		tween.tween_callback(reach.bind(level + 1))
		tween.tween_property(xp_bar, "value", 0.0, 0.0)
		from = 0.0
	tween.tween_property(xp_bar, "value", growth.progress, FILL_TIME * (growth.progress - from))

func is_filling() -> bool:
	return tween != null and tween.is_running()

## Shows the end at once.
func finish() -> void:
	if tween:
		tween.kill()
	show_level(growth.level)
	xp_bar.value = growth.progress

func reach(level: int) -> void:
	show_level(level)
	Audio.play_sfx(Audio.sounds.boost)
