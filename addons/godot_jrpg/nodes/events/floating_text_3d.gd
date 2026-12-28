## A short text over something of the map, which always looks at the camera.
class_name FloatingText3D extends Label3D

func _init() -> void:
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	no_depth_test = true
	pixel_size = 0.006
	font_size = 42
	outline_size = 12
	vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	width = 520.0
	# Above the shadows and the effects.
	render_priority = 10
	outline_render_priority = 9
	hide()
