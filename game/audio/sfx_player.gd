class_name SfxPlayer
extends Node
## Plays sound effects on the Effects bus, owned by the Audio autoload as Audio.effects.
## Takes of a sound play round-robin, each on its own player, with the pitch varied by the
## cosmetic random stream.

## The bank of sound effects, each with its takes, volume, pitch spread and voices.
const BANK: SfxBank = preload("res://data/audio/sfx_bank.tres")

# The cosmetic stream is separate from any run's, so sound never changes a run's random state.
var _random: RandomStream = RandomStream.new(RandomStreams.derive_seed(0, RandomStreams.COSMETIC))
var _players: Dictionary[String, AudioStreamPlayer] = {}
var _next_take: Dictionary[String, int] = {}


## Plays the sound `id`, shifted by `semitones` from its own pitch. Returns false when the
## bank has no sound for it.
func play(id: String, semitones: float = 0.0) -> bool:
	var sound: SfxSound = BANK.sound(id)
	if sound == null or sound.streams.is_empty():
		return false
	var take: int = _next_take.get(id, 0)
	_next_take[id] = (take + 1) % sound.streams.size()
	var player: AudioStreamPlayer = _player_for(sound, take)
	var shift: float = (_random.next_float() * 2.0 - 1.0) * sound.pitch_semitones + semitones
	player.pitch_scale = pow(2.0, shift / 12.0)
	player.play()
	return true


## Index of the take the next play of `id` uses. For tests.
func next_take(id: String) -> int:
	return _next_take.get(id, 0)


func _player_for(sound: SfxSound, take: int) -> AudioStreamPlayer:
	var key: String = "%s:%d" % [sound.id, take]
	if _players.has(key):
		return _players[key]
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.stream = sound.streams[take]
	player.bus = AudioMixer.BUS_EFFECTS
	player.volume_db = sound.volume_db
	player.max_polyphony = maxi(sound.voices, 1)
	add_child(player)
	_players[key] = player
	return player
