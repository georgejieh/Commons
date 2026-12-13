class_name ScoreTally
extends HBoxContainer
## Shows a play's score under the trick on four chits: Grain × Rate × Zeal = the total.
## ScoreSequence drives it one figure at a time. The chits are created once; the tally only
## scales and fades them and shakes as a whole, so its motion stays within a known area.

## Emitted when the total has landed, with its text, so the table can send it to the ledger.
signal landed(total_text: String)

## Minimum size of a chit, in pixels.
const TILE: Vector2 = Vector2(96, 70)
## Vertical padding between a chit's paper edge and its text, in pixels.
const PADDING: int = 18
## Horizontal padding between a chit's paper edge and its text, in pixels. Keeps the text
## clear of the paper's printed rule at every text size.
const SIDE: int = 24
## Font size of the figures at Standard text size.
const VALUE_SIZE: int = 26
## Font size of the total at Standard text size.
const TOTAL_SIZE: int = 30
## Font size of the × and = signs between chits at Standard text size.
const SIGN_SIZE: int = 24
## Font size of the caption under each figure, smaller than the theme's eyebrow size.
const CAPTION_SIZE: int = 14
## Gap between chits, in pixels.
const GAP: int = 6
## Seconds the total stays visible after landing before the tally fades.
const LINGER: float = 0.9
## Fraction of LINGER the table waits before the next play, so a new play does not start
## over an unread total.
const HELD: float = 0.5
## Seconds the fade takes.
const FADE: float = 0.2
## Keywords captioning the three figure chits, in chit order.
const WORDS: PackedStringArray = ["grain", "rate", "zeal"]
## Percent value of an unmodified total (the plain product).
const WHOLE: int = 100
## Index of the Grain chit; chits are indexed in display order.
const GRAIN: int = 0
## Index of the Rate chit.
const RATE: int = 1
## Index of the Zeal chit.
const ZEAL: int = 2
## Index of the total chit.
const TOTAL: int = 3

var _values: Array[Label] = []
var _tiles: Array[Control] = []
var _equals: Label
var _tween: Tween = null
var _shake: Tween = null
## Resting position; the shake oscillates around it.
var _rest: Vector2 = Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", GAP)
	for index: int in WORDS.size():
		if index > 0:
			add_child(_sign("×"))
		var ink: Color = Color(Keywords.INKS[WORDS[index]])
		_add_tile(tr("keyword.%s.name" % WORDS[index]), ink, VALUE_SIZE)
	_equals = _sign("=")
	add_child(_equals)
	_add_tile(tr("tally.total"), ScreenKit.SEAL, TOTAL_SIZE)
	visible = false


## Shows the tally with empty chits. If `final_zeal` is 1 the Zeal chit is dimmed, since it
## changes nothing.
func begin(final_zeal: float) -> void:
	_stop()
	visible = true
	modulate.a = 1.0
	_equals.text = "="
	_values[ZEAL].add_theme_color_override(
		"font_color",
		ScreenKit.QUIET if is_equal_approx(final_zeal, 1.0) else Color(Keywords.INKS["zeal"])
	)
	for index: int in _tiles.size():
		_values[index].text = ""
		_values[index].custom_minimum_size.x = 0.0
		_tiles[index].modulate.a = 0.0


## Widens chit `index` to fit the widest of `texts`, so the tally keeps its size while its
## figures change.
func reserve(index: int, texts: Array[String]) -> void:
	var label: Label = _values[index]
	for text: String in texts:
		label.custom_minimum_size.x = maxf(
			label.custom_minimum_size.x, UiMotion.widest(label, text)
		)


## Sets the text of chit `index`. If `bump` (and motion is not reduced) the chit swells and
## settles; `big` uses score_total_scale, for the total.
func figure(index: int, text: String, bump: bool, big: bool = false) -> void:
	_values[index].text = text
	var tile: Control = _tiles[index]
	tile.modulate.a = 1.0
	if not bump or UiMotion.reduced():
		tile.scale = Vector2.ONE
		return
	tile.pivot_offset = tile.size / 2.0
	tile.scale = (
		Vector2.ONE
		* (UiMotion.PRESETS.score_total_scale if big else UiMotion.PRESETS.score_chit_scale)
	)
	var press: Tween = tile.create_tween()
	press.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	press.tween_property(tile, "scale", Vector2.ONE, UiMotion.PRESETS.score_stamp)


## Replaces the equals sign with the percent of Grain × Rate × Zeal that remains after a cut.
func show_scale(percent: int) -> void:
	_equals.text = "=" if percent == WHOLE else tr("tally.scaled").format({"percent": percent})


## Announces that the total has landed, with its text.
func land(total_text: String) -> void:
	landed.emit(total_text)


