## A small bubble over the head of a character: what they feel, or what is wrong with them. It pops up, floats and
## leaves alone after [member time_left], or with [method leave].
##
## The pictures are in [constant FOLDER], and the name of each file is the name of the emote.
class_name Emote3D extends Sprite3D

const FOLDER := "res://addons/godot_jrpg/resources/dialogue/emotes/"
const NAMES: Array[StringName] = [&"surprise", &"question", &"silence", &"anger", &"love", &"song", &"worry", &"idea", &"sleep"]
## How big the picture is, in metres.
const SIZE := 0.62
const POP_TIME := 0.22
const LEAVE_TIME := 0.15
## How long one of a dialogue stays, in seconds.
const TIME := 3.0

## In seconds. 0 stays until [method leave].
var time_left: float = 0.0
var time: float = 0.0
## Where its point is, over the feet of the character.
var base: float

func _init(picture: Texture2D, height: float, seconds: float = 0.0) -> void:
	texture = picture
	time_left = seconds
	pixel_size = SIZE / picture.get_width()
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	shaded = false
	no_depth_test = true
	# Above the shadows and the effects.
	render_priority = 10
	offset.y = picture.get_height() / 2.0
	base = height + 0.08
	position.y = base

## The picture of an emote, or null if there is none with that name.
static func find_picture(emote: StringName) -> Texture2D:
	var path := "%s%s.png" % [FOLDER, emote]
	return load(path) if emote and ResourceLoader.exists(path) else null

## Shows an emote over [param visual], in the place of the last one. Returns null if there is none with that name.
static func show_on(visual: CharacterVisual3D, emote: StringName, seconds: float = TIME) -> Emote3D:
	for child in visual.get_children():
		if child is Emote3D:
			child.queue_free()
	var picture := find_picture(emote)
	if picture == null:
		return null
	var shown := Emote3D.new(picture, visual.height, seconds)
	visual.add_child(shown)
	return shown

func _ready() -> void:
	scale = Vector3.ONE * 0.05
	create_tween().tween_property(self, "scale", Vector3.ONE, POP_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _process(delta: float) -> void:
	time += delta
	position.y = base + sin(time * 3.0) * 0.03
	if time_left > 0.0 and time >= time_left:
		time_left = 0.0
		leave()

func leave() -> void:
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector3.ONE * 0.05, LEAVE_TIME)
	tween.tween_callback(queue_free)
