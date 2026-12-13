extends RefCounted
## Finds layout faults on screen: clipped, off-screen, overflowing, overlapping or too small
## text. It only reads the tree and skips intended layouts such as dims, fans and slips.
## Each finding is reported once per run. Loaded at run time, so it names no ui/ class.

## Two texts overlap when their boxes share at least this many pixels in each direction.
const OVERLAP: float = 6.0
## A panel covers a text when it hides a share of the text between these bounds; less is a
## touch, and all of it means the text is hidden on purpose.
const COVERED: Vector2 = Vector2(0.12, 0.92)
## Smallest text size the game uses for text the player reads, from the data TextSize reads.
const LEAST_TYPE: int = SettingsStore.DEFAULTS.least_text_px
## A node with less alpha than this is fading in or hidden.
const FAINT: float = 0.35
## Minimum share of the screen a full-screen dim covers.
const CURTAIN: float = 0.95
## A panel covering at least this share of the screen is a sheet laid over the page.
const SHEET: float = 0.12
const SNIPPET: int = 28

var _seen: Dictionary[String, bool] = {}
## Transform of each control at `look()`, by instance ID; empty if `look()` was not called.
var _rest: Dictionary[int, Transform2D] = {}
var _screen: Rect2
## One entry per text and per panel, in draw order.
var _texts: Array[Dictionary] = []
var _papers: Array[Dictionary] = []
var _curtains: Array[int] = []
var _count: int = 0


## Records where every control is now, so `check()` can skip controls that moved since.
func look(root: Window) -> void:
	_rest.clear()
	for node: Node in root.find_children("*", "Control", true, false):
		var control: Control = node as Control
		_rest[control.get_instance_id()] = control.get_global_transform()


## Returns each new finding on the screen now, one line each.
func check(root: Window) -> PackedStringArray:
	_screen = Rect2(Vector2.ZERO, root.get_visible_rect().size)
	_texts.clear()
	_papers.clear()
	_curtains.clear()
	_count = 0
	for child: Node in root.get_children():
		_walk(child, 1.0, 0, 0, _screen.grow(4096.0), false, null)
	var found: PackedStringArray = []
	for text: Dictionary in _texts:
		_check_text(text, found)
	_check_pairs(found)
	_check_covered(found)
	return found


func _walk(
	node: Node, alpha: float, layer: int, z: int, clip: Rect2, clipped: bool, paper: Control
) -> void:
	if node is Window:
		return
	var canvas_layer: CanvasLayer = node as CanvasLayer
	if canvas_layer != null:
		if not canvas_layer.visible:
			return
		layer = canvas_layer.layer
		z = 0
	var item: CanvasItem = node as CanvasItem
	if item != null:
		if not item.visible:
			return
		alpha *= item.modulate.a
		z = (z if item.z_as_relative else 0) + item.z_index
	if alpha < FAINT:
		return
	_count += 1
	var control: Control = node as Control
	if control != null and _in_flight(control):
		return
	if control != null:
		# Draw order as one number: canvas layer, then z (offset by 4096, the engine's lowest
		# z, to stay positive), then tree order.
		var order: int = layer * 100000000 + (z + 4096) * 10000 + _count
		var box: Rect2 = LayoutMeasure.global_rect(control, Rect2(Vector2.ZERO, control.size))
		if _is_paper(control):
			paper = control
			_papers.append({"node": control, "box": box.intersection(clip), "order": order})
		elif _is_curtain(control, box):
			_curtains.append(order)
		if _has_text(control):
			(
				_texts
				. append(
					{
						"node": control,
						"box": LayoutMeasure.text_box(control).intersection(clip),
						"whole": LayoutMeasure.text_box(control),
						"order": order,
						"paper": paper,
						"clipped": clipped,
					}
				)
			)
		if control.clip_contents:
			clip = clip.intersection(box)
			clipped = true
	for child: Node in node.get_children():
		_walk(child, alpha, layer, z, clip, clipped, paper)


func _check_text(text: Dictionary, found: PackedStringArray) -> void:
	var control: Control = text["node"]
	var box: Rect2 = text["whole"]
	if box.size.x < 1.0 or box.size.y < 1.0:
		return
	var snippet: String = _said(control)
	if not bool(text["clipped"]) and not _screen.grow(LayoutMeasure.SLACK).encloses(box):
		_add(found, "OFFSCREEN", snippet, "%s leaves the screen %s" % [_at(box), _at(_screen)])
	var cut_detail: String = LayoutMeasure.cut(control)
	if not cut_detail.is_empty():
		_add(found, "CLIPPED", snippet, cut_detail)
	var paper: Control = text["paper"]
	if paper != null and not bool(text["clipped"]):
		var sheet: Rect2 = LayoutMeasure.global_rect(paper, Rect2(Vector2.ZERO, paper.size))
		if not sheet.grow(LayoutMeasure.SLACK).encloses(box):
			_add(found, "OFF-PAPER", snippet, "%s leaves its paper %s" % [_at(box), _at(sheet)])
	var type_px: float = LayoutMeasure.type_size(control)
	if type_px > 0.0 and type_px < float(LEAST_TYPE):
		_add(found, "SMALL", snippet, "%.1f px type" % type_px)


