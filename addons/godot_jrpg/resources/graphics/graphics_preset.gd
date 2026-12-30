## How much the 3D graphics may cost. [GraphicsQuality] applies it to a scene.
class_name GraphicsPreset extends Resource

@export var display_name: String
## The lines of the 3D image, before it is enlarged to the window. The UI always uses the size of
## the window. 0 uses the lines of the window. PS2 games used 448.
@export_range(0, 2160) var internal_height: int = 448
@export var antialiasing: Viewport.MSAA = Viewport.MSAA_DISABLED
## Real shadows from the sun or the moon. Other lights cast none: with lighting per vertex, the Mobile
## and Forward+ renderers don't draw their shadows.
@export var sun_shadows: bool = false
@export var bloom: bool = false
## How many of the particles are drawn.
@export_range(0.0, 1.0, 0.05) var particles: float = 1.0
## How far the small things on the ground are seen, like the grass. See [PieceBatches].
@export_range(0.2, 2.0, 0.05) var detail_distance: float = 1.0

## The scale of the 3D image in a window with [param window_height] lines. It never goes over 1.
func get_scale(window_height: int) -> float:
	if internal_height <= 0 or window_height <= 0:
		return 1.0
	return clampf(float(internal_height) / window_height, 0.1, 1.0)
