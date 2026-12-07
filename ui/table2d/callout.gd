class_name Callout
extends Control
## The table's shout: a slanted banner of red cloth whips across the whole screen, the
## word slams onto it, and it whips off again. A cut-in is the smaller kind, for a
## villager's call, with their face on the cloth. A takeover dims the room and turns
## the poster's sun rays behind the banner, for a bomb or the end of a round. It takes
## the screen on purpose and gives it back within about a second; nothing can be
## clicked while events play, so it never covers a choice. Reduced motion shows the
## same banner without the whip, slam or turning rays.

## How loud a shout is: a cut-in for a villager's call, a takeover for a bomb or a round's end. The
## tier indexes the per-tier constants below.
enum Tier { CUT_IN, TAKEOVER }

## How many rays the poster's sun has; every other one is drawn.
const RAYS: int = 28
## The tilt of the band, the word and the face, in radians.
const BAND_TILT: float = -0.06
## The band's height in pixels, per tier.
const BAND_HEIGHT: Array[float] = [236.0, 330.0]
## The word's type at Standard, per tier.
const WORD_SIZE: Array[int] = [112, 156]
## The line under the word's type at Standard, per tier.
const SUB_SIZE: Array[int] = [30, 36]
## How dark the room goes behind the banner at its strongest, per tier, from 0 to 1.
const DIM: Array[float] = [0.28, 0.62]
## Seconds the banner is held on screen between its whip in and its whip out, per tier.
const HOLD: Array[float] = [0.8, 1.2]
## Seconds the cloth takes to cross the screen.
const WHIP_IN: float = 0.14
## Seconds the word takes to slam down onto the cloth.
const SLAM: float = 0.2
## Seconds the cloth takes to leave the screen.
const WHIP_OUT: float = 0.16
## The scale the word starts at before it slams down to full size.
const SLAM_FROM: float = 2.6
## The rays' opacity at full glow, from 0 to 1.
const RAY_ALPHA: float = 0.3
## How fast the rays turn, in radians a second.
const RAY_SPEED: float = 0.45
## The thickness of the trim along the band's edges, in pixels.
const EDGE: float = 6.0
## The side of the villager's face on the cloth, in pixels.
const FACE_SIZE: float = 190.0
## How far from the middle a face sits, in pixels.
const FACE_OFFSET: float = 520.0
## How far the word moves over to make room for a face, in pixels.
const WORD_SHIFT: float = 90.0
## The cloth is art of a fixed size: the word grows with the text size only while it
## fills no more than this share of the band's height and of the screen's width.
const WORD_ROOM: Vector2 = Vector2(0.9, 0.8)

## How far the cloth has crossed, from 0 to 1. Tweened; the banner is drawn from it.
var wipe: float = 0.0
## How far the cloth has left, from 0 to 1. Tweened; the banner is drawn from it.
var leave: float = 0.0
## How strong the dim and the rays are, from 0 to 1. Tweened; the banner is drawn from it.
var glow: float = 0.0
## Where the shout's middle stands across its box, the board's centre line at the table;
## the box's own middle while it is negative.
var middle_x: float = -1.0

var _tier: Tier = Tier.CUT_IN
var _cloth: Color = Color.WHITE
var _from_left: bool = true
var _spin: float = 0.0
var _word: Label = Label.new()
var _sub: Label = Label.new()
var _face: TextureRect = TextureRect.new()
var _tween: Tween = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for label: Label in [_word, _sub]:
		label.theme_type_variation = CommonsTheme.TITLE
		label.add_theme_color_override("font_color", ScreenKit.STYLE.paper_bright)
		label.add_theme_color_override("font_outline_color", ScreenKit.INK)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.rotation = BAND_TILT
		add_child(label)
	_word.add_theme_constant_override("outline_size", 18)
	_sub.add_theme_constant_override("outline_size", 8)
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_face.size = Vector2.ONE * FACE_SIZE
	_face.pivot_offset = _face.size / 2.0
	_face.rotation = BAND_TILT
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_face)
	_rest()


