extends GdUnitTestSuite
## The store's lines (fix 6 of the table desk), at every text size on both windows: the
## coupon booklet's label in the middle of its cover's face with its words centred, at
## one, two and three digits; the head row's sign, booklet and rail's first line on one
## centre line, the sign's middle, in both shops; a Campaign's leaflet on the cork
## LEAF_CLEAR inside its frame, its kind's words evenly clear of its edges; the shelf's
## things one after another, none over the next, with the room staged as the walk does;
## price tags in two sizes with their words in the middle of their face; on the shelf each
## thing and label evenly clear of its cubbyhole's boards, the labels and tags on one line.

const SEED: int = 4242
## Coupons with one, two and three digits.
const COUNTS: Array[int] = [4, 22, 333]
## The Campaigns the walk's fullest store frame holds (tools/playtest_room.gd).
const WALK_CAMPAIGNS: Array[String] = ["grain_loan", "seizure_notice", "mutual_aid"]
## The least room between a cubbyhole's post and the thing or label beside it.
const POST_CLEAR: float = 4.0

var _app: App
var _was_size: Vector2i


func before_test() -> void:
	_was_size = get_tree().root.size
	AppKit.fresh_saves(self)
	Settings.set_value("reduced_motion", true)
	_app = AppKit.make(self)
	_app.new_run(SEED)
	var driver: ControllerScript = ControllerScript.new()
	driver.play_to(self, _app.controller, RunController.AWAIT_SET_OVER)
	_app.controller.finish_set()


func after_test() -> void:
	Settings.set_value(TextSize.SETTING, 0)
	Settings.set_value("reduced_motion", false)
	get_tree().root.size = _was_size
	Saves.run_service().delete()


## The store at a text size on a window, with coupons held, once its head row is at rest.
func _open(
	level: int, screen: Vector2i, coupons: int, screen_id: String = ScreenId.STORE
) -> StoreScreen:
	Settings.set_value(TextSize.SETTING, level)
	get_tree().root.size = screen
	_app.controller.run_loop().state.coupons = coupons
	_app.controller.reseal_book()
	var store: StoreScreen = _app.show_screen(screen_id, true)
	var laid: Callable = func() -> Array[Rect2]:
		var rects: Array[Rect2] = []
		for block: Control in store.blocks().values():
			rects.append(block.get_global_rect())
		return rects
	await TestWait.still(self, laid, "the store at rest")
	return store


func test_the_booklets_label_is_centred_on_its_face() -> void:
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			for coupons: int in COUNTS:
				var store: StoreScreen = await _open(level, screen, coupons)
				var where: String = "text %d %s %d coupons" % [level, screen, coupons]
				BookletCheck.check(self, store.blocks()["coupons"], where)


## The sign hangs by its chains from the top and is the tallest, so the booklet's cover, by
## its paint, comes to the middle of the sign's painted board (fix 10: 2 px apart), and the
## rail's first line (the Reforms plate; in the black market its notes' first slip) to the
## sign's middle, unless what hangs under them would end below the sign's foot: the
## booklet's figures, or a rail of two lines, whether or not it holds two.
func test_the_head_row_is_on_one_centre_line() -> void:
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			for screen_id: String in [ScreenId.STORE, ScreenId.BLACK_MARKET]:
				var store: StoreScreen = await _open(level, screen, COUNTS[1], screen_id)
				var blocks: Dictionary[String, Control] = store.blocks()
				var sign_box: Rect2 = blocks["heading"].get_global_rect()
				var booklet: CouponBooklet = blocks["coupons"]
				var rail: ReformStrip = store.reform_stall.strip
				var first: Control = rail.plate()
				if store.market:
					first = rail.get_parent().get_child(0).get_child(0)
				var where: String = "%s text %d %s" % [screen_id, level, screen]
				var line: float = maxf(
					first.size.y, ReformStrip.TAG_HEIGHT + RoomKit.ROOM.slip_drop
				)
				var lines: float = line * 2.0 + ReformStrip.GAP.y
				var pieces: Dictionary[Control, float] = {
					booklet.cover(): booklet.size.y, first: lines
				}
				var board: RoomBox = blocks["heading"].get_theme_stylebox("panel") as RoomBox
				var whole: Rect2 = Rect2(Vector2.ZERO, sign_box.size)
				var painted: float = (
					sign_box.position.y
					+ (
						(
							board.paint_in(whole, SIDE_TOP, 0.0, whole.size.x)
							+ whole.size.y
							- board.paint_in(whole, SIDE_BOTTOM, 0.0, whole.size.x)
						)
						/ 2.0
					)
				)
				for piece: Control in pieces:
					var box: Rect2 = piece.get_global_rect()
					var middle: float = sign_box.get_center().y - box.size.y / 2.0
					if piece == booklet.cover():
						var paint: Rect2 = ArtSilhouette.on_screen(piece)
						middle = painted - (paint.get_center().y - box.position.y)
					var top: float = clampf(
						middle,
						sign_box.position.y,
						maxf(sign_box.end.y - pieces[piece], sign_box.position.y)
					)
					(
						assert_float(box.position.y)
						. override_failure_message(
							"%s: %s at %s, sign %s" % [where, piece, box, sign_box]
						)
						. is_equal_approx(top, 1.0)
					)


