class_name BattleFace extends TextureRect

@onready var animation_player = $AnimationPlayer

var shaders = {
	"flash": preload("uid://c5ntiylsybtxo"),
	"damage": preload("uid://clyi8d64f0spx"),
}

func _ready() -> void:
	material = material.duplicate()
	material.set_shader_parameter("flash_percentage", 0.0)

func play_target_flash(battler_flash: BattlerFlash) -> void:
	if not battler_flash or not battler_flash.animation: return
	material.set_shader_parameter("flash_color", battler_flash.color)
	var lib_name := &""
	if not animation_player.has_animation_library(lib_name):
		animation_player.add_animation_library(lib_name, AnimationLibrary.new())
	var lib: AnimationLibrary = animation_player.get_animation_library(lib_name)
	var anim_name := &"_flash"
	if lib.has_animation(anim_name):
		lib.remove_animation(anim_name)
	lib.add_animation(anim_name, battler_flash.animation)
	animation_player.play(anim_name)

func play_damage() -> void:
	animation_player.stop()
	material.shader = shaders["damage"]
	material.set_shader_parameter("flash_color", Color.RED)
	animation_player.play("biblioteca/damage")
	await animation_player.animation_finished
