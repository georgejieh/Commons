// The one full-screen pass: pulls colors toward aged poster ink, adds still print grain
// and a slight ink misregistration, and darkens the edges.
// dread (0 to 1) desaturates, closes the vignette and strengthens the grain, so the
// board decays as the meters rise. It never moves or hides anything the player reads,
// and the papers the player reads keep their light (reading).
shader_type canvas_item;

uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float grain : hint_range(0.0, 0.3) = 0.035;
uniform float misregistration : hint_range(0.0, 4.0) = 1.2;
uniform float vignette : hint_range(0.0, 1.5) = 0.55;
uniform float warmth : hint_range(0.0, 1.0) = 0.25;
uniform float flicker : hint_range(0.0, 0.1) = 0.0;
uniform float dread : hint_range(0.0, 1.0) = 0.0;
uniform vec3 paper_tint : source_color = vec3(0.94, 0.87, 0.72);
// The papers whose words the player must read (ReadingLight), in screen UV as (left,
// top, right, bottom): the dark reaches them no lower than reading_light, and the grain
// and misregistration no further than at a clean board, so their words keep their contrast.
uniform vec4 reading[16];
uniform int reading_count = 0;
uniform float reading_light = 0.6;
uniform float reading_grain = 0.035;
uniform float reading_misregistration = 1.2;
uniform float reading_feather = 0.006;

float hash(vec2 point) {
	return fract(sin(dot(point, vec2(12.9898, 78.233))) * 43758.5453);
}

// 1 inside a reading paper, falling to 0 over the feather outside it.
float on_reading(vec2 uv) {
	float inside = 0.0;
	for (int index = 0; index < reading_count; index++) {
		vec4 paper = reading[index];
		vec2 low = smoothstep(paper.xy - reading_feather, paper.xy, uv);
		vec2 high = 1.0 - smoothstep(paper.zw, paper.zw + reading_feather, uv);
		inside = max(inside, low.x * low.y * high.x * high.y);
	}
	return inside;
}

void fragment() {
	float kept = on_reading(SCREEN_UV);
	float shift = mix(misregistration, min(misregistration, reading_misregistration), kept);
	vec2 pixel = SCREEN_PIXEL_SIZE * shift;
	vec3 color;
	color.r = texture(screen, SCREEN_UV + vec2(pixel.x, 0.0)).r;
	color.g = texture(screen, SCREEN_UV).g;
	color.b = texture(screen, SCREEN_UV - vec2(0.0, pixel.y)).b;
	float luma = dot(color, vec3(0.299, 0.587, 0.114));
	color = mix(color, color * paper_tint * 1.08, warmth);
	color = mix(color, vec3(luma) * vec3(0.92, 0.9, 0.86), dread * 0.7);
	// Still grain, fixed to the screen like paper fibre; it never moves.
	float noise = hash(floor(FRAGCOORD.xy / 2.0)) - 0.5;
	float grains = grain + dread * 0.08;
	color += noise * mix(grains, min(grains, reading_grain), kept);
	vec2 centered = SCREEN_UV - vec2(0.5);
	float edge = smoothstep(0.85 - dread * 0.3, 0.2, length(centered * vec2(1.0, 0.8)));
	float lit = mix(1.0, edge, vignette + dread * 0.4);
	color *= mix(lit, max(lit, reading_light), kept);
	color *= 1.0 - flicker * (0.5 + 0.5 * sin(TIME * 23.0) * sin(TIME * 7.0));
	COLOR = vec4(color, 1.0);
}