## The counter's papers paint one width within a pixel, a leaflet, a decree and an
## envelope alike (fix 10: the envelope painted 197 px beside two of 193 in equal boxes),
## and their paint and their stands' and easels' ends at or left of the doorway's jamb
## (fix 12: at Largest the envelope's easel reached 1812, the jamb at about 1755).
func test_the_counters_papers_paint_one_width() -> void:
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			var store: StoreScreen = await _open(level, screen, COUNTS[1])
			await await_idle_frame()
			var widths: Array[float] = []
			var looks: Array[int] = []
			var jamb: float = RoomBackdrop.doorway(store.size).position.x
			for node: Node in get_tree().get_nodes_in_group(CounterPanel.ROW):
				var panel: CounterPanel = node as CounterPanel
				if panel.is_visible_in_tree() and store.is_ancestor_of(panel):
					widths.append(panel.painted().size.x)
					looks.append(panel.look())
					var reach: float = _counter_paint(panel).end.x
					var past: String = "text %d %s: paint to %.1f, the jamb at %.1f"
					(
						assert_float(reach)
						. override_failure_message(past % [level, screen, reach, jamb])
						. is_less_equal(jamb)
					)
			var where: String = (
				"text %d %s: widths %s for looks %s" % [level, screen, widths, looks]
			)
			assert_int(widths.size()).override_failure_message(where).is_greater(1)
			assert_float(widths.min()).override_failure_message(where).is_greater(0.0)
			var spread: float = widths.max() - widths.min()
			assert_float(spread).override_failure_message(where).is_less_equal(1.0)


## The paint of a counter's paper and what holds it, on screen.
func _counter_paint(panel: CounterPanel) -> Rect2:
	var easel: bool = panel.look() != CounterPanel.Look.LEAFLET
	var past: Vector4 = CounterPanel.EASEL if easel else CounterPanel.STAND
	var held: Rect2 = panel.get_global_rect().grow_individual(past.x, past.y, past.z, past.w)
	var holder: Texture2D = RoomKit.art(RoomParts.EASEL if easel else RoomParts.STAND)
	return panel.painted().merge(ArtSilhouette.in_rect(holder, held))


## At every text size a Campaign's leaflet on the cork stands inside the cork's frame, and
## its kind's words keep the same room either side and KIND_CLEAR at least, with the
## longest names held, and with what the walk's fullest frame holds: a private leaflet that
## says "Not now" was 4 px from the painted frame at Largest.
func test_a_campaigns_leaflet_keeps_clear_of_the_corks_frame() -> void:
	for held: Array[String] in [TableWorstCase.longest_campaigns(_app), WALK_CAMPAIGNS]:
		_app.controller.run_loop().state.inventory.consumables.assign(held)
		await _leaflets_clear_of_the_frame()