## Shakes the tally around its resting position by up to `pixels`, fading out over `seconds`.
func shake(pixels: float, seconds: float) -> void:
	if pixels <= 0.0 or UiMotion.reduced():
		return
	UiMotion.end(_shake)
	_rest = position
	_shake = create_tween()
	var hops: int = 4
	for hop: int in hops:
		var side: float = -1.0 if hop % 2 == 0 else 1.0
		var swing: float = pixels * (1.0 - float(hop) / hops)
		_shake.tween_property(self, "position", _rest + Vector2(side * swing, 0.0), seconds / hops)
	_shake.tween_property(self, "position", _rest, seconds / hops)


## Returns how far, in pixels per side, a chit's motion extends beyond its resting box.
func reach() -> Vector2:
	var extra_scale: float = (
		maxf(UiMotion.PRESETS.score_chit_scale, UiMotion.PRESETS.score_total_scale) - 1.0
	)
	var widest: float = 0.0
	for tile: Control in _tiles:
		widest = maxf(widest, tile.size.x)
	return Vector2(
		widest * extra_scale / 2.0 + UiMotion.PRESETS.score_shake, size.y * extra_scale / 2.0
	)


## Fades the tally out after `after` seconds.
func fade_after(after: float) -> void:
	_tween = create_tween()
	_tween.tween_interval(after)
	_tween.tween_property(self, "modulate:a", 0.0, FADE)
	_tween.tween_callback(hide)


## Returns the seconds after the total lands that the table waits before its next event.
static func read_time(pace: float) -> float:
	return LINGER * HELD * minf(pace, 1.0)


## Stops motion and hides the tally.
func clear() -> void:
	_stop()
	visible = false


## Returns `total` as a percent of Grain × Rate × Zeal: 100 for the plain product, 50 if
## halved by a debuff, 0 if nothing is scored.
static func scale_percent(grain: float, rate: float, zeal: float, total: float) -> int:
	var product: float = grain * rate * zeal
	if product <= 0.0 or is_equal_approx(product, total):
		return WHOLE
	return roundi(WHOLE * total / product)


## Returns the screen position of chit `index`'s centre, including the tally's scale and the
## chit's own stamp scale.
func tile_center(index: int) -> Vector2:
	var tile: Control = _tiles[index]
	return tile.get_global_transform() * (tile.size / 2.0)


## Returns the total chit's on-screen rect, including scale.
func total_rect() -> Rect2:
	return drawn_rects()[TOTAL]


## Returns each chit's on-screen rect, including scale. Used by tests.
func drawn_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for tile: Control in _tiles:
		var box: Rect2 = Rect2(Vector2.ZERO, tile.size)
		rects.append(tile.get_global_transform() * box)
	return rects


## Returns the chits as text, such as "54 × 7 × 1 = 378". Used by tests.
func shown() -> String:
	if not visible:
		return ""
	var parts: Array[String] = [
		_values[0].text, _values[1].text, _values[2].text, _equals.text, _values[3].text
	]
	return "%s × %s × %s %s %s" % parts


func _stop() -> void:
	for running: Tween in [_tween, _shake]:
		UiMotion.end(running)
	if _shake != null:
		position = _rest
	_tween = null
	_shake = null
	for tile: Control in _tiles:
		tile.scale = Vector2.ONE


func _add_tile(caption: String, ink: Color, value_size: int) -> void:
	var tile: PanelContainer = PanelContainer.new()
	tile.custom_minimum_size = TILE
	var paper: StyleBoxTexture = ScreenKit.paper_style(PADDING)
	paper.content_margin_left = SIDE
	paper.content_margin_right = SIDE
	tile.add_theme_stylebox_override("panel", paper)
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box: VBoxContainer = VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", -4)
	var value: Label = Label.new()
	value.theme_type_variation = CommonsTheme.TITLE
	value.add_theme_font_size_override("font_size", TextSize.px(value_size))
	value.add_theme_color_override("font_color", ink)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value.autowrap_mode = TextServer.AUTOWRAP_OFF
	var title: Label = Label.new()
	title.text = caption.to_upper()
	title.theme_type_variation = CommonsTheme.EYEBROW
	title.add_theme_font_size_override("font_size", TextSize.px(CAPTION_SIZE))
	title.add_theme_color_override("font_color", ink)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(value)
	box.add_child(title)
	tile.add_child(box)
	add_child(tile)
	_tiles.append(tile)
	_values.append(value)


func _sign(text: String) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.theme_type_variation = CommonsTheme.TITLE
	label.add_theme_font_size_override("font_size", TextSize.px(SIGN_SIZE))
	label.add_theme_color_override("font_color", ScreenKit.STYLE.paper_bright)
	ScreenKit.paper_outline(label)
	label.add_theme_color_override("font_outline_color", ScreenKit.INK)
	return label
