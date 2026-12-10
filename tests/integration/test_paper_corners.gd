extends GdUnitTestSuite
## Nothing made of paper or card on the table meets its edge in a ruler-straight square
## corner. Every card face, in the hand and on the pile, is printed on the one card stock,
## its corners cut round; every sheet drawn from the sheets' paper (the score's tickets, the
## audit slip, the brigade notice, the Cadre board's cards and every other) has its corner
## pixels clear; and a Campaign's leaflet is worn round at its corners. At every text size.

## A play staged on the pile, so its cards are drawn there.
const PLAY: int = 5
## How clear a corner pixel must be: the paper's colour does not show there.
const CLEAR: float = 0.05

var _app: App
var _was_size: Vector2i
## Each texture's corners already read, by its RID, so a big one is read once.
var _read: Dictionary[RID, String] = {}


func before_test() -> void:
	_was_size = get_tree().root.size
	AppKit.fresh_saves(self)
	Settings.set_value("reduced_motion", true)
	_app = AppKit.make(self)
	_app.new_run(3)


func after_test() -> void:
	Settings.set_value(TextSize.SETTING, 0)
	Settings.set_value("reduced_motion", false)
	get_tree().root.size = _was_size
	Saves.run_service().delete()


func test_every_card_and_sheet_on_the_table_has_its_corners_clear() -> void:
	var problems: PackedStringArray = []
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		var table: TableScreen = _app.show_screen(ScreenId.TABLE, true)
		await await_idle_frame()
		table.skip_events()
		var cards: Array[CardInstance] = TableWorstCase.cards(100).slice(0, PLAY)
		table.pile.show_play(cards, Vector2(TableDesk.left_line(), 200.0))
		await await_idle_frame()
		var views: Array[Node] = table.find_children("*", "CardView", true, false)
		var on_pile: int = 0
		for node: Node in views:
			var view: CardView = node as CardView
			on_pile += 1 if table.pile.is_ancestor_of(view) else 0
			var style: StyleBox = view.frame_panel.get_theme_stylebox("panel")
			_corners_clear(style, "size %d: card %s" % [level, view.get_path()], problems)
		assert_int(on_pile).is_equal(PLAY)
		var sheets: int = 0
		for node: Node in table.find_children("*", "Control", true, false):
			if node is CardView or (node as Control).get_parent() is CardView:
				continue
			var paper: StyleBoxTexture = _sheet_of(node as Control)
			if paper != null:
				sheets += 1
				_corners_clear(paper, "size %d: sheet %s" % [level, node.get_path()], problems)
		assert_int(sheets).is_greater(3)
	assert_array(problems).override_failure_message("\n".join(problems)).is_empty()


## The leaflet's outline leaves each corner of its box bare: the dog-eared one and the
## three worn round.
func test_a_leaflet_is_worn_round_at_its_corners() -> void:
	var canvas: Control = auto_free(Control.new())
	add_child(canvas)
	var rect: Rect2 = Rect2(0, 0, 116, 150)
	var corners: Array[Vector2] = [
		rect.position, Vector2(rect.end.x, 0), rect.end, Vector2(0, rect.end.y)
	]
	for worn: float in [0.0, 1.0]:
		var drawn: Array[PackedVector2Array] = []
		var draw: Callable = func() -> void:
			drawn.append(CampaignPaper.leaflet(canvas, rect, false, worn, 0, CampaignPaper.PAPER))
		canvas.draw.connect(draw)
		canvas.queue_redraw()
		await await_idle_frame()
		canvas.draw.disconnect(draw)
		assert_bool(drawn.is_empty()).is_false()
		var outline: PackedVector2Array = drawn[0]
		for corner: Vector2 in corners:
			var inside: Vector2 = corner + (rect.get_center() - corner).sign()
			(
				assert_bool(Geometry2D.is_point_in_polygon(inside, outline))
				. override_failure_message("worn %s: the corner at %s is square" % [worn, corner])
				. is_false()
			)


## The paper a panel draws from a texture, or null.
func _sheet_of(control: Control) -> StyleBoxTexture:
	if not (control is Panel or control is PanelContainer):
		return null
	var style: StyleBoxTexture = control.get_theme_stylebox("panel") as StyleBoxTexture
	return style if style != null and style.texture != null else null


## Each corner pixel of the paper the style draws is clear.
func _corners_clear(style: StyleBox, what: String, problems: PackedStringArray) -> void:
	var paper: StyleBoxTexture = style as StyleBoxTexture
	if paper == null:
		problems.append("%s: not printed on paper" % what)
		return
	var texture: Texture2D = Lighting.diffuse(paper.texture)
	var said: String = _read.get(texture.get_rid(), "")
	if not _read.has(texture.get_rid()):
		said = _corner_alphas(texture)
		_read[texture.get_rid()] = said
	if not said.is_empty():
		problems.append("%s: %s" % [what, said])


## What is wrong with a texture's corners, or "" when each corner pixel is clear and its
## middle is paper.
func _corner_alphas(texture: Texture2D) -> String:
	var image: Image = texture.get_image()
	if image == null or image.is_empty():
		return "its pixels cannot be read"
	if image.is_compressed():
		image.decompress()
	var last: Vector2i = image.get_size() - Vector2i.ONE
	var alphas: Array[float] = []
	for at: Vector2i in [Vector2i.ZERO, Vector2i(last.x, 0), last, Vector2i(0, last.y)]:
		alphas.append(image.get_pixelv(at).a)
	if alphas.max() > CLEAR or image.get_pixelv(Vector2i(Vector2(last) * 0.5)).a < 0.9:
		return "corner alphas %s on %s" % [alphas, texture.resource_path]
	return ""
