// The picture of a sky, coloured by the time of the day, with stars. DayLight3D uses it.
shader_type sky;

uniform sampler2D panorama : source_color, filter_linear, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float energy = 1.0;
uniform float stars : hint_range(0.0, 1.0) = 0.0;

float random(vec3 cell) {
	return fract(sin(dot(cell, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

void sky() {
	COLOR = texture(panorama, SKY_COORDS).rgb * tint * energy;
	if (stars > 0.0 && EYEDIR.y > 0.0) {
		vec3 place = EYEDIR * 60.0;
		vec3 cell = floor(place);
		float chance = random(cell);
		float near = 1.0 - smoothstep(0.05, 0.3, length(fract(place) - 0.5));
		COLOR += vec3(0.8, 0.88, 1.0) * near * step(0.975, chance) * fract(chance * 400.0) * smoothstep(0.02, 0.35, EYEDIR.y) * stars;
	}
}
