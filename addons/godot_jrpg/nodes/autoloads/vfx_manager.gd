## Effects that cover the whole screen, and the effects of battles.
extends Node

@onready var screen_flash_rect: ColorRect = %ScreenFlashRect
@onready var screen_flash_player: AnimationPlayer = %ScreenFlashPlayer

@export var vfx_bank_battle: VFXBank

func _ready() -> void:
	call_deferred("_move_to_front")

func _move_to_front() -> void:
	var parent := get_parent()
	if parent:
		parent.move_child(self, parent.get_child_count() - 1)

func play_screen_flash(flash: FlashEffect) -> void:
	if not flash or not flash.animation: return
	screen_flash_rect.color = flash.color
	var lib_name := &""
	if not screen_flash_player.has_animation_library(lib_name):
		screen_flash_player.add_animation_library(lib_name, AnimationLibrary.new())
	var lib := screen_flash_player.get_animation_library(lib_name)
	var anim_name := &"_flash"
	if lib.has_animation(anim_name):
		lib.remove_animation(anim_name)
	lib.add_animation(anim_name, flash.animation)
	screen_flash_player.play(anim_name)
