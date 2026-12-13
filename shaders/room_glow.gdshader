// The glow behind an object in a room that the cursor is on or that has focus. Whatever
// is drawn with it keeps only its shape (its texture's alpha times the draw's own alpha)
// and takes the glow's gold. RoomGlow draws the object's shape a few times around itself
// with this, so the glow follows the shape, never a box.
shader_type canvas_item;
render_mode unshaded;

uniform vec4 glow : source_color = vec4(0.95, 0.82, 0.48, 1.0);

varying float strength;

void vertex() {
	strength = COLOR.a;
}

void fragment() {
	COLOR = vec4(glow.rgb, texture(TEXTURE, UV).a * strength * glow.a);
}
