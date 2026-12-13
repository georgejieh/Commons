class_name AudioMixer
extends Node
## The Audio autoload: creates the audio buses, applies their volume settings, and plays
## named sound effects. Every button click is played here.

## Bus the music plays on.
const BUS_MUSIC: String = "Music"
## Bus the sound effects play on.
const BUS_EFFECTS: String = "Effects"
## Bus the villagers' voices play on.
const BUS_VOICE: String = "Voice"
## Bus the ambience beds play on. It has no volume setting; it sends to Effects.
const BUS_AMBIENCE: String = "Ambience"
## Each bus that has a volume setting, mapped to the key of that setting.
const BUSES: Dictionary[String, String] = {
	BUS_MUSIC: "music_volume", BUS_EFFECTS: "effects_volume", BUS_VOICE: "voice_volume"
}
## Volume in decibels used for a gain of zero instead of minus infinity.
const SILENT_DB: float = -80.0
## Sound name every button plays when pressed.
const CLICK: String = "button_click"
## Minimum milliseconds since the last effect before fill() plays a motion's sound.
const FILL_GUARD_MSEC: int = 70

## Name of the last sound played. For tests.
var last_played: String = ""
## The music player.
var music: MusicPlayer = MusicPlayer.new()
## The villager voice player.
var voice: VoicePlayer = VoicePlayer.new()
## The sound effect player.
var effects: SfxPlayer = SfxPlayer.new()
## The ambience bed player.
var ambience: AmbiencePlayer = AmbiencePlayer.new()
## Name of the last motion sound played by fill(). For tests.
var last_filled: String = ""
var _click: Callable = play.bind(CLICK)
var _played_msec: int = -FILL_GUARD_MSEC


func _init() -> void:
	add_child(music)
	add_child(voice)
	add_child(effects)
	add_child(ambience)


func _ready() -> void:
	ensure_buses()
	Settings.changed.connect(_on_setting_changed)
	for bus: String in BUSES:
		_apply_volume(bus)
	get_tree().node_added.connect(_on_node_added)


## Creates any missing bus (the Ambience bus sends to Effects and is ducked by the Voice
## bus) and adds a limiter on Master.
func ensure_buses() -> void:
	for bus: String in BUSES:
		_ensure_bus(bus, "Master")
	if _ensure_bus(BUS_AMBIENCE, BUS_EFFECTS):
		var index: int = AudioServer.get_bus_index(BUS_AMBIENCE)
		AudioServer.add_bus_effect(index, AmbiencePlayer.SCORE.voice_duck(BUS_VOICE))
	# Keeps the summed sounds from clipping on Master.
	for effect: int in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, effect) is AudioEffectHardLimiter:
			return
	AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())


func _apply_volume(bus: String) -> void:
	var linear: float = float(Settings.value(BUSES[bus]))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus), linear_to_db(linear))


func _on_setting_changed(key: String) -> void:
	for bus: String in BUSES:
		if BUSES[bus] == key:
			_apply_volume(bus)


## Plays the sound `event_name`, shifted by `semitones`. A name with no sound is silent.
func play(event_name: String, semitones: float = 0.0) -> void:
	last_played = event_name
	ambience.duck_for(event_name)
	_sounded(effects.play(event_name, semitones))


## Plays a motion's sound at the end of the frame, unless another effect started recently
## or in the same frame, so an event that has its own sound keeps only that one.
func fill(event_name: String) -> void:
	_fill_now.call_deferred(event_name)


func _fill_now(event_name: String) -> void:
	if Time.get_ticks_msec() - _played_msec < FILL_GUARD_MSEC:
		return
	last_filled = event_name
	_sounded(effects.play(event_name))


func _sounded(played: bool) -> void:
	if played:
		_played_msec = Time.get_ticks_msec()


# Adds bus `bus` sending to `send` unless it exists; returns true when added. It is added
# last because a bus can only send to an earlier one.
static func _ensure_bus(bus: String, send: String) -> bool:
	if AudioServer.get_bus_index(bus) != -1:
		return false
	AudioServer.add_bus()
	var index: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, bus)
	AudioServer.set_bus_send(index, send)
	return true


# Connects the click sound to every button added to the tree.
func _on_node_added(node: Node) -> void:
	var button: BaseButton = node as BaseButton
	if button != null and not button.pressed.is_connected(_click):
		button.pressed.connect(_click)
