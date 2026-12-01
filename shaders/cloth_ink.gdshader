// Type set into painted cloth (ClothType): a letter drawn with this is brushed ink, not
// flat type. The ink is a worn soot brown laid thin enough for the cloth under it to show
// through, dragged into long streaks where a flat brush ran dry and missing in specks
// where the weave took none. Each letter is drawn in a colour whose red is its own seed,
// so no two letters wear alike; the draw's own alpha still fades it.
shader_type canvas_item;

// The ink, and in its alpha how much of it lies on the cloth at the most.
uniform vec4 ink : source_color = vec4(0.165, 0.102, 0.071, 0.9);
// How dry the brush ran, from none to all.
uniform float dry : hint_range(0.0, 1.0) = 0.3;

varying vec2 at;
varying float shown;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float cloud(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float low = mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x);
	float high = mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x);
	return mix(low, high, f.y);
}

void vertex() {
	at = VERTEX + vec2(COLOR.r * 977.0, COLOR.r * 613.0);
	shown = COLOR.a;
}

void fragment() {
	float held = texture(TEXTURE, UV).a;
	float streak = cloud(at * vec2(0.05, 0.42));
	float speck = cloud(at * 0.8);
	float thin = mix(1.0, smoothstep(0.18, 0.62, streak), dry);
	thin *= 1.0 - dry * 0.6 * step(0.78, speck);
	COLOR = vec4(ink.rgb, held * thin * ink.a * shown);
}
