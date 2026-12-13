class_name KeywordText
extends RichTextLabel
## Rules text whose keywords explain themselves: `set_rule()` marks them and hovering one
## opens its meaning on a slip (KeywordTips).

## Keywords whose slips are open above this text, when the text is inside a slip.
var chain: PackedStringArray = []


func _init() -> void:
	bbcode_enabled = true
	fit_content = true
	scroll_active = false
	# Keywords are links; the text draws its own underline and colour.
	meta_underlined = false
	# Link hover events need the label to receive mouse input.
	mouse_filter = Control.MOUSE_FILTER_PASS
	meta_hover_started.connect(_on_word)
	meta_hover_ended.connect(_off_word)


## Shows `plain` with its keywords marked, except those in `skip`.
func set_rule(plain: String, skip: PackedStringArray = []) -> void:
	text = Keywords.mark(plain, skip)


func _on_word(meta: Variant) -> void:
	if is_inside_tree():
		KeywordTips.of(self).ask(self, str(meta))


func _off_word(meta: Variant) -> void:
	if is_inside_tree():
		KeywordTips.of(self).left(self, str(meta))