func _leaflets_clear_of_the_frame() -> void:
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			var store: StoreScreen = await _open(level, screen, COUNTS[1])
			var cork: Rect2 = store.blocks()["board"].get_global_rect()
			# The frame as painted: its groove at the foot reads as its edge (fix 8).
			var frame: Vector4 = RoomKit.ROOM.board_frame
			cork = cork.grow_individual(-frame.x, -frame.y, -frame.z, -frame.w)
			var where: String = "text %d %s" % [level, screen]
			var leaflets: Array[Node] = store.campaign_stall.tray.find_children(
				"*", "CampaignLeaflet", true, false
			)
			assert_int(leaflets.size()).override_failure_message(where).is_greater(0)
			for found: Node in leaflets:
				var leaflet: CampaignLeaflet = found
				if not leaflet.is_visible_in_tree():
					continue
				var box: Rect2 = leaflet.get_global_rect()
				(
					assert_bool(cork.grow(0.5 - StoreCounter.LEAF_CLEAR).encloses(box))
					. override_failure_message("%s: %s out of %s" % [where, box, cork])
					. is_true()
				)
				var kind: Rect2 = BookletCheck.printed(leaflet.kind_label())
				var left: float = kind.position.x - box.position.x
				var right: float = box.end.x - kind.end.x
				var named: String = "%s: kind %s in %s" % [where, kind, box]
				assert_float(minf(left, right)).override_failure_message(named).is_greater_equal(
					CampaignLeaflet.KIND_CLEAR - 1.0
				)
				assert_float(absf(left - right)).override_failure_message(named).is_less_equal(4.0)


## What stands on the counter is one width, and its names are set at one size, the least
## any of them needs (fix 8: "Surplus Sale" stood at 25 px capitals beside two at 19, and
## the cards were 195 and 215 px wide at Largest), at every text size on both windows.
func test_the_counters_cards_share_one_width_and_one_name_size() -> void:
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			await _open(level, screen, COUNTS[2])
			var where: String = "text %d %s" % [level, screen]
			var sizes: Array[int] = []
			var widths: Array[float] = []
			for node: Node in get_tree().get_nodes_in_group(CounterPanel.ROW):
				var panel: CounterPanel = node as CounterPanel
				if not panel.is_visible_in_tree():
					continue
				widths.append(panel.size.x)
				if panel.name_label().visible:
					sizes.append(panel.name_label().get_theme_font_size("font_size"))
			var seen: String = "%s: widths %s, name sizes %s" % [where, widths, sizes]
			assert_int(widths.size()).override_failure_message(seen).is_greater(1)
			for width: float in widths:
				assert_float(width).override_failure_message(seen).is_equal_approx(widths[0], 0.5)
			for font_size: int in sizes:
				assert_int(font_size).override_failure_message(seen).is_equal(sizes[0])


## On the shelf every thing's paint and its label's stand as far from their cubbyhole's
## posts' lit faces by paint, within a pixel and POST_CLEAR at least
## (fix 12: each plate ended 1 to 2 px from its right post), and the labels and the deck
## cards' price tags share one centre line, in both shops at every text size on both
## windows.
func test_the_shelf_keeps_one_line_and_even_boards() -> void:
	var label: RoomBox = RoomBox.new(RoomParts.LABEL, RoomShadow.Kind.NONE)
	var cubby: RoomPart = RoomKit.part(RoomParts.CUBBY)
	var face: Vector2 = RoomKit.ROOM.post_face
	var posts: Vector4 = (Vector4(face.x, 0.0, face.y, 0.0) - cubby.bleed) * cubby.drawn
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			for screen_id: String in [ScreenId.STORE, ScreenId.BLACK_MARKET]:
				var store: StoreScreen = await _open(level, screen, COUNTS[1], screen_id)
				var where: String = "%s text %d %s" % [screen_id, level, screen]
				var line: float = -1.0
				for found: Node in store.shelf.row.find_children("*", "PropButton", true, false):
					var prop: PropButton = found
					if prop.rest_face() == null or not prop.is_visible_in_tree():
						continue
					var paint: Rect2 = ArtSilhouette.in_rect(prop.rest_face(), prop.thing_rect())
					var plate: Rect2 = label.painted_rect(prop.plate_rect())
					var left: float = paint.position.x - posts.x
					var right: float = prop.size.x - posts.z - plate.end.x
					(
						assert_float(minf(left, right))
						. override_failure_message("%s '%s' by its posts" % [where, prop.text])
						. is_greater_equal(POST_CLEAR)
					)
					(
						assert_float(left)
						. override_failure_message(
							"%s '%s': %.1f | %.1f" % [where, prop.text, left, right]
						)
						. is_equal_approx(right, 1.0)
					)
					var middle: float = prop.global_position.y + prop.plate_rect().get_center().y
					if line < 0.0:
						line = middle
					(
						assert_float(middle)
						. override_failure_message(where + " " + prop.text)
						. is_equal_approx(line, 1.0)
					)
				if store.market:
					continue
				for tag: Node in store.deck_goods.strip.find_children("*", "Button", true, false):
					var middle: float = (tag as Control).get_global_rect().get_center().y
					(
						assert_float(middle)
						. override_failure_message("%s tag '%s'" % [where, (tag as Button).text])
						. is_equal_approx(line, 1.0)
					)


