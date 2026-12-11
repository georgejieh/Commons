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
## The side of the villager's photograph, paper edge and all, on the cloth at most, in
## pixels; smaller on a band too narrow to hold it with FACE_CLOTH clear of each trim.
const FACE_SIZE: float = 190.0
## The red cloth kept clear between the photograph and each trim's inner edge, in pixels.
const FACE_CLOTH: float = 10.0
## The space along the band between the face and the words beside it, in pixels.
const FACE_GAP: float = 56.0
## The space between the word's ink and the ink of the line under it, in pixels, per tier.
const SUB_GAP: Array[float] = [22.0, 30.0]
## The cloth is art of a fixed size: the word grows with the text size only while it
## fills no more than this share of the band's height and of the screen's width.
const WORD_ROOM: Vector2 = Vector2(0.9, 0.8)

## How far the cloth has crossed, from 0 to 1. Tweened; the banner is drawn from it.
var wipe: float = 0.0
## How far the cloth has left, from 0 to 1. Tweened; the banner is drawn from it.
var leave: float = 0.0
## How strong the dim and the rays are, from 0 to 1. Tweened; the banner is drawn from it.
var glow: float = 0.0
## Where the rays' sun stands across the box, the board's centre line at the table; the
## box's own middle while it is negative. The band spans the screen, so it and its words
## stand on the screen's middle whatever this is.
var middle_x: float = -1.0

var _tier: Tier = Tier.CUT_IN
var _cloth: Color = Color.WHITE
var _from_left: bool = true
var _spin: float = 0.0
var _word: Label = Label.new()
var _sub: Label = Label.new()
var _face: BannerPhoto = BannerPhoto.new()
var _tween: Tween = null
var _held_at: Vector2 = Vector2.ZERO
var _held_scale: float = 0.0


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
	_face.rotation = BAND_TILT
	add_child(_face)
	_rest()


## Shouts word across the screen on cloth of a color, with a line under it and, for a
## villager, their face on the side they sit. A picture another node holds up on the band,
## as Plot Seized's torn card, is given by its size, held, in its own pixels: the band
## keeps it room as it keeps a face, and held_place and held_scale say where it stands.
## Returns the seconds it takes the screen.
func shout(
	word: String,
	tier: Tier,
	cloth: Color,
	sub: String = "",
	face: Texture2D = null,
	from_left: bool = true,
	held: Vector2 = Vector2.ZERO
) -> float:
	_rest()
	_tier = tier
	_cloth = cloth
	_from_left = from_left
	_lay_out(word.to_upper(), sub, face, held)
	visible = true
	set_process(true)
	_tween = create_tween().set_parallel(true)
	if UiMotion.reduced():
		wipe = 1.0
		glow = 1.0
		_tween.tween_interval(seconds_for(tier))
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
	_tween.chain().tween_interval(HOLD[tier])
	var out: PropertyTweener = _tween.chain().tween_property(self, "leave", 1.0, WHIP_OUT)
	out.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	_tween.tween_property(self, "glow", 0.0, WHIP_OUT)
	for part: Control in [_word, _sub, _face]:
		_tween.tween_property(part, "modulate:a", 0.0, WHIP_OUT * 0.7)
		_tween.tween_property(part, "position:x", part.position.x - side * 260.0, WHIP_OUT)
	_tween.chain().tween_callback(_rest)
	return seconds_for(tier)


## The seconds a shout of this tier takes the screen, so a moment can plan around one.
## Reduced motion drops the whips and the slam, never the time to read: the banner stands
## still for as long (it had stood 0.28 s, a third of its hold, too short for its line).
static func seconds_for(tier: Tier) -> float:
	return WHIP_IN + SLAM + HOLD[tier] + WHIP_OUT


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
	draw_rect(Rect2(Vector2.ZERO, size), Color(ScreenKit.INK, DIM[_tier] * glow))
	if _tier == Tier.TAKEOVER:
		_draw_rays(Vector2(middle_x if middle_x >= 0.0 else size.x / 2.0, size.y / 2.0))
	draw_set_transform(size / 2.0, BAND_TILT)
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


## Where the ink of the shout's words lies on screen once they land, so a piece set beside
## them stays clear: their resting places, whatever scale the slam has them at now.
func text_rect() -> Rect2:
	var points: PackedVector2Array = []
	for label: Label in [_word, _sub]:
		if label.text.is_empty():
			continue
		var pivot: Vector2 = label.pivot_offset
		var rest: Transform2D = (
			get_global_transform()
			* Transform2D(BAND_TILT, label.position + pivot)
			* Transform2D(0.0, -pivot)
		)
		var ink: Rect2 = ink_of(label)
		for corner: Vector2 in [ink.position, ink.end, Vector2(ink.end.x, ink.position.y)]:
			points.append(rest * corner)
		points.append(rest * Vector2(ink.position.x, ink.end.y))
	if points.is_empty():
		return Rect2(global_position, Vector2.ZERO)
	var box: Rect2 = Rect2(points[0], Vector2.ZERO)
	for point: Vector2 in points:
		box = box.expand(point)
	return box


## Where a picture held up on the band stands, on screen: its middle at the origin, turned
## with the band. Laid by the last shout given a size to hold.
func held_place() -> Transform2D:
	return get_global_transform() * Transform2D(BAND_TILT, _held_at)


## The scale a picture held up on the band is shown at, to stand as tall as a face does;
## 0 when the last shout held none.
func held_scale() -> float:
	return _held_scale


## The word's label, the line's label and the face, for tests.
func parts() -> Array[Control]:
	return [_word, _sub, _face]


