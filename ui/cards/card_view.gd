class_name CardView
extends Control
## One card face composed from layers: frame, rank, suit, picture, enhancement mark, seal,
## owner stamp, wild ribbon, kitty tab and rank note. Parts come from CardArt.
## bind() is the only way to show a card; views come from CardPool and are reused.

## Emitted with the card's id when the card is clicked.
signal pressed(card_id: int)
## Emitted with the card's id when the pointer enters the card.
signal hovered(card_id: int)

## Suit indexes printed in red.
const RED_SUITS: Array[int] = [1, 3]
## Edge colour of a selection that is a legal play.
const ARMED: Color = Color("f2c94c")
## How far the card under the keyboard or pad cursor rises, in pixels.
const CURSOR_LIFT: float = 10.0
## Font size of a rank glyph.
const GLYPH_SIZE: int = 40
## Font size of a joker's word, smaller because it is longer than a rank glyph.
const JOKER_SIZE: int = 24
## Shader that tilts the card toward the pointer.
const TILT_SHADER: Shader = preload("res://shaders/card_tilt.gdshader")
## Card art every face is composed from, unless a view is given its own.
const ART: CardArt = preload("res://data/ui/card_art.tres")
## Position of a number card's faint suit, as left, top, right and bottom offsets.
const PIP_BOX: Vector4 = Vector4(46, 56, 112, 160)
## Inset of a picture card's art, as left, top, right and bottom offsets.
const ART_BOX: Vector4 = Vector4(5, 5, 115, 163)
## Size of the corner where a court card's art fades to card stock.
const FADE_SIZE: Vector2 = Vector2(92, 136)
## Size of that corner for a joker's word.
const JOKER_FADE_SIZE: Vector2 = Vector2(120, 78)
## Outline size around a picture card's rank, so it reads over any art.
const RANK_OUTLINE: int = 6
## Position of a stamp's chop: the foot of the left edge, inside the selection edge.
const CHOP_AT: Vector2 = Vector2(9, 128)
## Position of an enhancement's mark: down the left edge, under the suit pip.
const ENHANCEMENT_AT: Vector2 = Vector2(13, 92)
## Position of the enhancement's mark when a rank note shows, beside the chop.
const ENHANCEMENT_BY_NOTE: Vector2 = Vector2(40, 128)
## Position of the enhancement's mark on a wild card, right of the ribbon.
const ENHANCEMENT_BY_RIBBON: Vector2 = Vector2(16, 92)
## Left and right offsets of the rank note on an ordinary card.
const NOTE_SPAN: Vector2 = Vector2(8, 72)
## Left and right offsets of the rank note on a wild card: right of the ribbon and
## narrowed so the note leaves the next card's index visible.
const NOTE_SPAN_BY_RIBBON: Vector2 = Vector2(15, 61)
## Font size of the rank note.
const NOTE_SIZE: int = 18
## Height of the note's tag; the note grows with text size only as far as the tag holds it.
const NOTE_TALL: float = 26.0
## String keys of the rank names, indexed by rank.
const RANK_KEYS: PackedStringArray = [
	"card.rank.3",
	"card.rank.4",
	"card.rank.5",
	"card.rank.6",
	"card.rank.7",
	"card.rank.8",
	"card.rank.9",
	"card.rank.10",
	"card.rank.j",
	"card.rank.q",
	"card.rank.k",
	"card.rank.a",
	"card.rank.2",
	"card.rank.small_joker",
	"card.rank.big_joker",
]

## Replaces the card art when set; null uses the shipped art.
static var art_override: CardArt = null
## Shared tag style of the rank note.
static var _note_tag: StyleBoxFlat = null

## Id of the card shown, or -1 while the view is unbound.
var card_id: int = -1

## Hint tick in the card's corner.
var tick: HintTick = HintTick.new()
## Enhancement mark.
var badge: CardMark = CardMark.new(CardMark.Kind.MODEL)
## Owner stamp mark.
var chop: CardMark = CardMark.new(CardMark.Kind.STAMP)
## True while the keyboard or pad cursor is on the card.
var _cursor_on: bool = false
var _glow: RoomGlow = null
var _ribbon: WildRibbon = WildRibbon.new()
var _tab: KittyTab = KittyTab.new()

## Tweens created by tween(), so settle() can stop them.
var _tweens: Array[Tween] = []

## The card face panel.
@onready var frame_panel: Panel = $Frame
## Rank label in the corner.
@onready var rank_label: Label = $Frame/Rank
## Suit icon under the rank.
@onready var suit: TextureRect = $Frame/Suit
## The card's picture.
@onready var picture: TextureRect = $Frame/Picture
@onready var _index: TextureRect = $Frame/Index
@onready var _rank_note: Label = $Frame/RankNote
@onready var _enhancement: ColorRect = $Frame/Enhancement
@onready var _seal: Label = $Frame/Seal
@onready var _highlight: Panel = $Highlight


