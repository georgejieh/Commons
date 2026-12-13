class_name VoiceProfile
extends Resource
## One villager voice: the numbers its letter bank is rendered from by formant synthesis
## (`tools/voice_proto/render_bank.py`). No text-to-speech and no recordings.

## Base pitch in Hz.
@export var pitch: float = 140.0
## Formant scale: below 1 sounds larger and darker, above 1 smaller and brighter.
@export var tone: float = 1.0
## Speaking rate in syllables per second; the renderer plays about 2.6 letters per syllable.
@export var pace: float = 5.0
## 0 is a clean voice, 1 a rough one.
@export_range(0.0, 1.0) var roughness: float = 0.1
## Multiplier playback applies to the rendered letters' pitch; 1 plays the voice as its bank was
## rendered. A voice that has drifted across generations carries its shift here. Never saved.
var playback_pitch: float = 1.0
