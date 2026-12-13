class_name FileWatch
extends RefCounted
## Detects tampered figures for one controller, using SecondBook, SaveSeal and BaitLedger.
## The controller calls started or resumed, check before each command, sealed after it, and
## before_write and written around each run save. When acts() is true the true figures are
## restored and an entry is filed; otherwise it only logs one LOG_LINE line through `report`.

## Prefix of the line logged for a mismatch when the detectors do not act. The test script
## fails a run whose output contains it.
const LOG_LINE: String = "COMMONS FILE MISMATCH"
## Name under which an offence in the profile's seal is filed.
const PROFILE_FILE: String = "profile"
## Name under which an offence in the run save's seal is filed.
const RUN_FILE: String = "run"

## True in a release build. A test may set it, with a profile in a temporary folder, to see
## the detectors act.
var release: bool = FileMode.release_build()
## Receives each logged line; push_error is used when not set. A test that trips a detector
## sets it to keep the line out of the output.
var report: Callable = Callable()
## Entries filed this session, oldest first, for the notice.
var notices: Array[FileEntry] = []

var _book: SecondBook = SecondBook.new()
var _ledger: BaitLedger = null
var _saves: SaveService = null
var _profile: SaveService = null
# Lines already logged this session.
var _logged: Dictionary[String, bool] = {}


## Sets the saves the run on this controller will use, before anything writes them. The
## ledger is not checked until the run's first save or a load.
func attach(saves: SaveService, profile: SaveService) -> void:
	_saves = saves
	_profile = profile
	_ledger = null if saves == null else BaitLedger.new(saves.path())


## Called when a run begins: seals the book to the loop's figures.
func started(loop: RunLoop) -> void:
	_book.seal(loop)
	_check_profile(loop)


## Called when a loop is resumed from a save or handed over whole: seals the book to its
## figures, gives the ledger the save's numbers, and acts on anything the load found.
## Returns true when it changed the run, so the caller saves.
func resumed(loop: RunLoop, loaded: SaveLoad = null) -> bool:
	if _ledger != null:
		_ledger.remember(loaded)
	_book.seal(loop)
	if loaded != null and loaded.tampered:
		_seal_offence(loop, RUN_FILE, loaded.seal)
	return check(loop)


## Called before the controller handles a command: compares the book, reads the ledger and
## checks the profile's seal. Returns true when it changed the run. While a villager's play
## is being searched nothing can be corrected, so only the profile is checked.
func check(loop: RunLoop) -> bool:
	var changed: bool = false
	if loop.awaiting() == RunLoop.Awaiting.VILLAGER_SEARCH:
		_check_profile(loop)
		return false
	if _book.holds(loop):
		var found: Dictionary = _book.differences(loop.state)
		if not found.is_empty():
			changed = _book_offence(loop, found)
	if _ledger != null:
		_ledger.peek(_saves)
		var number: int = _ledger.take()
		if number != BaitLedger.NONE:
			changed = _bait_offence(loop, number) or changed
	_check_profile(loop)
	return changed


## Called after a command or anything else that changed the run: reseals the book.
func sealed(loop: RunLoop) -> void:
	_book.seal(loop)


## Called when the run is dropped: clears the book.
func dropped() -> void:
	_book.clear()


## Called before a run save is written: reads the ledger, so an unrecorded number is acted
## on at the next check. Returns the extras the save stores with `coupons`.
func before_write(coupons: int) -> Dictionary:
	if _ledger == null:
		return {}
	_ledger.peek(_saves)
	return _ledger.extras(coupons)


## Called after a run save is written with `extras`: writes the coupons to the ledger.
func written(extras: Dictionary) -> void:
	if _ledger == null or extras.is_empty():
		return
	var previous: Variant = extras[BaitLedger.BEFORE_KEY]
	_ledger.write(int(extras[BaitLedger.NUMBER_KEY]), int(previous))


## True when detectors act: a release build, in a full run with a profile to write.
func acts(loop: RunLoop) -> bool:
	return release and _profile != null and loop.state.identity.is_full()


func _check_profile(loop: RunLoop) -> void:
	if _profile == null:
		return
	var seal: String = _profile.take_tampered()
	if not seal.is_empty():
		_seal_offence(loop, PROFILE_FILE, seal)


# Figures changed outside the game: restores the true ones and reports what was found
# through the books command before the player's command continues.
func _book_offence(loop: RunLoop, found: Dictionary) -> bool:
	if not acts(loop):
		_log(FileEntry.BOOK, found)
		return false
	_book.restore(loop.state)
	var key: String = "%d:%s" % [loop.record.commands.size(), JSON.stringify(found, "", true)]
	_file(loop, FileEntry.BOOK, found, key)
	loop.player_books(found)
	return true


# The ledger holds a number the save does not: reports it as the household's coupons.
func _bait_offence(loop: RunLoop, number: int) -> bool:
	var found: Dictionary = {RunCorrections.COUPONS: number}
	# The offence key uses the number found and the number the save holds, so it is the
	# same in this session and after reloading the save.
	var held: Array[int] = _ledger.accepted()
	var saved: int = BaitLedger.NONE if held.is_empty() else held[0]
	# Accepted so the same number is not reported again before the ledger is rewritten.
	_ledger.accept(number)
	if not acts(loop):
		_log(FileEntry.BAIT, found)
		return false
	if number == loop.state.coupons:
		return false
	_file(loop, FileEntry.BAIT, found, "%d:%d" % [number, saved])
	loop.player_books(found)
	return true


# A save's seal was missing or wrong: files an entry and a notice; nothing to correct.
func _seal_offence(loop: RunLoop, file_name: String, seal: String) -> void:
	if not acts(loop):
		_log(FileEntry.SEAL, {file_name: seal})
		return
	if not _file(loop, FileEntry.SEAL, {}, "%s:%s" % [file_name, seal]):
		return
	var notice: RunEvent = RunEvent.new(
		RunEvent.Type.BOOKS_CORRECTED, RunLoop.PLAYER, loop.state.books.corrections
	)
	notice.correction = BooksCorrection.new()
	loop.set_log.add(notice)


# Writes an entry keyed so the same offence is filed once. Returns true when it was new.
func _file(loop: RunLoop, detector: String, found: Dictionary, detail: String) -> bool:
	var state: RunState = loop.state
	var entry: FileEntry = FileEntry.new()
	entry.detector = detector
	entry.run_id = state.identity.id
	entry.generation = state.identity.generation
	entry.year = state.year
	entry.quota = ProfileCommits.quota_number(state)
	var kept: Dictionary = RunCorrections.clamped(
		found, RunDefaults.PARAMS, RunDefaults.RESENTMENT, RunBooks.DEFAULT_PARAMS
	)
	for figure: String in kept:
		var value: Variant = kept[figure]
		entry.figures[figure] = (
			RunState.float_from_text(value) if value is String else float(value)
		)
	entry.key = "%s:%s:%s" % [detector, state.identity.id, detail]
	if ProfileFile.add(_profile, entry) != OK:
		return false
	notices.append(entry)
	return true


# Logs each offence once, so a broken file is not reported on every command.
func _log(detector: String, found: Dictionary) -> void:
	var line: String = "%s: %s %s" % [LOG_LINE, detector, JSON.stringify(found, "", true)]
	if _logged.has(line):
		return
	_logged[line] = true
	if report.is_valid():
		report.call(line)
	else:
		push_error(line)
