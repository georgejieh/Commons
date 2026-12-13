class_name CouponBooklet
extends VBoxContainer
## Coupon booklet hanging on a nail, showing the coupon balance on its cover. One leaf tears
## off and falls for each purchase. May show the household's true figures below (SmallLedger).

var _room: StoreRoom = RoomKit.ROOM
var _falling: int = 0
## The balance label on the cover.
var _count: Label
var _shown: float = -1.0
var _cover: PanelContainer = RoomKit.panel(
	RoomParts.BOOKLET, RoomShadow.Kind.HANGS, CouponBooklet.label_inset()
)


## Creates a booklet with `count` on its cover and `books` below it, hung on a nail. With no
## `books`, it stands on the desk rack showing the count alone.
func _init(count: Label, books: SmallLedger = null) -> void:
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_count = count
	add_theme_constant_override("separation", -roundi(_room.books_tuck))
	var lines: VBoxContainer = VBoxContainer.new()
	lines.add_theme_constant_override("separation", 0)
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	if books != null:
		var title: Label = ScreenKit.eyebrow(tr("store.balance"))
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lines.add_child(title)
	count.add_theme_color_override("font_color", ScreenKit.INK)
	count.autowrap_mode = TextServer.AUTOWRAP_OFF
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lines.add_child(count)
	var patch: PanelContainer = PanelContainer.new()
	patch.add_theme_stylebox_override("panel", _patch())
	patch.add_child(lines)
	_cover.add_child(patch)
	add_child(_cover)
	if books == null:
		_cover.add_theme_stylebox_override(
			"panel", RoomBox.new(RoomParts.BOOKLET, RoomShadow.Kind.STANDS, label_inset())
		)
		return
	var nail: Control = Control.new()
	nail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nail.draw.connect(_draw_nail.bind(nail))
	_cover.add_child(nail)
	add_child(books)


## Label inset inside the booklet's box as left, top, right and bottom: the cover face plus
## one margin.
static func label_inset() -> Vector4:
	return RoomKit.ROOM.booklet_face + Vector4.ONE * RoomKit.ROOM.booklet_margin


## The booklet's cover, excluding the figures hung below it.
func cover() -> Control:
	return _cover


## Number of torn leaves currently falling.
func leaves_falling() -> int:
	return _falling


## Rolls the count to `held` coupons, tearing a leaf off if coupons were spent.
func show_held(held: int) -> void:
	var previous: float = _shown if _shown >= 0.0 else float(held)
	spent_to(held)
	UiMotion.count(_count, previous, held, StoreNotes.coupon_text)


## Tears a leaf off if the coupons fell to `held`. Leaves the count's text to the caller.
func spent_to(held: int) -> void:
	if _shown >= 0.0 and held < _shown:
		_tear()
	_shown = held


## Tears a leaf off, drops it and removes it. Does nothing under reduced motion.
func _tear() -> void:
	if UiMotion.reduced() or not is_inside_tree():
		return
	var leaf: Control = Control.new()
	leaf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	leaf.top_level = true
	leaf.z_index = ScreenKit.LAYER_OVER
	leaf.size = _room.leaf_size
	leaf.pivot_offset_ratio = Vector2(0.5, 0.5)
	leaf.draw.connect(_draw_leaf.bind(leaf))
	add_child(leaf)
	var start: Vector2 = _cover.global_position + _cover.size - _room.leaf_size
	leaf.global_position = start
	_falling += 1
	leaf.tree_exiting.connect(func() -> void: _falling -= 1)
	var tween: Tween = leaf.create_tween().set_parallel(true)
	var fall: PropertyTweener = tween.tween_property(
		leaf, "global_position", start + _room.leaf_fall, _room.leaf_time
	)
	fall.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(leaf, "rotation", deg_to_rad(_room.leaf_turn), _room.leaf_time)
	var fade: PropertyTweener = tween.tween_property(leaf, "modulate:a", 0.0, _room.leaf_time / 3.0)
	fade.set_delay(_room.leaf_time * 2.0 / 3.0)
	tween.chain().tween_callback(leaf.queue_free)


func _patch() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = RoomKit.paper()
	style.border_color = Color(ScreenKit.PAPER_EDGE, 0.5)
	style.set_border_width_all(1)
	style.set_content_margin_all(_room.patch_inset.y)
	style.content_margin_left = _room.patch_inset.x
	style.content_margin_right = _room.patch_inset.x
	return style


## Draws the nail at the top middle of the cover.
func _draw_nail(nail: Control) -> void:
	var at: Vector2 = Vector2(_cover.size.x / 2.0, 0.0) - nail.position
	RoomKit.pin(nail.get_canvas_item(), at, _room.nail_width)


## Draws a torn ration coupon leaf: green card with a perforated edge, worn by the stage.
func _draw_leaf(leaf: Control) -> void:
	var wear_level: float = BowlGrime.wear()
	var box: Rect2 = Rect2(Vector2.ZERO, leaf.size)
	leaf.draw_rect(box, BowlGrime.aged(ScreenKit.COUPON, wear_level))
	var ground: Color = RoomKit.paper()
	leaf.draw_rect(box.grow(-3.0), Color(ground, 0.55), false, 1.0)
	var hole_size: float = box.size.y / 6.0
	for step: int in 3:
		leaf.draw_circle(
			Vector2(0.0, hole_size * (step * 2 + 1)), hole_size * 0.5, Color(ground, 0.8)
		)
