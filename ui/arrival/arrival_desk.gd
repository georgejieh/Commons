class_name ArrivalDesk
extends Control
## The desk the first-launch pages share: the table's desk, poster and glass in the lamp's
## light, with the household register open on the glass, the tray of name seals under it, the
## lot cup left of the book, the stamp on the wood where Play's stamp stands, the folded notice
## under the paperweight where the ledger lies, and the pencil in the register's gutter. Each
## page builds the same desk, so moving between them reads as staying at it.

## Layout and look of the register, its tray and the things around it.
const LAYOUT: RegisterLayout = preload("res://data/ui/register_layout.tres")
## Folder of the parts only this desk shows.
const PARTS: String = "res://data/ui/atlas/arrival/"

## Desks in the tree now; one page's desk enters as the last page's leaves.
static var _open: int = 0

## The register open on the glass.
var book: RegisterBook = RegisterBook.new()
## The tray of name seals under the register.
var tray: SealTray = SealTray.new(Surnames.offered())
## The lot cup: Random.
var cup: PropButton = ArrivalDesk._thing(
	RoomParts.LOT_CUP, RoomParts.LOT_CUP_DRAWN, "surname.random", PropButton.Opens.ON_PRESS
)
## The stamp on its pad: Confirm.
var stamp: PropButton = ArrivalDesk._thing(
	RoomParts.STAMP, RoomParts.STAMP_LIFTED, "surname.confirm", PropButton.Opens.ON_HOVER
)
## The folded notice under the paperweight: opens the content note again.
var slip: PropButton = ArrivalDesk._thing(
	RoomParts.NOTICE_SLIP, RoomParts.NOTICE_SLIP, "note.title", PropButton.Opens.ON_HOVER
)
## The stamp while it is carried to the register's line and back.
var carry: StampCarry = StampCarry.new()
## The content note, opened over the darkened desk.
var notice: NoticeSheet = NoticeSheet.new()
## The paperweight and the pencil, which answer a touch.
var toys: Array[DeskToy] = []
## The table's poster under the glass.
var poster: DeskPoster = DeskPoster.new(TableDesk.DESK)
## The sheet of glass everything on the desk but the stamp and the folded notice lies on.
var glass: DeskGlass = DeskGlass.new(TableDesk.DESK)