## Shouts word across the screen on cloth of a color, with a line under it and, for a
## villager, their face on the side they sit. Returns the seconds it takes the screen.
func shout(
	word: String,
	tier: Tier,
	cloth: Color,
	sub: String = "",
	face: Texture2D = null,
	from_left: bool = true
) -> float:
	_rest()
	_tier = tier
	_cloth = cloth
	_from_left = from_left
	_lay_out(word.to_upper(), sub, face)
	visible = true
	set_process(true)
	var hold: float = UiMotion.seconds(HOLD[tier])
	_tween = create_tween().set_parallel(true)
	if UiMotion.reduced():
		wipe = 1.0
		glow = 1.0
		_tween.tween_interval(hold)
		_tween.chain().tween_callback(_rest)
		queue_redraw()
		return seconds_for(tier)
	_word.scale = Vector2.ONE * SLAM_FROM
	_word.modulate.a = 0.0
	_sub.modulate.a = 0.0
	var side: float = -1.0 if from_left else 1.0
	var face_rest: Vector2 = _face.position
	_face.position.x += side * size.x * 0.4
	_tween.tween_property(self, "glow", 1.0, WHIP_IN)
	_tween.tween_property(self, "wipe", 1.0, WHIP_IN).set_trans(Tween.TRANS_EXPO).set_ease(
		Tween.EASE_OUT
	)
	_tween.tween_property(_face, "position", face_rest, SLAM).set_trans(Tween.TRANS_BACK).set_ease(
		Tween.EASE_OUT
	)
	var slam: PropertyTweener = _tween.tween_property(_word, "scale", Vector2.ONE, SLAM)
	slam.set_delay(WHIP_IN * 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_word, "modulate:a", 1.0, SLAM * 0.4).set_delay(WHIP_IN * 0.5)
	_tween.tween_property(_sub, "modulate:a", 1.0, SLAM).set_delay(WHIP_IN + SLAM * 0.5)
	_tween.chain().tween_interval(hold)
	var out: PropertyTweener = _tween.chain().tween_property(self, "leave", 1.0, WHIP_OUT)
	out.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	_tween.tween_property(self, "glow", 0.0, WHIP_OUT)
	for part: Control in [_word, _sub, _face]:
		_tween.tween_property(part, "modulate:a", 0.0, WHIP_OUT * 0.7)
		_tween.tween_property(part, "position:x", part.position.x - side * 260.0, WHIP_OUT)
	_tween.chain().tween_callback(_rest)
	return seconds_for(tier)


## The seconds a shout of this tier takes the screen, so a moment can plan around one.
static func seconds_for(tier: Tier) -> float:
	var hold: float = UiMotion.seconds(HOLD[tier])
	if UiMotion.reduced():
		return hold
	return WHIP_IN + SLAM + hold + WHIP_OUT


## Takes the banner down at once.
func dismiss() -> void:
	_rest()


## True while a banner is up, for tests.
func is_showing() -> bool:
	return visible


## The word now on the banner, or "" when it is down. For tests.
func shown_word() -> String:
	return _word.text if visible else ""


## The line under the word now on the banner, or "" when it is down. For tests.
func shown_sub() -> String:
	return _sub.text if visible else ""


func _process(delta: float) -> void:
	_spin += delta * RAY_SPEED
	queue_redraw()


