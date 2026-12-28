## How the light of a place changes during the day. [DayLight3D] multiplies the lights of the scene by these
## colours, so white leaves them as they were made. In each [Gradient], 0 is midnight and 0.5 is noon.
class_name DayLook extends Resource

## For the sun, which is also the moon.
@export var sun: Gradient
## For the light that comes from everywhere.
@export var ambient: Gradient
## For the sky and the fog.
@export var sky: Gradient
## How many stars there are at night.
@export_range(0.0, 1.0, 0.01) var stars: float = 1.0
## Materials with a [code]glow_color[/code] that shine while the lamps do, like windows.
@export var glowing: Array[ShaderMaterial] = []
@export_range(0.0, 8.0, 0.1) var glow_energy: float = 1.0
