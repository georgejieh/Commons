class_name RailSlip
extends MarginContainer
## A slip of village paper hung from a room's rail by a bulldog clip (ADR 0044), as tall as
## what is written on it needs: a shop's note, or a count. The Reforms in force are slips
## of the same paper, drawn by hang().

## Clear of the paper's edge, across and at its foot, in pixels.
const PADDING: Vector2 = Vector2(16.0, 6.0)
## How far the clip's jaws lie over the paper's top, in pixels.
const JAWS: float = 10.0

## The seed of the slip's wear.
var _which: int


func _init(content: Control, which: int) -> void:
	_which = which
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	add_theme_constant_override("margin_left", roundi(PADDING.x))
	add_theme_constant_override("margin_right", roundi(PADDING.x))
	add_theme_constant_override("margin_top", roundi(RoomKit.ROOM.slip_drop + JAWS))
	add_theme_constant_override("margin_bottom", roundi(PADDING.y))
	add_child(content)


## Draws a slip on canvas that hangs under the rail's line in the whole of box: its
## shadow, its paper and the clip over its top. Returns the paper.
static func hang(canvas: CanvasItem, box: Rect2, worn: float, which: int) -> Rect2:
	var room: StoreRoom = RoomKit.ROOM
	var to: RID = canvas.get_canvas_item()
	var paper: Rect2 = RailSlip.paper_of(box)
	RoomShadow.draw(to, paper, RoomShadow.Kind.HANGS)
	DecreePaper.tag(canvas, paper, worn, which)
	clip(to, Vector2(paper.get_center().x, paper.position.y + JAWS), room.clip_height)
	return paper


## The paper of a slip hung in box: under the clip's drop.
static func paper_of(box: Rect2) -> Rect2:
	return box.grow_individual(0.0, -RoomKit.ROOM.slip_drop, 0.0, 0.0)


## Draws a bulldog clip tall pixels high whose jaws' foot is at a point.
static func clip(to: RID, foot: Vector2, tall: float) -> void:
	RoomKit.art(RoomParts.CLIP).draw_rect(to, clip_rect(foot, tall), false)


## The box a bulldog clip tall pixels high takes with its jaws' foot at a point.
static func clip_rect(foot: Vector2, tall: float) -> Rect2:
	var sprite: Texture2D = RoomKit.art(RoomParts.CLIP)
	var extent: Vector2 = Vector2(tall * sprite.get_width() / sprite.get_height(), tall)
	return Rect2(foot - Vector2(extent.x / 2.0, extent.y), extent)


func _draw() -> void:
	hang(self, Rect2(Vector2.ZERO, size), BowlGrime.wear(), _which)
