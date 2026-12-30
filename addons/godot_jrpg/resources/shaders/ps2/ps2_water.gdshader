shader_type spatial;
// The water of a Ground3D. The UV of its mesh has the depth in metres, so the shore needs no depth texture, and it looks
// the same on every graphics preset.
render_mode vertex_lighting, specular_disabled;

// Light lines on black, that repeat.
uniform sampler2D ripple_texture : filter_linear_mipmap, repeat_enable, hint_default_black;
// The alpha is how much of the ground it hides.
uniform vec4 shallow_color : source_color = vec4(0.3, 0.62, 0.62, 0.45);
uniform vec4 deep_color : source_color = vec4(0.07, 0.27, 0.42, 0.94);
// In metres.
uniform float deep_at : hint_range(0.1, 10.0, 0.1) = 1.4;
// What is seen in the water from far away.
uniform vec3 sky_color : source_color = vec3(0.72, 0.8, 0.82);
uniform float reflection : hint_range(0.0, 1.0, 0.01) = 0.55;
uniform vec3 foam_color : source_color = vec3(0.93, 0.97, 0.95);
// Foam where the water is less deep than this, in metres. 0 is none.
uniform float foam_depth : hint_range(0.0, 0.5, 0.01) = 0.1;
uniform float ripples : hint_range(0.0, 1.0, 0.01) = 0.35;
// Where it flows to, in metres per second, seen from above.
uniform vec2 flow = vec2(0.12, 0.2);
// How big the texture is, in metres.
uniform float world_size : hint_range(0.5, 32.0, 0.1) = 5.0;

varying vec2 place;
varying float mirror;

void vertex() {
	vec3 point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	place = point.xz;
	mirror = pow(1.0 - clamp(normalize(CAMERA_POSITION_WORLD - point).y, 0.0, 1.0), 3.0);
}

void fragment() {
	float depth = UV.x;
	vec2 way = flow * TIME;
	float one = texture(ripple_texture, (place - way) / world_size).r;
	float two = texture(ripple_texture, (place.yx * 0.83 + way.yx * 0.6) / world_size + 0.37).r;
	float lines = one * two;
	vec4 color = mix(shallow_color, deep_color, smoothstep(0.0, deep_at, depth));
	color.rgb = mix(color.rgb, sky_color, mirror * reflection);
	color.rgb += sky_color * lines * ripples;
	// It comes and goes, not everywhere at once.
	float reach = foam_depth * (1.0 + 0.45 * sin(TIME * 1.3 + (place.x + place.y) * 0.35) + (one - 0.4) * 0.9);
	float foam = foam_depth > 0.0 ? 1.0 - smoothstep(reach * 0.75, reach, depth) : 0.0;
	ALBEDO = mix(color.rgb, foam_color, foam);
	ALPHA = clamp(mix(color.a + mirror * reflection * 0.5 + lines * ripples, 0.85, foam), 0.0, 1.0);
	ROUGHNESS = 1.0;
}