## Finds text drawn over other text: neither is an ancestor of the other and both are in
## front of the same dims.
func _check_pairs(found: PackedStringArray) -> void:
	for first: int in _texts.size():
		for second: int in range(first + 1, _texts.size()):
			var first_text: Dictionary = _texts[first]
			var second_text: Dictionary = _texts[second]
			var a: Control = first_text["node"]
			var b: Control = second_text["node"]
			if a.is_ancestor_of(b) or b.is_ancestor_of(a):
				continue
			if _shouted(a) or _shouted(b):
				continue
			if _level(first_text["order"]) != _level(second_text["order"]):
				continue
			# A text on its own panel hides what is under that panel; `_check_covered` handles it.
			if second_text["paper"] != first_text["paper"] and second_text["paper"] != null:
				if int(second_text["order"]) > int(first_text["order"]):
					continue
			if first_text["paper"] != second_text["paper"] and first_text["paper"] != null:
				if int(first_text["order"]) > int(second_text["order"]):
					continue
			var first_box: Rect2 = first_text["box"]
			var second_box: Rect2 = second_text["box"]
			var shared: Rect2 = first_box.intersection(second_box)
			if shared.size.x < OVERLAP or shared.size.y < OVERLAP:
				continue
			_add(found, "OVERLAP", _said(a), "over %s at %s" % [_said(b), _at(shared)])


## Finds text partly under a panel that is not its own and is drawn after it.
func _check_covered(found: PackedStringArray) -> void:
	for text: Dictionary in _texts:
		var control: Control = text["node"]
		var box: Rect2 = text["box"]
		var area: float = box.get_area()
		if area < 1.0:
			continue
		for paper: Dictionary in _papers:
			var sheet: Control = paper["node"]
			if int(paper["order"]) < int(text["order"]) or sheet == control:
				continue
			if sheet.is_ancestor_of(control) or control.is_ancestor_of(sheet):
				continue
			if _level(paper["order"]) != _level(text["order"]):
				continue
			if _is_sheet(paper["box"]) or _alike(sheet, text["paper"]):
				continue
			if _follows_row(sheet, control) or _over_its_word(sheet, control):
				continue
			if _one_fan(sheet, control):
				continue
			var hidden: float = box.intersection(paper["box"]).get_area() / area
			if hidden > COVERED.x and hidden < COVERED.y:
				var covering: String = _name(sheet)
				var share: int = roundi(hidden * 100.0)
				_add(found, "COVERED", _said(control), "%d%% under %s" % [share, covering])


## Returns true if the control's transform differs from `look()` or it did not exist then:
## it is still moving, rotating or scaling, and is judged once it rests.
func _in_flight(control: Control) -> bool:
	if _rest.is_empty():
		return false
	var id: int = control.get_instance_id()
	if not _rest.has(id):
		return true
	var rest_transform: Transform2D = _rest[id]
	return not rest_transform.is_equal_approx(control.get_global_transform())


## Returns true if `box` is a sheet laid over the page on purpose (rules, pause menu,
## claim); what it covers counts as behind a dim.
func _is_sheet(box: Rect2) -> bool:
	return box.get_area() >= _screen.get_area() * SHEET


## Returns true if `sheet` is a slip that explains a piece (via `anchor()`) and may overlap
## the row that piece is in, such as the cards beside the one explained. A slip that names
## its own row (via `row()`) may overlap that row instead.
static func _follows_row(sheet: Control, control: Control) -> bool:
	if not sheet.has_method("anchor"):
		return false
	var found: Variant = sheet.call("anchor")
	if not found is Control:
		return false
	var piece: Control = found
	var row: Node = piece.get_parent()
	if sheet.has_method("row"):
		var named: Variant = sheet.call("row")
		if named is Node:
			row = named
	return row != null and row.is_ancestor_of(control)


