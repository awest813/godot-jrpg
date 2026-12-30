## The faces and the name of what several members of the party do together. It crosses the screen while they prepare,
## and then it goes away. See [TeamSkill].
class_name TeamBanner extends Control

const SLIDE_TIME := 0.22
const FACE_SIZE := 112.0
## How far the faces and the name come from, in pixels.
const WAY := 420.0

@export var face_scene: PackedScene

@onready var band: Control = %Band
@onready var row: HBoxContainer = %Row
@onready var faces: HBoxContainer = %Faces
@onready var title: Label = %Title

func play(members: Array[Battler], text: String, seconds: float) -> void:
	title.text = text
	for member in members:
		var face := face_scene.instantiate() as BattleFace
		face.custom_minimum_size = Vector2(FACE_SIZE, FACE_SIZE)
		faces.add_child(face)
		face.show_battler(member)
	var rest := row.position.x
	band.scale.y = 0.0
	row.position.x = rest - WAY
	row.modulate.a = 0.0
	var tween := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(band, "scale:y", 1.0, SLIDE_TIME)
	tween.parallel().tween_property(row, "position:x", rest, SLIDE_TIME * 1.6)
	tween.parallel().tween_property(row, "modulate:a", 1.0, SLIDE_TIME)
	# It never stops completely.
	tween.tween_property(row, "position:x", rest + 24.0, maxf(seconds - SLIDE_TIME * 2.6, 0.1)).set_trans(Tween.TRANS_LINEAR)
	tween.tween_property(self, "modulate:a", 0.0, SLIDE_TIME)
	tween.tween_callback(queue_free)
