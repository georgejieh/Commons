class_name Arrival
extends RefCounted
## Runs the first-launch tutorial (the arrival), offered when no profile save exists. It
## starts the tutorial run and follows its screens. Finishing or skipping writes the profile's
## first save; quitting part-way writes nothing. It also decides when one-time tooltips show.

## The screens the tutorial plays on, including those its menu opens over the table.
const SCREENS: Array[String] = [
	ScreenId.TABLE,
	ScreenId.SET_SUMMARY,
	ScreenId.STORE,
	ScreenId.BLACK_MARKET,
	ScreenId.DOSSIER,
	ScreenId.ROUND_SUMMARY
]

## The surname chosen on the first-launch surname page, held until the tutorial's end or
## skip writes it with the profile's first save; empty before it is chosen.
var surname: String = ""
## The tutorial run under way, or null.
var director: TutorialDirector = null
## True when no profile save was on disk as the app started.
var first_launch: bool = false
## The overlay the tutorial plays on, which the app adds over its screens.
var layer: TutorialLayer = TutorialLayer.new()

var _app: App
## True while the tutorial plays again from the title.
var _replay: bool = false


func _init(app: App, is_first_launch: bool) -> void:
	_app = app
	first_launch = is_first_launch


## The screen after the content note: on first launch the surname page, then the Arrival
## page once a surname is chosen; otherwise the title. The surname page writes no profile.
func next_screen() -> String:
	if not first_launch:
		return ScreenId.TITLE
	return ScreenId.SURNAME if surname.is_empty() else ScreenId.ARRIVAL


## True while the tutorial is running.
func is_running() -> bool:
	return director != null


## True when `action` may be taken now: always outside the tutorial, and during it only the
## current step's action, which is then counted as done. A refused action changes nothing.
func attempt(action: String, detail: Variant = null) -> bool:
	return director == null or director.attempt(action, detail)


## Starts the tutorial at the table; `replay` plays it again and ends at the title.
func start(replay: bool = false) -> void:
	_replay = replay
	KeptSeat.forget()
	_app.controller.start(RunStarter.tutorial())
	director = TutorialDirector.new()
	director.finished.connect(_on_finished)
	layer.attach(_app, director)
	_app.show_screen(ScreenId.TABLE, true)


## Skips the tutorial, from its page or its corner button once confirmed, and shows the title.
func skip() -> void:
	end()
	_remember()
	_app.show_screen(ScreenId.TITLE, true)


## Called when the app shows a screen: the tutorial follows it, or ends on a screen it does not use.
func shown(screen_id: String) -> void:
	if director == null:
		return
	if SCREENS.has(screen_id):
		layer.on_screen(screen_id)
	else:
		end()


## Drops the tutorial run; it was never saved, so nothing needs clearing.
func end() -> void:
	if director == null:
		return
	director = null
	layer.detach()
	_app.controller.drop()


## True when the one-time tooltip `tip_id` should show now: only in a full run (not the demo
## or the tutorial), and only while the profile has not seen it.
func tip_due(tip_id: String) -> bool:
	var controller: RunController = _app.controller
	if director != null or not controller.has_run() or not controller.seats.is_full_run():
		return false
	return not ProfileSeen.has(Saves.profile_service(), tip_id)


## Records in the profile that the tooltip `tip_id` was dismissed.
func tip_seen(tip_id: String) -> void:
	ProfileSeen.mark(Saves.profile_service(), tip_id)


func _on_finished() -> void:
	var replay: bool = _replay
	end()
	_remember()
	_app.show_screen(ScreenId.TITLE if replay else ScreenId.RUN_SETUP, true)


# Writes the profile's first save (tutorial seen, surname) on a first launch only.
func _remember() -> void:
	if _replay or not first_launch:
		return
	ProfileSeen.arrive(Saves.profile_service(), surname)
	first_launch = false
