// The round picture of the corner map.
shader_type canvas_item;

uniform sampler2D picture : source_color, repeat_disable, filter_linear;
uniform bool has_picture = false;
// The player, from 0 to 1 in the picture.
uniform vec2 middle = vec2(0.5);
// How much of the picture goes from the middle to the border.
uniform vec2 reach = vec2(0.1);
uniform float turn = 0.0;
uniform vec4 paper : source_color = vec4(0.8, 0.73, 0.56, 1.0);
uniform vec4 border : source_color = vec4(0.16, 0.1, 0.06, 1.0);
// How much of the paper is seen through the colours.
uniform float old = 0.0;
uniform float light = 1.0;
// The width of the border, from 0 to 1.
uniform float width = 0.05;

void fragment() {
	vec2 point = (UV - 0.5) * 2.0;
	float far = length(point);
	vec2 way = vec2(point.x * cos(turn) + point.y * sin(turn), point.y * cos(turn) - point.x * sin(turn));
	vec2 place = middle + way * reach;
	vec4 seen = has_picture ? texture(picture, place) : paper;
	float inside = step(0.0, min(min(place.x, 1.0 - place.x), min(place.y, 1.0 - place.y))) * seen.a;
	vec3 color = mix(paper.rgb, mix(min(seen.rgb * light, vec3(1.0)), paper.rgb, old), inside);
	float soft = fwidth(far) * 1.5;
	color *= 1.0 - 0.35 * smoothstep(0.75, 1.0, far);
	color = mix(color, border.rgb, smoothstep(1.0 - width - soft, 1.0 - width, far));
	COLOR = vec4(color, COLOR.a * (1.0 - smoothstep(1.0 - soft, 1.0, far)));
}
