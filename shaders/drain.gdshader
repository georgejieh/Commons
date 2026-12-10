// A photograph drained of its colour, as a starving household's is on its record card
// (ADR 0048): keep is the share of its colour left, dark how much of its light.
shader_type canvas_item;

uniform float keep : hint_range(0.0, 1.0) = 1.0;
uniform float dark : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float grey = dot(COLOR.rgb, vec3(0.2126, 0.7152, 0.0722));
	COLOR.rgb = mix(vec3(grey), COLOR.rgb, keep) * dark;
}