## The side of a face on the cloth of a tier: FACE_SIZE, or less where the band is too
## narrow to hold it with FACE_CLOTH clear of each trim's inner edge.
static func face_size(tier: Tier) -> float:
	return minf(FACE_SIZE, BAND_HEIGHT[tier] - 6.0 * EDGE - 2.0 * FACE_CLOTH)


## The face, or a picture held up, and the words stand as one group on the band's middle,
## the screen's: the words' ink, word over line, on the band's centre line, and the
## picture, tilted with the band and as tall as a face, at the end of the group on its
## side, FACE_GAP from the words' paint. The group is centred by what is painted: the
## words' outline as the font strokes it and the picture's painted edge (fix 19: half the
## outline size taken for the outline's reach stood CALL! with its face 2 px off along the
## band). Words alone stand centred by their ink.
func _lay_out(word: String, sub: String, face: Texture2D, held: Vector2) -> void:
	var side: float = -1.0 if _from_left else 1.0
	var face_side: float = face_size(_tier)
	var picture: float = 0.0
	_held_scale = 0.0
	if face != null:
		picture = face_side
	elif held.x > 0.0 and held.y > 0.0:
		_held_scale = face_side / held.y
		picture = held.x * _held_scale
	var room: float = picture + FACE_GAP if picture > 0.0 else 0.0
	_face.show_face(face, face_side)
	# The picture's painted edge across it from its middle: a photograph's worn paper's.
	var span: Vector2 = Vector2(-picture, picture) / 2.0
	if face != null:
		span = _face.painted_span() - Vector2.ONE * face_side / 2.0
	_word.text = word
	_word.add_theme_font_size_override(
		"font_size", _fitted(word, WORD_SIZE[_tier], WORD_ROOM.y, room)
	)
	_sub.text = sub
	_sub.add_theme_font_size_override("font_size", _fitted(sub, SUB_SIZE[_tier], 0.4, room))
	for label: Label in [_word, _sub]:
		label.reset_size()
		label.pivot_offset = label.size / 2.0
	var word_ink: Rect2 = ink_of(_word)
	var sub_ink: Rect2 = ink_of(_sub) if not sub.is_empty() else Rect2()
	var gap: float = SUB_GAP[_tier] if not sub.is_empty() else 0.0
	var block: Vector2 = Vector2(
		maxf(word_ink.size.x, sub_ink.size.x), word_ink.size.y + gap + sub_ink.size.y
	)
	var reach: Vector2 = _paint_reach(word_ink, sub_ink)
	var along: float = 0.0
	if picture > 0.0:
		along = -(reach.x + reach.y) / 2.0 - side * (FACE_GAP + span.y - span.x) / 2.0
	_set_ink(_word, word_ink, Vector2(along, (word_ink.size.y - block.y) / 2.0))
	_set_ink(_sub, sub_ink, Vector2(along, (block.y - sub_ink.size.y) / 2.0))
	var near_end: float = along + (reach.y if side > 0.0 else reach.x)
	var middle: float = near_end + side * FACE_GAP - (span.x if side > 0.0 else span.y)
	_held_at = _on_band(Vector2(middle, 0.0))
	_face.position = _held_at - _face.size / 2.0


## How far the words' paint reaches either way along the band from the middle of their
## ink, (least, most): the word's and the line's, each centred on that middle.
func _paint_reach(word_ink: Rect2, sub_ink: Rect2) -> Vector2:
	var reach: Vector2 = Vector2(INF, -INF)
	for pair: Array in [[_word, word_ink], [_sub, sub_ink]]:
		var label: Label = pair[0]
		var ink: Rect2 = pair[1]
		if label.text.is_empty():
			continue
		var paint: Rect2 = paint_of(label)
		reach.x = minf(reach.x, paint.position.x - ink.get_center().x)
		reach.y = maxf(reach.y, paint.end.x - ink.get_center().x)
	return reach


## The box a label's ink fills in the label's own pixels, before its tilt.
static func ink_of(label: Label) -> Rect2:
	return _type_box(label, 0)


## The box a label's paint fills in its own pixels, before its tilt: its glyphs as the font
## strokes them at the label's outline size, the outline the eye takes for part of the word.
static func paint_of(label: Label) -> Rect2:
	return _type_box(label, label.get_theme_constant("outline_size"))


## The box a label's glyphs fill at an outline size, in the label's own pixels.
static func _type_box(label: Label, outline: int) -> Rect2:
	var font: Font = label.get_theme_font("font")
	var px: int = label.get_theme_font_size("font_size")
	var line: TextLine = TextLine.new()
	line.add_string(label.text, font, px)
	var ink: Rect2 = TypeInk.box(line.get_rid(), outline)
	var offset: Vector2 = label.get_theme_stylebox("normal").get_offset()
	return Rect2(ink.position + offset + Vector2(0.0, font.get_ascent(px)), ink.size)


## Puts label so the middle of its ink, ink, stands at the point at on the band.
func _set_ink(label: Label, ink: Rect2, at: Vector2) -> void:
	var from_pivot: Vector2 = (ink.get_center() - label.size / 2.0).rotated(BAND_TILT)
	label.position = _on_band(at) - from_pivot - label.size / 2.0


## A point given along and across the band from its middle, on screen in the box.
func _on_band(at: Vector2) -> Vector2:
	return size / 2.0 + at.rotated(BAND_TILT)


## The size text of a Standard size base is shouted at: grown with the text size while it
## stays inside the screen's width, less room for a face beside it, and the given share of
## the band's height.
func _fitted(text: String, base: int, share: float, room: float) -> int:
	var font: Font = _word.get_theme_font("font")
	var wide: float = size.x * WORD_ROOM.x - room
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