## Two sizes of price tag, not four: the large (a stall's card, a Directive) one height and
## one type size, the small (the counter, the shelf's deck cards) the same; and on each the
## words stand in the middle of its green face, in both shops at every text size on both
## windows.
func test_tags_come_in_two_sizes_with_their_words_on_the_face() -> void:
	var face: Vector2 = RoomKit.ROOM.tag_face
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			for screen_id: String in [ScreenId.STORE, ScreenId.BLACK_MARKET]:
				var store: StoreScreen = await _open(level, screen, COUNTS[1], screen_id)
				var where: String = "%s text %d %s" % [screen_id, level, screen]
				var kinds: Dictionary[bool, Array] = {true: [], false: []}
				for found: Node in store.find_children("*", "Button", true, false):
					var tag: Button = found
					var box: StyleBox = tag.get_theme_stylebox("normal")
					if not (box is RoomBox and (box as RoomBox).shows(RoomParts.TAG)):
						continue
					if not tag.is_visible_in_tree():
						continue
					var large: bool = is_equal_approx(
						box.content_margin_top, RoomKit.ROOM.tag_inset.y
					)
					kinds[large].append(tag)
					var rect: Rect2 = tag.get_global_rect()
					var middle: float = (
						rect.position.x
						+ (face.x * rect.size.y + rect.size.x - face.y * rect.size.y) / 2.0
					)
					var words: Rect2 = _printed(tag)
					(
						assert_float(words.get_center().x)
						. override_failure_message(
							"%s '%s' %s: words %s" % [where, tag.text, rect, words]
						)
						. is_equal_approx(middle, 1.5)
					)
				for large: bool in kinds:
					var tags: Array = kinds[large]
					for tag: Button in tags:
						var first: Button = tags[0]
						var named: String = (
							"%s large %s '%s' against '%s'" % [where, large, tag.text, first.text]
						)
						assert_float(tag.size.y).override_failure_message(named).is_equal_approx(
							first.size.y, 0.5
						)
						(
							assert_int(tag.get_theme_font_size("font_size"))
							. override_failure_message(named)
							. is_equal(first.get_theme_font_size("font_size"))
						)


## Where a button's words are printed on the screen, as its alignment sets them in the room
## its stylebox leaves.
func _printed(button: Button) -> Rect2:
	var font: Font = button.get_theme_font("font")
	var px: int = button.get_theme_font_size("font_size")
	var wide: float = font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var box: StyleBox = button.get_theme_stylebox("normal")
	var room: Rect2 = button.get_global_rect().grow_individual(
		-box.content_margin_left, 0.0, -box.content_margin_right, 0.0
	)
	var shares: Dictionary[HorizontalAlignment, float] = {
		HORIZONTAL_ALIGNMENT_LEFT: 0.0,
		HORIZONTAL_ALIGNMENT_CENTER: 0.5,
		HORIZONTAL_ALIGNMENT_RIGHT: 1.0,
	}
	var left: float = room.position.x + (room.size.x - wide) * shares[button.alignment]
	return Rect2(left, room.position.y, wide, room.size.y)


## The shelf's things stand one after another, none reaching over the next, at every text
## size on both windows, with the store staged as the walk's fullest frame stages it: the
## walk's "Reroll" lay 6 px over "Black market" at Largest.
func test_the_shelfs_things_do_not_overlap() -> void:
	var loop: RunLoop = _app.controller.run_loop()
	loop.state.inventory.consumables.assign(TableWorstCase.longest_campaigns(_app))
	loop.state.rationed = true
	var cut: Array[String] = loop.visit.shop.stock().slice(0, loop.visit.shop.slot_count())
	loop.visit.shop.stock_with(cut, ["on_combined_brigades", "on_launching_satellites"])
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			var store: StoreScreen = await _open(level, screen, COUNTS[2])
			var end: float = -INF
			for child: Node in store.shelf.row.get_children():
				var thing: Control = child as Control
				if not thing.visible:
					continue
				var box: Rect2 = thing.get_global_rect()
				var seen: String = (
					"text %d %s: %s at %s, the last ended at %.1f"
					% [level, screen, thing.name, box, end]
				)
				assert_float(box.position.x).override_failure_message(seen).is_greater_equal(
					end - 0.5
				)
				end = box.end.x
