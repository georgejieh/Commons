class_name CouponBooklet
extends VBoxContainer
## The coupon booklet on its nail (ADR 0044): the balance is lettered on a calm patch on
## its cover, in the count's own label, the patch in the middle of the cover's green face
## with one margin all round and its words centred in it, and one leaf tears off and drops
## for each purchase, whatever it cost. The household's true figures hang under it on
## their own slip at the stage past the last (SmallLedger, ADR 0022).

var _room: StoreRoom = RoomKit.ROOM
var _falling: int = 0
## The label on the cover, and the coupons it shows; none until the page has said.
var _count: Label
var _shown: float = -1.0
var _cover: PanelContainer = RoomKit.panel(
	RoomParts.BOOKLET, RoomShadow.Kind.HANGS, CouponBooklet.label_inset()
)


## The booklet with count's label on its cover and the true figures under it, hung on its
## nail; with no figures, it lies on the desk's rack with the count alone (ADR 0046).
func _init(count: Label, books: SmallLedger = null) -> void:
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_count = count
	add_theme_constant_override("separation", -roundi(_room.books_tuck))
	var lines: VBoxContainer = VBoxContainer.new()
	lines.add_theme_constant_override("separation", 0)
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	if books != null:
		var named: Label = ScreenKit.eyebrow(tr("store.balance"))
		named.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lines.add_child(named)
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


## Where the label stands inside the booklet's box, left, top, right and bottom: the
## cover's face and one margin inside it.
static func label_inset() -> Vector4:
	return RoomKit.ROOM.booklet_face + Vector4.ONE * RoomKit.ROOM.booklet_margin


## The booklet's cover, without the true figures hung under it.
func cover() -> Control:
	return _cover


## How many torn leaves are falling, for tests.
func leaves_falling() -> int:
	return _falling


## Rolls the count to the coupons held, and tears one leaf off when some were spent.
func show_held(held: int) -> void:
	var from: float = _shown if _shown >= 0.0 else float(held)
	spent_to(held)
	UiMotion.count(_count, from, held, StoreNotes.coupon_text)


## Tears one leaf off when the coupons held fell to held, leaving the count's words to
## whoever writes them.
func spent_to(held: int) -> void:
	if _shown >= 0.0 and held < _shown:
		_tear()
	_shown = held


## One leaf tears off the booklet, drops and is gone. Nothing under reduced motion.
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
	var from: Vector2 = _cover.global_position + _cover.size - _room.leaf_size
	leaf.global_position = from
	_falling += 1
	leaf.tree_exiting.connect(func() -> void: _falling -= 1)
	var tween: Tween = leaf.create_tween().set_parallel(true)
	var fall: PropertyTweener = tween.tween_property(
		leaf, "global_position", from + _room.leaf_fall, _room.leaf_time
	)
	fall.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(leaf, "rotation", deg_to_rad(_room.leaf_turn), _room.leaf_time)
	var fade: PropertyTweener = tween.tween_property(leaf, "modulate:a", 0.0, _room.leaf_time / 3.0)
	fade.set_delay(_room.leaf_time * 2.0 / 3.0)
	tween.chain().tween_callback(leaf.queue_free)


func _patch() -> StyleBoxFlat:
	var made: StyleBoxFlat = StyleBoxFlat.new()
	made.bg_color = RoomKit.paper()
	made.border_color = Color(ScreenKit.PAPER_EDGE, 0.5)
	made.set_border_width_all(1)
	made.set_content_margin_all(_room.patch_inset.y)
	made.content_margin_left = _room.patch_inset.x
	made.content_margin_right = _room.patch_inset.x
	return made


## The nail the booklet hangs on, over the middle of its cover.
func _draw_nail(nail: Control) -> void:
	var at: Vector2 = Vector2(_cover.size.x / 2.0, 0.0) - nail.position
	RoomKit.pin(nail.get_canvas_item(), at, _room.nail_width)


## A ration coupon as it is torn: green card, a perforated edge, its print worn.
func _draw_leaf(leaf: Control) -> void:
	var worn: float = BowlGrime.wear()
	var box: Rect2 = Rect2(Vector2.ZERO, leaf.size)
	leaf.draw_rect(box, BowlGrime.aged(ScreenKit.COUPON, worn))
	var ground: Color = RoomKit.paper()
	leaf.draw_rect(box.grow(-3.0), Color(ground, 0.55), false, 1.0)
	var hole: float = box.size.y / 6.0
	for step: int in 3:
		leaf.draw_circle(Vector2(0.0, hole * (step * 2 + 1)), hole * 0.5, Color(ground, 0.8))
