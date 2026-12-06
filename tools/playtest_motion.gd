extends WalkBase
## The desk's motions as frames held at fixed points of their clocks (ADR 0046's amendment
## of 2026-12-05), since the lead reads motion from held frames: each control's motion,
## then each toy at its furthest point. Every thing is put back at rest after. A held
## frame is a moment in motion, so it is a snap, not read for layout: type drawn small as
## the booklet grows is the motion, not a fault.
## Development only; tools/ never ships.

## Each control's motion, by the frames' name: the control, the motion and the points of
## its clock held.
const CONTROLS: Array[Array] = [
	["stamp", "play", ThingMotion.Kind.STAMP, [ThingMotion.STAMP_TOP, 0.36, 0.6]],
	["mug", "pass_turn", ThingMotion.Kind.MUG, [0.15, 0.5, 1.0]],
	["glasses", "hint", ThingMotion.Kind.SPECTACLES, [0.0, 1.0]],
	["tile", "sort", ThingMotion.Kind.TILE, [0.0, 0.5, 1.0]],
]
## Where each toy's motion reaches furthest, as a share of its clock.
const FURTHEST: Dictionary[ThingMotion.Kind, float] = {
	ThingMotion.Kind.ROCK: 0.125,
	ThingMotion.Kind.TAP: 0.25,
	ThingMotion.Kind.SQUEEZE: 0.5,
	ThingMotion.Kind.RATTLE: 0.083,
	ThingMotion.Kind.LEAF: 0.5,
	ThingMotion.Kind.RIFFLE: 0.083,
}


## Every motion's frames, the controls' and then the toys'.
func frames(table: Node) -> void:
	var actions: Object = table.get("actions")
	# Nothing is hovered or focused, so each thing ends on the face it rests with.
	(table as Control).get_viewport().gui_release_focus()
	await _mouse_move(Vector2(60, 1040), 0)
	for row: Array in CONTROLS:
		var thing: Object = actions.get(row[1])
		var points: Array = row[3]
		# The tile's frames are a real turn: the old face at rest, on edge, the new face
		# with its label naming the new sort. The sort is turned on round to where it was.
		var turns: int = HandView.SORT_KEYS.size() if row[2] == ThingMotion.Kind.TILE else 0
		if turns > 0:
			await _turn_sort(table, thing)
		for index: int in points.size():
			await _hold(thing, row[2], float(points[index]), "table_%s_%d" % [row[0], index])
		for _turn: int in turns - 1:
			await _turn_sort(table, thing)
		await _hold(thing, row[2], 0.0 if ThingMotion.is_held(row[2]) else 1.0, "")
	await _booklet_frames(table, actions.get("rules"))
	var hud: Object = member(table, "hud")
	var menu: Object = hud.get("menu")
	await _hold(menu, ThingMotion.Kind.KEYS, ThingMotion.KEYS_FURTHEST, "table_keys_0")
	await _hold(menu, ThingMotion.Kind.KEYS, 0.375, "table_keys_1")
	await _hold(menu, ThingMotion.Kind.KEYS, 1.0, "")
	await _toy_frames(table)


## Turns the hand's sort once by the tile's press; MISS when the sort does not change.
func _turn_sort(table: Node, tile: Object) -> void:
	var hand: Object = member(table, "hand_view")
	var mode: int = int(hand.get("sort_mode"))
	tile.emit_signal("pressed")
	await _frames(2)
	_expect(int(hand.get("sort_mode")) != mode, "SORT TILE DID NOT TURN THE SORT")


## Holds thing's motion at share t of its clock and photographs it as named, if named.
func _hold(thing: Object, kind: ThingMotion.Kind, t: float, named: String) -> void:
	var mover: ThingMover = thing.get("mover")
	mover.at(kind, t)
	await _frames(3)
	if not named.is_empty():
		await _snap(named)


## The booklet's cover lifting as the spread grows out of it: shut, half out, open.
func _booklet_frames(table: Node, rules: Object) -> void:
	var sheet: Object = member(table, "cheat_sheet")
	var rise: BookletRise = sheet.get("rise")
	var mover: ThingMover = rules.get("mover")
	await _hold(rules, ThingMotion.Kind.BOOKLET, 0.0, "table_booklet_0")
	sheet.call("toggle", _controller())
	for share: float in [0.5, 1.0]:
		rise.stop()
		var at: Vector2 = (rules as Control).get_global_rect().get_center()
		rise.start_at(at - (sheet as Control).global_position)
		rise.at(share)
		mover.at(ThingMotion.Kind.BOOKLET, share)
		await _frames(3)
		await _snap("table_booklet_%d" % (1 if share < 1.0 else 2))
	sheet.set("visible", false)
	await _frames(3)
	mover.at(ThingMotion.Kind.BOOKLET, 0.0)


## Each toy at its furthest point, then back at rest.
func _toy_frames(table: Node) -> void:
	var toys: Array[DeskToy] = []
	var named: Array[String] = []
	var hud: Object = member(table, "hud")
	var desk: Object = member(table, "desk")
	var campaigns: Object = member(table, "campaigns")
	var tray: Object = campaigns.get("tray")
	var rack: Dictionary = hud.get("toys")
	for key: String in rack:
		toys.append(rack[key])
		named.append(key)
	for toy: DeskToy in desk.get("toys"):
		toys.append(toy)
		named.append("pencil")
	var weight: DeskToy = campaigns.get("paperweight")
	if weight != null and bool(tray.get("visible")):
		toys.append(weight)
		named.append("paperweight")
	for index: int in toys.size():
		var toy: DeskToy = toys[index]
		toy.at(FURTHEST[toy.kind])
		await _frames(3)
		await _snap("table_toy_%s" % named[index])
		toy.at(1.0)
	await _frames(3)


## The strip that says what the player is, held halfway through standing down as a card
## is chosen (ADR 0046), then let go with the choice cleared. Under reduced motion it is
## simply gone, and the frame shows that.
func strip_frame(table: Node, hand: Object) -> void:
	var cards: Array = hand.call("cards")
	var first: Object = cards[0]
	hand.call("select_only", [int(first.call("id"))] as Array[int])
	var desk: Object = table.get("desk")
	var standing: Tween = desk.call("standing")
	if standing != null:
		standing.pause()
		standing.custom_step(UiMotion.PRESETS.select / 2.0)
	await _snap("table_strip_standing_down")
	if standing != null:
		standing.play()
	hand.call("clear")
	await _frames(10)
