shader_type spatial;
// Light that rises around someone. It goes on an open cylinder.
render_mode unshaded, shadows_disabled, depth_draw_never, cull_disabled, blend_add;

uniform vec4 color : source_color = vec4(1.0, 0.8, 0.3, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.5;

void fragment() {
	float angle = UV.x * TAU;
	float rise = 1.0 - UV.y;
	// The numbers before the angle must be whole, or the seam shows.
	float flames = 0.5 + 0.25 * sin(angle * 7.0 + TIME * 2.0) + 0.25 * sin(angle * 12.0 - TIME * 3.0);
	float streaks = 0.6 + 0.4 * sin(angle * 9.0 + sin(rise * 5.0 - TIME * 7.0) * 1.5);
	float height = 0.45 + 0.55 * flames;
	ALBEDO = color.rgb * 2.2;
	ALPHA = pow(clamp(1.0 - rise / height, 0.0, 1.0), 0.9) * smoothstep(0.0, 0.08, rise) * streaks * strength;
}
