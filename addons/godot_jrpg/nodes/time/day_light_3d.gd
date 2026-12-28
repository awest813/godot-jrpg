## Changes the sun, the sky and the fog of a scene with the time of the day. A [Map3D] and a [BattleStage3D] with a
## [DayLook] make their own.
class_name DayLight3D extends Node

const SKY_SHADER: Shader = preload("res://addons/godot_jrpg/resources/shaders/ps2/day_sky.gdshader")
## In hours. Less than this isn't seen.
const STEP := 0.02

var look: DayLook
var scene: Node
var sun: DirectionalLight3D
var environment: Environment
var sky_material: ShaderMaterial
var sun_color: Color
var ambient_color: Color
var fog_color: Color
var background_energy: float
## The time of the light that is seen now.
var shown_time: float = -1.0

func _init(_look: DayLook, _scene: Node) -> void:
	look = _look
	scene = _scene
	name = "DayLight"

func _ready() -> void:
	var suns := scene.find_children("*", "DirectionalLight3D", true, false)
	if suns:
		sun = suns[0]
		sun_color = sun.light_color
	var worlds := scene.find_children("*", "WorldEnvironment", true, false)
	if worlds and worlds[0].environment:
		# The file is used by other scenes.
		environment = worlds[0].environment.duplicate()
		worlds[0].environment = environment
		ambient_color = environment.ambient_light_color
		fog_color = environment.fog_light_color
		background_energy = environment.background_energy_multiplier
		take_sky()
	apply()

func _process(_delta: float) -> void:
	if absf(GameManager.clock.time - shown_time) > STEP:
		apply()

## A map comes back after a battle, which had its own light.
func _enter_tree() -> void:
	shown_time = -1.0

func _exit_tree() -> void:
	set_glow(0.0)

## Only a sky made of a picture can have another colour. The others only get darker.
func take_sky() -> void:
	var material := environment.sky.sky_material as PanoramaSkyMaterial if environment.sky else null
	if material == null:
		return
	sky_material = ShaderMaterial.new()
	sky_material.shader = SKY_SHADER
	sky_material.set_shader_parameter(&"panorama", material.panorama)
	sky_material.set_shader_parameter(&"energy", material.energy_multiplier)
	environment.sky = environment.sky.duplicate()
	environment.sky.sky_material = sky_material

func apply() -> void:
	shown_time = GameManager.clock.time
	var at := shown_time / 24.0
	var lamps: float = GameManager.clock.get_lamp_light()
	if sun and look.sun:
		sun.light_color = sun_color * look.sun.sample(at)
	if environment:
		if look.ambient:
			environment.ambient_light_color = ambient_color * look.ambient.sample(at)
		if look.sky:
			var tint := look.sky.sample(at)
			environment.fog_light_color = fog_color * tint
			if sky_material:
				sky_material.set_shader_parameter(&"tint", tint)
				sky_material.set_shader_parameter(&"stars", look.stars * clampf(1.0 - tint.get_luminance() * 4.0, 0.0, 1.0))
			else:
				environment.background_energy_multiplier = background_energy * tint.get_luminance()
	set_glow(lamps * look.glow_energy)

func set_glow(energy: float) -> void:
	for material in look.glowing:
		if material:
			material.set_shader_parameter(&"glow_energy", energy)
