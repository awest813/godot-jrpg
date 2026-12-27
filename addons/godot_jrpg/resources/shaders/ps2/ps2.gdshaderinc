// The shared surface of the 3D look: a small texture, vertex colours and lighting per vertex.
//
// Vertex colours hold baked shading, so an environment needs no lightmap. Meshes without vertex
// colours are drawn as if they were white. The fog comes from the Environment, so it also affects
// particles and materials that don't use this shader.
//
// Define PS2_CUTOUT for grass, hair and fences: pixels below alpha_cutoff are not drawn.

render_mode
#if defined(PS2_CUTOUT)
	cull_disabled,
#endif
	vertex_lighting, specular_disabled;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec4 albedo_color : source_color = vec4(1.0);

#if defined(PS2_CUTOUT)
uniform float alpha_cutoff : hint_range(0.0, 1.0, 0.01) = 0.5;
#endif

group_uniforms shine;
// A picture of the surroundings. It is placed by the direction that the surface faces on screen,
// which looks like a reflection and costs one texture read.
uniform sampler2D shine_texture : source_color, filter_linear_mipmap, repeat_disable, hint_default_black;
uniform float shine : hint_range(0.0, 2.0, 0.01) = 0.0;

group_uniforms glow;
uniform vec3 glow_color : source_color = vec3(0.0);
uniform float glow_energy : hint_range(0.0, 8.0, 0.01) = 1.0;

varying vec2 shine_uv;

void vertex() {
	vec3 view_normal = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
	shine_uv = vec2(view_normal.x, -view_normal.y) * 0.49 + 0.5;
}

void fragment() {
	vec4 texel = texture(albedo_texture, UV) * albedo_color;
	ALBEDO = texel.rgb * COLOR.rgb;
	EMISSION = texture(shine_texture, shine_uv).rgb * shine * COLOR.rgb + glow_color * glow_energy;
	ROUGHNESS = 1.0;
#if defined(PS2_CUTOUT)
	ALPHA = texel.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cutoff;
#endif
}
