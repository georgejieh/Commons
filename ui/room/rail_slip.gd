class_name RailSlip
extends MarginContainer
## A slip of paper hung from a room's rail by a bulldog clip, sized to its content, such as
## a shop note or a count. Drawn by hang().

## Padding between the content and the paper's side edges (x) and foot (y), in pixels.
const PADDING: Vector2 = Vector2(16.0, 6.0)
## How far the clip's jaws overlap the top of the paper, in pixels.
const JAWS: float = 10.0

## Seed of the slip's wear.
var _which: int


func _init(content: Control, wear_seed: int) -> void:
	_which = wear_seed
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	add_theme_constant_override("margin_left", roundi(PADDING.x))
	add_theme_constant_override("margin_right", roundi(PADDING.x))
	add_theme_constant_override("margin_top", roundi(RoomKit.ROOM.slip_drop + JAWS))
	add_theme_constant_override("margin_bottom", roundi(PADDING.y))
	add_child(content)


## Draws a slip on `canvas` hanging below the rail line within `box`: shadow, paper and the
## clip over its top. `wear` and `wear_seed` set its wear. Returns the paper rectangle.
static func hang(canvas: CanvasItem, box: Rect2, wear: float, wear_seed: int) -> Rect2:
	var room: StoreRoom = RoomKit.ROOM
	var canvas_item: RID = canvas.get_canvas_item()
	var paper: Rect2 = RailSlip.paper_of(box)
	RoomShadow.draw(canvas_item, paper, RoomShadow.Kind.HANGS)
	DecreePaper.tag(canvas, paper, wear, wear_seed)
	clip(canvas_item, Vector2(paper.get_center().x, paper.position.y + JAWS), room.clip_height)
	return paper


## The paper rectangle of a slip hung in `box`, below the clip's drop.
static func paper_of(box: Rect2) -> Rect2:
	return box.grow_individual(0.0, -RoomKit.ROOM.slip_drop, 0.0, 0.0)


## Draws a bulldog clip `height` pixels high with the foot of its jaws at `foot`.
static func clip(canvas_item: RID, foot: Vector2, height: float) -> void:
	RoomKit.art(RoomParts.CLIP).draw_rect(canvas_item, clip_rect(foot, height), false)


## Rectangle of a bulldog clip `height` pixels high with the foot of its jaws at `foot`.
static func clip_rect(foot: Vector2, height: float) -> Rect2:
	var sprite: Texture2D = RoomKit.art(RoomParts.CLIP)
	var extent: Vector2 = Vector2(height * sprite.get_width() / sprite.get_height(), height)
	return Rect2(foot - Vector2(extent.x / 2.0, extent.y), extent)


func _draw() -> void:
	hang(self, Rect2(Vector2.ZERO, size), BowlGrime.wear(), _which)