func _ready() -> void:
	frame_panel.add_theme_stylebox_override("panel", _card_stock())
	frame_panel.light_mask = Lighting.MASK
	var tilt: ShaderMaterial = ShaderMaterial.new()
	tilt.shader = TILT_SHADER
	frame_panel.material = tilt
	_glow = RoomGlow.behind(self, _glow_shape)
	_glow.lit_by = has_cursor
	_glow.hand_lit = false
	add_child(tick)
	_rank_note.add_theme_stylebox_override("normal", _rank_note_tag())
	_index.texture = CardStock.corner_fade()
	rank_label.add_theme_color_override("font_outline_color", ScreenKit.CARD_STOCK)
	for mark: CardMark in [chop, badge]:
		frame_panel.add_child(mark)
	frame_panel.add_child(_ribbon)
	# Behind the face, so only the part above the card's top edge shows.
	add_child(_tab)
	move_child(_tab, frame_panel.get_index())
	chop.position = CHOP_AT
	badge.position = ENHANCEMENT_AT


## The card art in use.
static func parts() -> CardArt:
	return art_override if art_override != null else ART


## Creates a tween on this view that settle() can stop.
func tween() -> Tween:
	var new_tween: Tween = create_tween()
	_tweens.append(new_tween)
	return new_tween


## Stops every tween and resets the view: full size, upright, opaque, pivot at bottom middle.
func settle() -> void:
	for running: Tween in _tweens:
		if running != null and running.is_valid():
			running.kill()
	_tweens.clear()
	scale = Vector2.ONE
	rotation = 0.0
	modulate = Color.WHITE
	pivot_offset = Vector2(size.x / 2.0, size.y)
	z_index = 0


## Shows `card`, or hides the view when it is null.
func bind(card: CardInstance) -> void:
	settle()
	visible = card != null
	if card == null:
		card_id = -1
		return
	card_id = card.id()
	var rank: int = card.base_rank()
	rank_label.text = tr(RANK_KEYS[rank])
	var is_joker: bool = rank >= Ranks.SMALL_JOKER
	rank_label.add_theme_font_size_override("font_size", JOKER_SIZE if is_joker else GLYPH_SIZE)
	var art: CardArt = parts()
	suit.visible = not is_joker
	if not is_joker:
		suit.texture = ArtStages.resolve(art.suits[card.suit()])
	picture.texture = ArtStages.resolve(art.picture(rank, card.suit()))
	var is_pip: bool = rank < Ranks.JACK or (rank > Ranks.KING and not is_joker)
	picture.modulate.a = art.pip_alpha if is_pip else 1.0
	_lay_out_face(is_pip, is_joker)
	var is_red: bool = rank == Ranks.BIG_JOKER or (not is_joker and RED_SUITS.has(card.suit()))
	rank_label.add_theme_color_override("font_color", ScreenKit.RED if is_red else ScreenKit.INK)
	var enhancement: String = card.enhancement_id()
	var has_mark: bool = CardMark.draws(enhancement)
	_enhancement.visible = enhancement != CardInstance.NO_ID and not has_mark
	badge.visible = has_mark
	if has_mark and badge.kind != CardMark.KINDS[enhancement]:
		badge.kind = CardMark.KINDS[enhancement]
		badge.queue_redraw()
	_seal.visible = card.seal_id() != CardInstance.NO_ID
	chop.visible = card.owner_stamp() != CardInstance.NO_OWNER
	_ribbon.show_on(false)
	set_kitty(false)
	set_rank_note("")
	set_marked(false, false)


## Shows `text` in the rank note, such as "as 3", or hides the note when it is empty.
func set_rank_note(text: String) -> void:
	_rank_note.text = text
	_rank_note.visible = not text.is_empty()
	_place_marks()
	_rank_note.add_theme_font_size_override("font_size", _note_size(text))


## Shows "as <rank>" in the rank note.
func set_rank_as(rank: int) -> void:
	set_rank_note(tr("card.rank_as").format({"rank": tr(RANK_KEYS[rank])}))


func _note_size(text: String) -> int:
	var font: Font = _rank_note.get_theme_font("font")
	var note_width: float = _rank_note.offset_right - _rank_note.offset_left
	var note_height: float = maxf(NOTE_TALL, font.get_height(NOTE_SIZE))
	var fits: Callable = func(font_size: int) -> bool:
		var line: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		return line.x <= note_width and font.get_height(font_size) <= note_height
	return TextSize.fit(NOTE_SIZE, NOTE_SIZE, fits)


## Text of the rank note, or "" when it is hidden.
func rank_note() -> String:
	return _rank_note.text if _rank_note.visible else ""