## Returns true if `sheet` is a slip opened from a word (its `source`) and may overlap the
## row of the panel that word is on, such as a card name over its rules or neighbouring
## cards. If that panel is as large as a sheet, only the word's own row counts.
func _over_its_word(sheet: Control, control: Control) -> bool:
	var found: Variant = sheet.get("source")
	if not found is Control:
		return false
	var source: Control = found
	var paper: Node = source
	while paper != null and not (paper is Control and _is_paper(paper as Control)):
		paper = paper.get_parent()
	var piece: Node = source
	if paper != null and not _is_sheet((paper as Control).get_global_rect()):
		piece = paper
	var row: Node = piece.get_parent()
	return row != null and (row == control or row.is_ancestor_of(control))


## Returns true if `control` is inside a shout (a node with `shout()`), which takes the
## whole screen for about a second; its words overlap the table on purpose.
static func _shouted(control: Control) -> bool:
	var node: Node = control
	while node != null:
		if node.has_method("shout"):
			return true
		node = node.get_parent()
	return false


## Returns true if `sheet` and `control` are in two sibling nodes of one script, such as two
## cards of one fan, which overlap on purpose.
static func _one_fan(sheet: Control, control: Control) -> bool:
	var holder: Node = sheet
	while holder.get_parent() != null and not holder.get_parent().is_ancestor_of(control):
		holder = holder.get_parent()
	var shared: Node = holder.get_parent()
	if shared == null:
		return false
	var other: Node = control
	while other.get_parent() != shared:
		other = other.get_parent()
	return holder.get_script() != null and holder.get_script() == other.get_script()


## Returns true if both panels use the same script and class, such as cards in a fan, which
## overlap on purpose.
static func _alike(sheet: Control, other: Control) -> bool:
	if other == null:
		return false
	return sheet.get_script() == other.get_script() and sheet.get_class() == other.get_class()


## Returns how many full-screen dims are drawn before `order`; only items at the same level
## are compared.
func _level(order: int) -> int:
	var level: int = 0
	for curtain: int in _curtains:
		if curtain < order:
			level += 1
	return level


func _add(found: PackedStringArray, kind: String, snippet: String, detail: String) -> void:
	var key: String = "%s|%s|%s" % [kind, snippet, detail.get_slice(" at ", 0)]
	if _seen.has(key):
		return
	_seen[key] = true
	found.append("%s %s: %s" % [kind, snippet, detail])


static func _has_text(control: Control) -> bool:
	var label: Label = control as Label
	if label != null:
		return not label.text.strip_edges().is_empty()
	var button: Button = control as Button
	if button != null:
		return not button.text.strip_edges().is_empty()
	var rich: RichTextLabel = control as RichTextLabel
	return rich != null and not rich.get_parsed_text().strip_edges().is_empty()


## Returns true if `control` is a panel with a visible background, which hides what is
## under it.
static func _is_paper(control: Control) -> bool:
	if not (control is PanelContainer or control is Panel):
		return false
	var style: StyleBox = control.get_theme_stylebox("panel")
	return style != null and not style is StyleBoxEmpty


## Returns true if `control` is a dim: a ColorRect with enough alpha that covers the game's
## canvas. It measures the canvas, not the window, because a window taller than the canvas
## (as in a headless run) leaves a band no page fills.
static func _is_curtain(control: Control, box: Rect2) -> bool:
	var rect: ColorRect = control as ColorRect
	if rect == null or rect.color.a < 0.2:
		return false
	var canvas: Rect2 = Rect2(Vector2.ZERO, _canvas_size())
	return box.intersection(canvas).get_area() >= canvas.get_area() * CURTAIN


## Returns the game's canvas size from the project settings.
static func _canvas_size() -> Vector2:
	return Vector2(
		ProjectSettings.get_setting("display/window/size/viewport_width"),
		ProjectSettings.get_setting("display/window/size/viewport_height")
	)


static func _said(control: Control) -> String:
	var text: String = ""
	if control is RichTextLabel:
		text = (control as RichTextLabel).get_parsed_text()
	else:
		text = str(control.get("text"))
	text = text.strip_edges().replace("\n", " / ")
	if text.length() > SNIPPET:
		text = text.left(SNIPPET) + "..."
	return '"%s"' % text


## Returns the control's script name, or its class, followed by its first label text.
static func _name(control: Control) -> String:
	var script: Script = control.get_script()
	var kind: String = control.get_class()
	if script != null:
		kind = script.resource_path.get_file().get_basename()
	for child: Node in control.find_children("*", "Label", true, false):
		var label: Label = child as Label
		if not label.text.strip_edges().is_empty():
			return "%s %s" % [kind, _said(label)]
	return kind


static func _at(rect: Rect2) -> String:
	return (
		"[%d,%d %dx%d]"
		% [
			roundi(rect.position.x),
			roundi(rect.position.y),
			roundi(rect.size.x),
			roundi(rect.size.y)
		]
	)
