## A turn in [BattleTurnList].
class_name BattleTurnRow extends PanelContainer

const NEXT_COLOR := Color(1.0, 0.86, 0.45)

@onready var face: BattleFace = %Face
@onready var name_label: Label = %Name

var battler: Battler

func show_turn(_battler: Battler, is_target: bool, is_next: bool) -> void:
	battler = _battler
	face.show_battler(battler)
	name_label.text = battler.name
	name_label.modulate = NEXT_COLOR if is_next else Color.WHITE
	theme_type_variation = &"MarkedPanel" if is_target else &"RowPanel"
