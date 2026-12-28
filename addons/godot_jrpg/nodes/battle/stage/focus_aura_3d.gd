## The light around a battler who gathers strength. Each level is higher and brighter.
class_name FocusAura3D extends MeshInstance3D

const SHADER: Shader = preload("res://addons/godot_jrpg/resources/shaders/ps2/aura.gdshader")
const COLORS: Array[Color] = [Color(0.45, 0.7, 1.0), Color(1.0, 0.75, 0.25), Color(1.0, 0.35, 0.2)]
const TIME := 0.35

var level: int = 0
var body_height: float
var tween: Tween

func _init(radius: float, height: float) -> void:
	body_height = height
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius * 1.9
	cylinder.bottom_radius = radius * 1.35
	cylinder.height = 1.0
	cylinder.radial_segments = 20
	cylinder.rings = 0
	cylinder.cap_top = false
	cylinder.cap_bottom = false
	mesh = cylinder
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	material_override = ShaderMaterial.new()
	material_override.shader = SHADER
	set_amount(0.0)

func show_level(value: int) -> void:
	if value == level:
		return
	level = value
	if tween:
		tween.kill()
	tween = create_tween()
	if level > 0:
		material_override.set_shader_parameter(&"color", COLORS[mini(level, COLORS.size()) - 1])
		tween.tween_method(set_amount, 0.0, 0.7 + 0.15 * level, TIME)
	else:
		tween.tween_method(set_amount, scale.y / (body_height * 1.3), 0.0, TIME)

func set_amount(amount: float) -> void:
	visible = amount > 0.01
	scale.y = maxf(body_height * 1.3 * amount, 0.01)
	position.y = scale.y / 2.0
	material_override.set_shader_parameter(&"strength", minf(amount, 1.0) * 0.8)
