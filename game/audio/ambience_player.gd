class_name AmbiencePlayer
extends Node
## Looping ambience beds on the Ambience bus, owned by the Audio autoload as Audio.ambience.
## Each bed's gain eases toward the weight the dread layers give it; a bed at zero is paused.
## Silent until follow() is first called, and while the score's `plays` is off.

## The ambience score: the beds to loop, their gains, and the fade, duck and hush timings.
const SCORE: AmbienceScore = preload("res://data/audio/ambience_score.tres")

## Whether the beds sound at all, copied from the score. When false, follow() does nothing.
var plays: bool = SCORE.plays

var _players: Array[AudioStreamPlayer] = []
var _gains: PackedFloat32Array = []
var _targets: PackedFloat32Array = []
var _hushed: Array[bool] = []
# Duck (under hero effects) and hush (after the player's play): level 0 to 1, and the
# seconds each is still held.
var _duck: float = 1.0
var _duck_floor: float = 1.0
var _duck_wait: float = 0.0
var _hush: float = 1.0
var _hush_wait: float = 0.0


## Target gain of `bed`: the highest shown weight among the layers that list it, 0 to 1.
static func gain_for(
	bed: AmbienceBed, board: BoardState, layers: Array[HorrorLayer], intensity: float
) -> float:
	var gain: float = 0.0
	for index: int in layers.size():
		if layers[index].audio_stems.has(bed.id):
			gain = maxf(gain, HorrorLayer.along(bed.response, board.shown(index, intensity)))
	return clampf(gain, 0.0, 1.0)


## Moves `value` one frame toward `low` over `attack` seconds while held, else back to 1
## over `release` seconds.
static func dip(
	value: float, low: float, held: bool, attack: float, release: float, delta: float
) -> float:
	var seconds: float = attack if held else release
	return move_toward(value, low if held else 1.0, delta * (1.0 - low) / maxf(seconds, 0.001))


func _init() -> void:
	_duck_floor = db_to_linear(SCORE.duck_db)
	for bed: AmbienceBed in SCORE.beds:
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.stream = bed.stream
		player.bus = AudioMixer.BUS_AMBIENCE
		player.volume_db = AudioMixer.SILENT_DB
		add_child(player)
		_players.append(player)
		_hushed.append(SCORE.hush_beds.has(bed.id))
	_gains.resize(SCORE.beds.size())
	_targets.resize(SCORE.beds.size())


func _process(delta: float) -> void:
	var step: float = delta / maxf(SCORE.fade_seconds, 0.01)
	for index: int in _gains.size():
		_gains[index] = move_toward(_gains[index], _targets[index], step)
	_duck_wait = maxf(_duck_wait - delta, 0.0)
	_duck = AmbiencePlayer.dip(
		_duck,
		_duck_floor,
		_duck_wait > 0.0,
		SCORE.duck_attack_seconds,
		SCORE.duck_release_seconds,
		delta
	)
	_hush_wait = maxf(_hush_wait - delta, 0.0)
	_hush = AmbiencePlayer.dip(
		_hush, 0.0, _hush_wait > 0.0, SCORE.hush_attack_seconds, SCORE.hush_release_seconds, delta
	)
	for index: int in _players.size():
		_sound(_players[index], _level(index), SCORE.beds[index].volume_db)


## Sets each bed's target gain from the dread layers' shown weights. Does nothing while
## `plays` is false.
func follow(board: BoardState, layers: Array[HorrorLayer], intensity: float) -> void:
	if not plays:
		return
	for index: int in SCORE.beds.size():
		_targets[index] = AmbiencePlayer.gain_for(SCORE.beds[index], board, layers, intensity)


## Fades every bed out.
func silence() -> void:
	_targets.fill(0.0)


## Lowers the beds while the effect `event_name` plays, if the score lists it.
func duck_for(event_name: String) -> void:
	if SCORE.duck_events.has(event_name):
		_duck_wait = SCORE.duck_hold_seconds + SCORE.duck_attack_seconds


## Mutes the score's hush beds for a moment, as the crowd stops when the player plays.
func hush() -> void:
	_hush_wait = SCORE.hush_hold_seconds + SCORE.hush_attack_seconds


## Gain of a bed, 0 to 1, before duck and hush; -1 for an unknown bed. For tests.
func bed_gain(bed_id: String) -> float:
	var index: int = SCORE.beds.find(SCORE.bed(bed_id))
	return _gains[index] if index >= 0 else -1.0


## Current level of a bed, 0 to 1, including duck and hush. For tests.
func bed_level(bed_id: String) -> float:
	var index: int = SCORE.beds.find(SCORE.bed(bed_id))
	return _level(index) if index >= 0 else 0.0


func _level(index: int) -> float:
	return _gains[index] * _duck * (_hush if _hushed[index] else 1.0)


# Pauses at level zero so a silent loop is not mixed.
func _sound(player: AudioStreamPlayer, level: float, volume_db: float) -> void:
	if level <= 0.0:
		if player.playing:
			player.stream_paused = true
		return
	player.volume_db = maxf(volume_db + linear_to_db(level), AudioMixer.SILENT_DB)
	if player.stream_paused:
		player.stream_paused = false
	elif not player.playing:
		player.play()
