extends GdUnitTestSuite
## A name too wide for its paper breaks at its hyphen before the font shrinks, as the engine
## does when wrapping: "Self-Criticism" takes two lines at full size rather than one line
## at a smaller size.

const NAME: String = "Self-Criticism"
const SIZE: int = 30


func test_a_hyphened_name_breaks_at_its_hyphen_before_it_shrinks() -> void:
	var font: Font = CommonsTheme.BOLD
	var whole: float = font.get_string_size(NAME, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x
	var part: float = font.get_string_size("Criticism", HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x
	var name_width: float = ceilf((whole + part) / 2.0)
	assert_int(NameFit.size_for(font, NAME, name_width, SIZE, NameFit.LEAST)).is_equal(SIZE)
	var label: Label = auto_free(Label.new())
	label.add_theme_font_override("font", font)
	add_child(label)
	label.size = Vector2(name_width, 0.0)
	NameFit.apply(label, NAME, name_width, SIZE, NameFit.LEAST)
	label.size.x = name_width
	await await_idle_frame()
	assert_int(label.get_line_count()).is_equal(2)
	assert_bool(NameFit.label_fits(label)).is_true()