## Shows or hides the wild ribbon.
func set_wild(on: bool) -> void:
	if on == _ribbon.visible:
		return
	_ribbon.show_on(on, card_id)
	_place_marks()


## Shows or hides the KITTY tab behind the card, marking a card taken from the kitty.
func set_kitty(on: bool) -> void:
	if on != _tab.visible:
		_tab.show_on(on, card_id)


## True while the kitty tab shows.
func shows_kitty() -> bool:
	return _tab.visible


## The kitty tab.
func kitty_tab() -> KittyTab:
	return _tab


## True while the wild ribbon shows.
func shows_wild() -> bool:
	return _ribbon.visible


## The ribbon's rectangle in card pixels.
func ribbon_rect() -> Rect2:
	return Rect2(_ribbon.position, _ribbon.size)


## Positions the enhancement mark and rank note so they avoid each other and the ribbon.
func _place_marks() -> void:
	var span: Vector2 = NOTE_SPAN_BY_RIBBON if _ribbon.visible else NOTE_SPAN
	_rank_note.offset_left = span.x
	_rank_note.offset_right = span.y
	if _rank_note.visible:
		badge.position = ENHANCEMENT_BY_NOTE
	else:
		badge.position = ENHANCEMENT_BY_RIBBON if _ribbon.visible else ENHANCEMENT_AT


## True while the stamp's chop shows.
func shows_stamp() -> bool:
	return chop.visible


## Id of the enhancement whose mark shows, or CardInstance.NO_ID for none.
func shown_enhancement() -> String:
	if not badge.visible:
		return CardInstance.NO_ID
	return CardMark.KINDS.find_key(badge.kind)


## True when the face is a picture card, with art over the whole face and a corner index.
func is_picture_card() -> bool:
	return _index.visible


## A number card (`is_pip`) shows a faint suit; a picture card's art fills the face, with
## the rank and suit on a paper index.
func _lay_out_face(is_pip: bool, is_joker: bool) -> void:
	var box: Vector4 = PIP_BOX if is_pip else ART_BOX
	picture.offset_left = box.x
	picture.offset_top = box.y
	picture.offset_right = box.z
	picture.offset_bottom = box.w
	picture.stretch_mode = (
		TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if is_pip
		else TextureRect.STRETCH_KEEP_ASPECT_COVERED
	)
	_index.visible = not is_pip
	rank_label.add_theme_constant_override("outline_size", 0 if is_pip else RANK_OUTLINE)
	_index.size = JOKER_FADE_SIZE if is_joker else FADE_SIZE


## The frame's lit, corner-cut card stock for the art at the current stage.
static func _card_stock() -> StyleBoxTexture:
	return CardStock.frame(ArtStages.resolve(parts().frame))


## The rank note's red tag.
static func _rank_note_tag() -> StyleBoxFlat:
	if _note_tag == null:
		_note_tag = StyleBoxFlat.new()
		_note_tag.bg_color = ScreenKit.SEAL
		_note_tag.set_corner_radius_all(4)
	return _note_tag


## Sets the card's highlight: a selected card gets a red edge, gold if `armed` (a legal
## play); a hinted card gets a gold edge and a tick, so a hint never relies on colour alone.
## `cursor` shows the keyboard or pad cursor glow behind the card.
func set_marked(selected: bool, hinted: bool, cursor: bool = false, armed: bool = false) -> void:
	_highlight.visible = selected or hinted
	_highlight.modulate = (ARMED if armed else ScreenKit.RED) if selected else ScreenKit.HINT
	if cursor != _cursor_on:
		_cursor_on = cursor
		_glow.queue_redraw()
	tick.show_on(hinted, card_id)


## True while the hint tick shows.
func shows_hint_tick() -> bool:
	return tick.visible


## The tick's rectangle in card pixels.
func hint_tick_rect() -> Rect2:
	return Rect2(tick.position, tick.size)


## True while the cursor glow shows behind the card.
func has_cursor() -> bool:
	return _cursor_on


## Draws the card's shape at `offset` for the cursor glow.
func _glow_shape(canvas_item: RID, offset: Vector2, color: Color) -> void:
	_card_stock().texture.draw_rect(canvas_item, Rect2(offset, size), false, color)


func _gui_input(event: InputEvent) -> void:
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null:
		_set_tilt(motion.position / size * 2.0 - Vector2.ONE)
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		pressed.emit(card_id)
		accept_event()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_ENTER:
		hovered.emit(card_id)
	elif what == NOTIFICATION_MOUSE_EXIT:
		_set_tilt(Vector2.ZERO)


func _set_tilt(tilt: Vector2) -> void:
	var tilt_material: ShaderMaterial = frame_panel.material as ShaderMaterial
	if tilt_material != null:
		tilt_material.set_shader_parameter("tilt", tilt.clamp(-Vector2.ONE, Vector2.ONE))
