extends GdUnitTestSuite
## The painted parts of a page built as a room (ADR 0044) are found once for the stage the
## art shows and held apart from the cache of Cadre pictures, so a visit to the store drops
## no Cadre picture, and a new stage brings that stage's parts.

const SEED: int = 4242

var _app: App


func before_test() -> void:
	AppKit.fresh_saves(self)
	_app = AppKit.make(self)
	_app.new_run(SEED)
	var driver: ControllerScript = ControllerScript.new()
	driver.play_to(self, _app.controller, RunController.AWAIT_SET_OVER)
	_app.controller.finish_set()


func after_test() -> void:
	ArtStages.stage_override = -1
	Saves.run_service().delete()


func test_opening_the_store_drops_no_cadre_picture() -> void:
	ArtStages.stage_override = 0
	var cache: ArtCache = ArtStages.pictures()
	cache.clear()
	var stock: Array[String] = _app.controller.store.store_stock()
	var other: String = ""
	for cadre_id: String in ScreenKit.ART.cadres.keys():
		if not stock.has(cadre_id):
			other = cadre_id
			break
	var held: String = ScreenKit.cadre_art(other).resource_path
	_app.show_screen(ScreenId.STORE, true)
	await await_idle_frame()
	await await_idle_frame()
	assert_bool(cache.holds(held)).is_true()
	assert_int(cache.held_count()).is_less_equal(1 + stock.size())


func test_a_part_is_found_once_for_a_stage_and_changes_with_it() -> void:
	var base: String = RoomKit.part(RoomParts.BELL).path
	ArtStages.stage_override = 0
	var cache: ArtCache = ArtStages.pictures()
	cache.clear()
	var early: Texture2D = RoomKit.art(RoomParts.BELL)
	assert_object(RoomKit.art(RoomParts.BELL)).is_same(early)
	assert_str(early.resource_path).is_not_equal(base)
	assert_int(cache.held_count()).is_equal(0)
	ArtStages.stage_override = BoardState.CORRUPTION_STAGES - 1
	assert_str(RoomKit.art(RoomParts.BELL).resource_path).is_equal(base)
	ArtStages.stage_override = 0
	assert_str(RoomKit.art(RoomParts.BELL).resource_path).is_equal(early.resource_path)
