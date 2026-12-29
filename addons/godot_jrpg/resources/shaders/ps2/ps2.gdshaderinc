// The shared surface of the 3D look: a small texture, vertex colours and lighting per vertex.
//
// Vertex colours hold baked shading, so an environment needs no lightmap. Meshes without vertex
// colours are drawn as if they were white. The fog comes from the Environment, so it also affects
// particles and materials that don't use this shader.
//
// Define PS2_CUTOUT for grass, hair and fences: pixels below alpha_cutoff are not drawn.
// Define PS2_BLEND for ground: the alpha of the vertex colour mixes in blend_texture.

render_mode
#if defined(PS2_CUTOUT)
	cull_disabled,
#endif
	vertex_lighting, specular_disabled;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec4 albedo_color : source_color = vec4(1.0);
// Repeats the textures. For the simple meshes of Godot, whose UV always goes from 0 to 1.
uniform vec2 uv_scale = vec2(1.0);
// In metres. More than 0 places the texture on the world and not on the mesh, seen from above, so the
// pieces of a ground continue each other.
uniform float world_size : hint_range(0.0, 32.0, 0.1) = 0.0;

#if defined(PS2_CUTOUT)
uniform float alpha_cutoff : hint_range(0.0, 1.0, 0.01) = 0.5;
#endif

#if defined(PS2_BLEND)
uniform sampler2D blend_texture : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
#endif

group_uniforms shine;
// A picture of the surroundings. It is placed by the direction that the surface faces on screen,
// which looks like a reflection and costs one texture read.
uniform sampler2D shine_texture : source_color, filter_linear_mipmap, repeat_disable, hint_default_black;
uniform float shine : hint_range(0.0, 2.0, 0.01) = 0.0;

group_uniforms glow;
uniform vec3 glow_color : source_color = vec3(0.0);
uniform float glow_energy : hint_range(0.0, 8.0, 0.01) = 1.0;
// With 1, only the bright parts of the texture glow, like the glass of a window.
uniform float glow_by_texture : hint_range(0.0, 1.0, 0.01) = 0.0;

group_uniforms;
// CharacterVisual3D sets these two on its own copy of the material. The alpha of the tint is how much it covers.
uniform vec4 tint : source_color = vec4(0.0);
// How much of the surface is drawn. The rest is left out in a pattern, which needs no transparency.
uniform float fade : hint_range(0.0, 1.0, 0.01) = 1.0;

varying vec2 shine_uv;

const float PATTERN[16] = float[](0.5, 8.5, 2.5, 10.5, 12.5, 4.5, 14.5, 6.5, 3.5, 11.5, 1.5, 9.5, 15.5, 7.5, 13.5, 5.5);

void vertex() {
	UV = world_size > 0.0 ? (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz / world_size : UV * uv_scale;
	vec3 view_normal = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
	shine_uv = vec2(view_normal.x, -view_normal.y) * 0.49 + 0.5;
}

void fragment() {
	if (fade < 1.0) {
		ivec2 cell = ivec2(FRAGCOORD.xy) % 4;
		if (fade * 16.0 <= PATTERN[cell.y * 4 + cell.x]) {
			discard;
		}
	}
	vec4 texel = texture(albedo_texture, UV) * albedo_color;
#if defined(PS2_BLEND)
	texel = mix(texel, texture(blend_texture, UV), COLOR.a);
#endif
	ALBEDO = texel.rgb * COLOR.rgb;
	EMISSION = texture(shine_texture, shine_uv).rgb * shine * COLOR.rgb + glow_color * glow_energy * mix(vec3(1.0), texel.rgb * texel.rgb, glow_by_texture);
	ALBEDO = mix(ALBEDO, vec3(0.0), tint.a);
	EMISSION = mix(EMISSION, tint.rgb, tint.a);
	ROUGHNESS = 1.0;
#if defined(PS2_CUTOUT)
	ALPHA = texel.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cutoff;
#endif
}
