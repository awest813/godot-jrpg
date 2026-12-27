class_name BattleEnemyUI extends BattleBattlerUI

@onready var animation_player: AnimationPlayer = $AnimationPlayer

var shaders = {
	"flash": preload("uid://c5ntiylsybtxo"),
	"damage": preload("uid://clyi8d64f0spx"),
}

func _ready() -> void:
	focus_mode = FOCUS_NONE
	material = material.duplicate()
	material.set_shader_parameter("flash_percentage", 0.0)

func setup(enemy: Enemy, enemy_settings: EnemySettings) -> void:
	size = enemy_settings.size
	position = enemy_settings.position
	set("texture_normal", enemy.sprite)

func set_highlighted(value: bool) -> void:
	if value == is_highlighted:
		return
	is_highlighted = value
	if value:
		animation_player.play("flash")
	else:
		animation_player.play("RESET")

func get_hit_position() -> Vector2:
	return get_global_rect().get_center()

func play_damage() -> void:
	animation_player.stop()
	material.shader = shaders["damage"]
	material.set_shader_parameter("flash_color", Color.RED)
	animation_player.play("damage")
	await animation_player.animation_finished
	material.shader = shaders["flash"]
	material.set_shader_parameter("flash_color", Color.WHITE)

func play_target_flash(battler_flash: BattlerFlash) -> void:
	if not battler_flash or not battler_flash.animation: return
	material.set_shader_parameter("flash_color", battler_flash.color)
	var lib := animation_player.get_animation_library(&"")
	var anim_name := &"_flash"
	if lib.has_animation(anim_name):
		lib.remove_animation(anim_name)
	lib.add_animation(anim_name, battler_flash.animation)
	animation_player.play(anim_name)

func die() -> void:
	disabled = true
	animation_player.stop()
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 1.0).set_trans(Tween.TRANS_SINE)
	await tween.finished
	hide()
