// The styles of BattleTransition that bend the picture of the map.
shader_type canvas_item;
render_mode unshaded;

// SWIRL = 1, RUSH = 2, PATTERN = 5, like BattleTransition.Style. Anything else is a fade.
uniform int style = 0;
// 0 to 1 covers the map, and 1 to 2 uncovers the battle.
uniform float progress = 0.0;
uniform vec4 color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform sampler2D pattern : hint_default_white, repeat_disable;
uniform float aspect = 1.8;

const int SAMPLES = 10;

void fragment() {
	vec2 way = UV - vec2(0.5);
	vec2 round_way = way * vec2(aspect, 1.0);
	float far = length(round_way);
	float edge = length(vec2(aspect, 1.0) * 0.5);
	float cover = clamp(progress, 0.0, 1.0);
	float reveal = clamp(progress - 1.0, 0.0, 1.0);
	vec4 picture = texture(TEXTURE, UV);
	float amount = cover;

	if (style == 1) {
		float turn = cover * cover * 9.0 * (1.0 - smoothstep(0.0, edge * 1.1, far));
		float s = sin(turn);
		float c = cos(turn);
		vec2 bent = mat2(vec2(c, s), vec2(-s, c)) * round_way * mix(1.0, 0.55, cover * cover);
		picture = texture(TEXTURE, clamp(bent / vec2(aspect, 1.0) + vec2(0.5), 0.0, 1.0));
		// It gets dark from the edges to the middle.
		float radius = edge * 1.4 * (1.0 - cover * cover);
		amount = smoothstep(radius - 0.3, radius, far);
	} else if (style == 2) {
		vec3 sum = vec3(0.0);
		for (int i = 0; i < SAMPLES; i++) {
			float part = float(i) / float(SAMPLES);
			sum += texture(TEXTURE, vec2(0.5) + way * (1.0 - cover * cover * (0.35 + 0.5 * part))).rgb;
		}
		picture.rgb = sum / float(SAMPLES);
		amount = smoothstep(0.45, 1.0, cover + (1.0 - far / edge) * 0.25 * cover);
	} else if (style == 5) {
		float place = 1.0 - texture(pattern, UV).r;
		amount = smoothstep(place, place + 0.15, cover * 1.15);
	}

	vec4 seen = vec4(mix(picture.rgb, color.rgb, amount), 1.0);
	if (reveal > 0.0) {
		seen = vec4(color.rgb, 1.0 - reveal);
		if (style == 1) {
			seen.a = smoothstep(reveal * edge * 1.25 - 0.12, reveal * edge * 1.25, far);
		} else if (style == 5) {
			float place = 1.0 - texture(pattern, UV).r;
			seen.a = 1.0 - smoothstep(place, place + 0.15, reveal * 1.15);
		}
	}
	COLOR = seen;
}
