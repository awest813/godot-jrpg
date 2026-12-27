shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;

uniform float strength : hint_range(0.0, 1.0) = 0.6;

void fragment() {
	float edge = clamp(1.0 - length(UV - 0.5) * 2.0, 0.0, 1.0);
	ALBEDO = vec3(0.0);
	ALPHA = smoothstep(0.0, 0.55, edge) * strength;
}
