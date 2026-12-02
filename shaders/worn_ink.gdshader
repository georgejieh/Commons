// Ink that has worn: whatever is drawn with it, type above all, loses a little of its ink
// in small drop-outs and has its edge shoved about, by a grain that lies still on the
// page, so the same picture is drawn every frame. WornInk sets how much from the
// corruption stage. only_under leaves alone whatever is drawn lighter than it, so a board
// keeps its wood and only its ink wears.
shader_type canvas_item;

// The grain: a tile of noise, laid over the page at cell pixels of a 1920-wide page to
// each of its texels.
uniform sampler2D grain : repeat_enable, filter_linear;
uniform float grain_size = 256.0;
uniform float cell = 1.0;
// Grain under this is a drop-out, and thin is how much ink is left in one.
uniform float drop = 0.2;
uniform float thin = 0.3;
// How far an edge is shoved, in pixels of a 1920-wide page, so smaller type in a smaller
// window is shoved less and wears as the same picture.
uniform float rough = 0.5;
// Only what is drawn in a colour whose lightest channel is under this wears.
uniform float only_under = 2.0;

varying vec4 ink;

void vertex() {
	ink = COLOR;
}

void fragment() {
	float tall = 1920.0 * SCREEN_PIXEL_SIZE.x / SCREEN_PIXEL_SIZE.y;
	vec2 at = SCREEN_UV * vec2(1920.0, tall) / (cell * grain_size);
	float here = texture(grain, at).r;
	vec2 shove = vec2(
		texture(grain, at + vec2(0.37, 0.61)).r, texture(grain, at.yx + vec2(0.13, 0.79)).r
	);
	float page = 1.0 / (1920.0 * SCREEN_PIXEL_SIZE.x);
	vec4 worn = texture(TEXTURE, UV + (shove - 0.5) * 2.0 * rough * page * TEXTURE_PIXEL_SIZE);
	worn.a *= mix(thin, 1.0, smoothstep(drop, drop + 0.03, here));
	float wears = step(max(ink.r, max(ink.g, ink.b)), only_under);
	COLOR = ink * mix(texture(TEXTURE, UV), worn, wears);
}