func _draw() -> void:
	if not visible:
		return
	var middle: Vector2 = _middle()
	draw_rect(Rect2(Vector2.ZERO, size), Color(ScreenKit.INK, DIM[_tier] * glow))
	if _tier == Tier.TAKEOVER:
		_draw_rays(middle)
	draw_set_transform(middle, BAND_TILT)
	var half: float = size.x * 0.75
	var tall: float = BAND_HEIGHT[_tier]
	var from: float = -half + 2.0 * half * leave
	var to: float = -half + 2.0 * half * wipe
	if not _from_left:
		var flipped: float = -from
		from = -to
		to = flipped
	if to > from:
		var cloth: Rect2 = Rect2(from, -tall / 2.0, to - from, tall)
		draw_rect(cloth, _cloth)
		var trim: Color = ScreenKit.STYLE.paper_bright
		draw_rect(Rect2(from, -tall / 2.0 + EDGE * 2.0, to - from, EDGE), trim)
		draw_rect(Rect2(from, tall / 2.0 - EDGE * 3.0, to - from, EDGE), trim)
	draw_set_transform(Vector2.ZERO, 0.0)


## The poster's sun rays, every other wedge of a turning wheel behind the banner.
func _draw_rays(middle: Vector2) -> void:
	var reach: float = size.length()
	var wedge: float = TAU / RAYS
	var ink: Color = Color(ScreenKit.GLOW, RAY_ALPHA * glow)
	for ray: int in range(0, RAYS, 2):
		var angle: float = _spin + wedge * ray
		var points: PackedVector2Array = PackedVector2Array(
			[
				middle,
				middle + Vector2.from_angle(angle) * reach,
				middle + Vector2.from_angle(angle + wedge) * reach,
			]
		)
		draw_colored_polygon(points, ink)


## Where the shout's words lie on screen once they land, so a piece set beside them stays
## clear: their resting places, whatever scale the slam has them at now.
func text_rect() -> Rect2:
	var words: Rect2 = Rect2(_word.position, _word.size).merge(Rect2(_sub.position, _sub.size))
	return Rect2(global_position + words.position, words.size)


func _lay_out(word: String, sub: String, face: Texture2D) -> void:
	var middle: Vector2 = _middle()
	var tall: float = BAND_HEIGHT[_tier]
	var side: float = -1.0 if _from_left else 1.0
	_face.texture = face
	_face.visible = face != null
	_face.position = middle + Vector2(side * FACE_OFFSET, 0) - _face.size / 2.0
	var shift: float = -side * WORD_SHIFT if face != null else 0.0
	_word.text = word
	_word.add_theme_font_size_override("font_size", _fitted(word, WORD_SIZE[_tier], WORD_ROOM.y))
	_sub.text = sub
	_sub.add_theme_font_size_override("font_size", _fitted(sub, SUB_SIZE[_tier], 0.4))
	for label: Label in [_word, _sub]:
		label.reset_size()
		label.pivot_offset = label.size / 2.0
	var lift: float = tall * 0.1 if not sub.is_empty() else 0.0
	_word.position = middle + Vector2(shift, -lift) - _word.size / 2.0
	_sub.position = middle + Vector2(shift, tall * 0.3) - _sub.size / 2.0


## The size text of a Standard size base is shouted at: grown with the text size while it
## stays inside the screen's width about its middle and the given share of the band's
## height.
func _fitted(text: String, base: int, share: float) -> int:
	var font: Font = _word.get_theme_font("font")
	var wide: float = 2.0 * minf(_middle().x, size.x - _middle().x) * WORD_ROOM.x
	var tall: float = maxf(font.get_height(base), BAND_HEIGHT[_tier] * share)
	var fits: Callable = func(font_size: int) -> bool:
		var line: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		return line.x <= wide and font.get_height(font_size) <= tall
	return TextSize.fit(base, base, fits)


func _rest() -> void:
	UiMotion.end(_tween)
	_tween = null
	wipe = 0.0
	leave = 0.0
	glow = 0.0
	visible = false
	set_process(false)
	for part: Control in [_word, _sub, _face]:
		part.modulate.a = 1.0
		part.scale = Vector2.ONE


func _middle() -> Vector2:
	return Vector2(middle_x if middle_x >= 0.0 else size.x / 2.0, size.y / 2.0)