var _desk: DeskTop = TableDesk.DESK
var _atmosphere: TableAtmosphere = TableAtmosphere.new()
var _weight: TextureRect = RoomKit.thing(RoomParts.PAPERWEIGHT, TableDesk.DESK.weight_tall)
var _pencil: Control = Control.new()
## Pictures standing in for the cup, stamp and folded notice once they no longer take input.
var _stills: Dictionary[PropButton, TextureRect] = {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var backdrop: DeskBackdrop = DeskBackdrop.new(_desk)
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	TableDesk.place(self, poster, _desk.glass)
	add_child(_atmosphere)
	_atmosphere.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	TableDesk.place(self, glass, _desk.glass)
	for thing: Control in [book, tray, cup, stamp, slip, _weight, _pencil]:
		add_child(thing)
	stamp.set_thing_tall(_desk.stamp_tall)
	cup.set_thing_tall(LAYOUT.cup.z)
	slip.set_thing_tall(LAYOUT.slip.z)
	stamp.sets_down = true
	toys.append(DeskToy.make(_weight, ThingMotion.Kind.ROCK))
	_lay_pencil()
	add_child(carry)
	carry.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	carry.lifted.connect(func() -> void: book.sealed = true)
	carry.returned.connect(func() -> void: stamp.thing_away = false)
	add_child(notice)
	notice.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for prop: PropButton in props():
		prop.minimum_size_changed.connect(_lay)
	resized.connect(_lay)


func _enter_tree() -> void:
	_open += 1


func _exit_tree() -> void:
	_open -= 1
	if _open == 0:
		ArtStages.forget_parts(PARTS)


func _ready() -> void:
	# The room before the game: the lamp at its calm, and nobody watching yet.
	_atmosphere.eyes_material().set_shader_parameter("presence", 0.0)
	_lay()


## The cup, the stamp and the folded notice.
func props() -> Array[PropButton]:
	return [cup, stamp, slip]


## The paperweight on the folded notice, for tests.
func weight() -> Control:
	return _weight


## The pencil's holder in the register's gutter, for tests.
func pencil() -> Control:
	return _pencil


## Carries the stamp to the name's line, which shows its seal as the stamp lifts, and back to
## its pad.
func seal_name() -> void:
	stamp.thing_away = true
	carry.carry()


## Shows the cup, the stamp and the folded notice as things with no labels that take no
## input, as the desk is after registering.
func still() -> void:
	for prop: PropButton in props():
		var picture: TextureRect = TextureRect.new()
		picture.texture = prop.rest_face()
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(picture)
		move_child(picture, prop.get_index())
		_stills[prop] = picture
		prop.visible = false
	_lay()


## The picture standing in for `prop` once the desk is still, or null.
func still_of(prop: PropButton) -> TextureRect:
	return _stills.get(prop, null)


## Makes every control on the desk refuse the focus while `on`, so a sheet over it keeps it.
func hold_still(on: bool) -> void:
	for control: Control in [book.field, cup, stamp, slip] + tray.seals:
		control.focus_mode = Control.FOCUS_NONE if on else Control.FOCUS_ALL


func _lay() -> void:
	var centre: float = TableDesk.centre_x()
	book.position = Vector2(centre - LAYOUT.gutter, LAYOUT.book_top)
	var book_foot: float = book.position.y + book.painted().end.y
	tray.position = Vector2(
		centre - tray.painted().get_center().x,
		book_foot + LAYOUT.tray_gap - tray.painted().position.y
	)
	_stand(cup, LAYOUT.cup.x, LAYOUT.cup.y)
	_stand(stamp, TableDesk.stamp_column(), LAYOUT.stamp_foot)
	_stand(slip, LAYOUT.slip.x, LAYOUT.slip.y)
	# A label wider than its thing stays on the wood, clear of the glass's clips.
	for prop: PropButton in [stamp, slip]:
		prop.position.x = maxf(prop.position.x, _desk.glass.end.x + LAYOUT.wood_clear)
	var paper: Rect2 = slip.thing_rect()
	var weight_at: Vector2 = slip.position + paper.position + paper.size * LAYOUT.weight_on
	_weight.size = _weight.custom_minimum_size
	_weight.position = weight_at - _weight.size / 2.0
	_pencil.position = Vector2(centre, LAYOUT.pencil.x)
	_lay_carry()
	for prop: PropButton in _stills:
		var still_rect: Rect2 = prop.thing_rect()
		_stills[prop].position = prop.position + still_rect.position
		_stills[prop].size = still_rect.size


## Tells the carry where the lifted stamp stands over its pad and where the name's mark is.
func _lay_carry() -> void:
	var lifted: Vector2 = RoomKit.art(RoomParts.STAMP_LIFTED).get_size()
	var tall: float = stamp.thing_tall()
	var wide: float = tall * lifted.x / lifted.y
	var home: Rect2 = Rect2(
		stamp.position.x + (stamp.size.x - wide) / 2.0, stamp.position.y, wide, tall
	)
	var mark: Rect2 = book.name_mark()
	carry.lay(home, book.position + Vector2(mark.get_center().x, mark.end.y + LAYOUT.strike_under))


## Stands `prop` with its centre on column `centre` and its foot on row `foot`.
func _stand(prop: PropButton, centre: float, foot: float) -> void:
	prop.size = prop.get_combined_minimum_size()
	prop.position = Vector2(centre - prop.size.x / 2.0, foot - prop.thing_tall())


## Lays the pencil along the register's gutter, its point toward the desk's near edge.
func _lay_pencil() -> void:
	var picture: TextureRect = RoomKit.thing(RoomParts.PENCIL, 1.0)
	var shape: Vector2 = picture.texture.get_size()
	var long: float = LAYOUT.pencil.y
	picture.custom_minimum_size = Vector2(long, long * shape.y / shape.x)
	picture.size = picture.custom_minimum_size
	picture.pivot_offset = picture.size / 2.0
	picture.rotation = PI / 2.0
	picture.position = -picture.size / 2.0
	_pencil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pencil.add_child(picture)
	toys.append(DeskToy.make(picture, ThingMotion.Kind.TAP))


## A prop lying on the desk over its label `key`, which takes the focus and opens as `opens`.
static func _thing(
	rest: String, opened: String, key: String, opens: PropButton.Opens
) -> PropButton:
	var prop: PropButton = PropButton.new(rest, opened, opens, false, true)
	prop.text = TranslationServer.translate(key)
	prop.focus_mode = Control.FOCUS_ALL
	prop.foot_gap = TableDesk.DESK.thing_foot
	RoomKit.set_words([prop] as Array[Control], PropButton.WORDS_SIZE)
	return prop
