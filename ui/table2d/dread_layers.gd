class_name DreadLayers
extends Node
## Applies the board's dread to the table. Each frame it writes the BoardState layer weights,
## scaled by the horror-intensity setting, into the shader materials, the set dressing and
## the slow effects (card-back eyes, hand tremble, roster). Flickers run on cooldowns and
## never under no-flash. It does not change anything the player reads.

## Emitted when a flicker fires, with its kind.
signal flickered(kind: FlickerDef.Kind)

## Default horror data for the layers and flickers.
const CONFIG: HorrorConfig = preload("res://data/horror/horror_config.tres")
## Seed for flicker timing, so the same play gets the same flickers.
const FLICKER_SEED: int = 9187
## Setting key for no-flash, which stops every flicker and the lamp's flutter.
const NO_FLASH_SETTING: String = "no_flash"
## Lamp flutter while no-flash is on.
const NO_FLASH_BREATHE: float = 0.0
## Lamp flutter amount when no-flash is off.
const DEFAULT_BREATHE: float = 0.05

## The horror layers in use; tests may set another before setup().
var config: HorrorConfig = CONFIG
## The eased dread weight per layer; created by setup().
var board: BoardState

## Tremble applied to the player's hand.
var tremble: HandTremble = null
## Shader materials the layers drive, by target name.
var materials: Dictionary[String, ShaderMaterial] = {}
## Set dressing drawn over the room.
var room_dressing: DreadDressing
var _seats: Array[SeatPanel] = []
## One entry per distinct material parameter.
var _param_material: Array[ShaderMaterial] = []
var _param_name: Array[StringName] = []
var _param_clean: PackedFloat32Array = []
var _param_value: PackedFloat32Array = []
## Last value written to each parameter, so a frame writes only changes; NAN before the
## first write.
var _param_written: PackedFloat32Array = []
## Lowest and highest value any layer sets per parameter, so stacked layers stay in range.
var _param_low: PackedFloat32Array = []
var _param_high: PackedFloat32Array = []
## One entry per layer's effect on a parameter.
var _effect_param: PackedInt32Array = []
var _effect_layer: PackedInt32Array = []
var _effect_delta: PackedFloat32Array = []
## Per dressing piece: id, weight this frame, and the layers that drive it.
var _piece_ids: Array[String] = []
var _piece_weight: PackedFloat32Array = []
var _piece_layers: Array[PackedInt32Array] = []
## Per slow effect, in DreadEffects.NAMES order: weight this frame and driving layers.
var _effect_weight: PackedFloat32Array = []
var _effect_layers: Array[PackedInt32Array] = []
var _flicker_wait: PackedFloat32Array = []
var _flicker_seat: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _breathe: float = DEFAULT_BREATHE
var _breathe_written: float = NAN
## True while weights have just jumped to their targets, so changes show at once.
var _settled: bool = false
## Art slot name to its TextureRect, and to the slot's unstaged base texture.
var _slots: Dictionary[String, TextureRect] = {}
var _slot_clean: Dictionary[String, Texture2D] = {}


## Binds the layers to the shader materials, dressing, seats, art slots and hand, and
## starts driving them.
func setup(
	slot_materials: Dictionary[String, ShaderMaterial],
	dressing: DreadDressing,
	seats: Array[SeatPanel],
	slots: Dictionary[String, TextureRect] = {},
	hand: HandView = null
) -> void:
	board = BoardState.new(config)
	tremble = null if hand == null else HandTremble.new(hand, config.effect_tuning)
	materials = slot_materials
	_slots = slots
	for slot: String in slots:
		_slot_clean[slot] = ArtStages.base_of(Lighting.diffuse(slots[slot].texture))
		slots[slot].light_mask = Lighting.MASK
		slots[slot].texture = Lighting.lit(Lighting.diffuse(slots[slot].texture))
	room_dressing = dressing
	_seats = seats
	_rng.seed = FLICKER_SEED
	_bind_params()
	_bind_dressing()
	_bind_effects()
	_flicker_wait.resize(config.flickers.size())
	for index: int in config.flickers.size():
		_flicker_wait[index] = _cooldown(config.flickers[index])
	apply()
	set_process(true)


func _ready() -> void:
	# Nothing to drive until setup() binds the materials.
	set_process(false)


## Sets up the dread on the table from its post-process material, atmosphere, dressing,
## seats, poster texture and hand.
func setup_table(
	post: ShaderMaterial,
	atmosphere: TableAtmosphere,
	dressing: DreadDressing,
	seats: Array[SeatPanel],
	poster: TextureRect,
	hand: HandView
) -> void:
	var slots: Dictionary[String, TextureRect] = {"table_surface": poster}
	setup(DreadLayers.table_materials(post, atmosphere, dressing), dressing, seats, slots, hand)


## The table's shader materials keyed by the target names the layers use.
static func table_materials(
	post: ShaderMaterial, atmosphere: TableAtmosphere, dressing: DreadDressing
) -> Dictionary[String, ShaderMaterial]:
	return {
		"post": post,
		"lamp": atmosphere.lamp_material(),
		"watchers": atmosphere.eyes_material(),
		"spotlight": dressing.spotlight_material,
	}


## Reads new targets from the run at a round boundary. `landlord` is the landlord's seat if
## the table knows it before `state` does (a bid just won), else Seats.NONE.
func refresh(state: RunView, settle_now: bool = false, landlord: int = Seats.NONE) -> void:
	var seat: int = state.landlord_seat() if landlord == Seats.NONE else landlord
	var is_landlord: bool = seat == Seats.PLAYER
	# A meter not shown as its true value gives the room no dread.
	var famine: int = ShownFigures.board(state, RunCorrections.FAMINE, state.famine())
	var denunciation: int = ShownFigures.board(
		state, RunCorrections.DENUNCIATION, state.denunciation()
	)
	board.set_inputs(famine, denunciation, is_landlord, ArtStages.stage())
	_choose_music(is_landlord)
	if settle_now:
		board.settle()
	_settled = settle_now
	apply()
	_settled = false


## Shows a board state at once, for tools and tests. Meters run 0 to 100.
func force(famine: int, denunciation: int, landlord: bool, stage: int = 0) -> void:
	board.set_inputs(famine, denunciation, landlord, stage)
	_choose_music(landlord)
	board.settle()
	_settled = true
	apply()
	_settled = false


## Writes the current weights into every material and piece.
func apply() -> void:
	_write(DreadLayers.horror_intensity(), bool(Settings.value(NO_FLASH_SETTING)))


## Counts down each flicker and fires those that are due and allowed.
func tick_flickers(delta: float) -> void:
	_tick(delta, DreadLayers.horror_intensity(), bool(Settings.value(NO_FLASH_SETTING)))


## The horror-intensity setting, which scales every layer.
static func horror_intensity() -> float:
	return float(Settings.value(ArtStages.INTENSITY_KEY))


## Writes the weights at `intensity`. A shader parameter is set only when its value changed.
func _write(intensity: float, no_flash: bool) -> void:
	for index: int in _param_value.size():
		_param_value[index] = _param_clean[index]
	for index: int in _effect_param.size():
		var weight: float = board.shown(_effect_layer[index], intensity)
		_param_value[_effect_param[index]] += _effect_delta[index] * weight
	for index: int in _param_value.size():
		var value: float = clampf(_param_value[index], _param_low[index], _param_high[index])
		_param_value[index] = value
		if value != _param_written[index]:
			_param_written[index] = value
			_param_material[index].set_shader_parameter(_param_name[index], value)
	for index: int in _piece_ids.size():
		var weight: float = 0.0
		for layer: int in _piece_layers[index]:
			weight = maxf(weight, board.shown(layer, intensity))
		_piece_weight[index] = weight
		room_dressing.show_piece(_piece_ids[index], weight)
	for index: int in _effect_layers.size():
		var weight: float = 0.0
		for layer: int in _effect_layers[index]:
			weight = maxf(weight, board.shown(layer, intensity))
		_effect_weight[index] = weight
	BackEyes.show_weight(effect_weight(DreadEffects.EYES), get_tree() if is_inside_tree() else null)
	var vanishing: float = effect_weight(DreadEffects.ROSTER)
	var roster: BrigadeRoster = room_dressing.roster()
	roster.show_weight(vanishing, config.effect_tuning)
	if config.effect_tuning.roster_shows(vanishing, roster.name_count()):
		room_dressing.begin_roster(_settled)
	_apply_swaps(intensity)
	Audio.music.follow(board, config.layers, intensity)
	Audio.voice.follow(board, config.layers, intensity)
	Audio.ambience.follow(board, config.layers, intensity)
	var breathe: float = NO_FLASH_BREATHE if no_flash else _breathe
	if materials.has("lamp") and breathe != _breathe_written:
		_breathe_written = breathe
		materials["lamp"].set_shader_parameter("breathe", breathe)


## Resets every parameter to its clean value, for leaving the table.
func clear() -> void:
	for index: int in _param_clean.size():
		_param_material[index].set_shader_parameter(_param_name[index], _param_clean[index])
		_param_written[index] = _param_clean[index]
	BackEyes.show_weight(0.0, null)
	if tremble != null:
		tremble.still()
	Audio.music.relax()
	Audio.voice.reset()
	Audio.ambience.silence()
	Audio.music.request(MusicPlayer.SCORE.village)


## Sets each slot's texture for the corruption stage, unless a layer's swap has reached
## SWAP_AT; the last such layer wins. Reassigning the same texture is skipped.
func _apply_swaps(intensity: float) -> void:
	for slot: String in _slots:
		var shown: Texture2D = ArtStages.resolve(_slot_clean[slot], board.stage)
		for index: int in config.layers.size():
			var layer: HorrorLayer = config.layers[index]
			if (
				layer.texture_swaps.has(slot)
				and board.shown(index, intensity) >= HorrorLayer.SWAP_AT
			):
				shown = layer.texture_swaps[slot]
		if Lighting.diffuse(_slots[slot].texture) != shown:
			_slots[slot].texture = Lighting.lit(shown)


## Weight of slow effect `effect` (a DreadEffects name) this frame, intensity included.
func effect_weight(effect: String) -> float:
	var index: int = DreadEffects.NAMES.find(effect)
	return _effect_weight[index] if index >= 0 and index < _effect_weight.size() else 0.0


## Weight of dressing piece `piece` this frame, for tests.
func piece_weight(piece: String) -> float:
	var index: int = _piece_ids.find(piece)
	return _piece_weight[index] if index >= 0 else 0.0


## Value written to the "target:parameter" `key` this frame, for tests.
func param_value(key: String) -> float:
	for index: int in _param_name.size():
		if _key(index) == key:
			return _param_value[index]
	return NAN


## Value of "target:parameter" `key` with no dread (the start of its range), or NAN if no
## layer has that key; for tests.
func param_clean(key: String) -> float:
	for index: int in _param_name.size():
		if _key(index) == key:
			return _param_clean[index]
	return NAN


func _process(delta: float) -> void:
	board.step(delta)
	var intensity: float = DreadLayers.horror_intensity()
	var no_flash: bool = bool(Settings.value(NO_FLASH_SETTING))
	_write(intensity, no_flash)
	_tick(delta, intensity, no_flash)
	if tremble != null:
		tremble.step(delta, effect_weight(DreadEffects.TREMBLE))


func _tick(delta: float, intensity: float, no_flash: bool) -> void:
	for index: int in config.flickers.size():
		_flicker_wait[index] -= delta
		if _flicker_wait[index] > 0.0:
			continue
		var flicker: FlickerDef = config.flickers[index]
		_flicker_wait[index] = _cooldown(flicker)
		if no_flash or board.shown(flicker.layer, intensity) < flicker.min_weight:
			continue
		_fire(flicker)


func _fire(flicker: FlickerDef) -> void:
	match flicker.kind:
		FlickerDef.Kind.PORTRAIT_BLINK:
			if not _seats.is_empty():
				_flicker_seat = (_flicker_seat + 1) % _seats.size()
				_seats[_flicker_seat].blink(flicker.duration)
		FlickerDef.Kind.EXTRA_CHAIR:
			room_dressing.flash_piece("extra_chair", flicker.duration)
	flickered.emit(flicker.kind)


func _cooldown(flicker: FlickerDef) -> float:
	return _rng.randf_range(flicker.cooldown.x, flicker.cooldown.y)


func _bind_params() -> void:
	var keys: Array[String] = []
	for layer_index: int in config.layers.size():
		var layer: HorrorLayer = config.layers[layer_index]
		for key: String in layer.shader_params:
			var target: String = key.get_slice(":", 0)
			if not materials.has(target):
				continue
			var range_values: Vector2 = layer.shader_params[key]
			var param: int = keys.find(key)
			if param < 0:
				param = keys.size()
				keys.append(key)
				_param_material.append(materials[target])
				_param_name.append(StringName(key.get_slice(":", 1)))
				_param_clean.append(range_values.x)
				_param_value.append(range_values.x)
				_param_written.append(NAN)
				_param_low.append(range_values.x)
				_param_high.append(range_values.x)
			_param_low[param] = minf(_param_low[param], minf(range_values.x, range_values.y))
			_param_high[param] = maxf(_param_high[param], maxf(range_values.x, range_values.y))
			_effect_param.append(param)
			_effect_layer.append(layer_index)
			_effect_delta.append(range_values.y - range_values.x)


func _bind_dressing() -> void:
	for layer_index: int in config.layers.size():
		for piece: String in config.layers[layer_index].dressing:
			var index: int = _piece_ids.find(piece)
			if index < 0:
				index = _piece_ids.size()
				_piece_ids.append(piece)
				_piece_weight.append(0.0)
				_piece_layers.append(PackedInt32Array())
			# Packed arrays copy on read, so append to a local and store it back.
			var layers: PackedInt32Array = _piece_layers[index]
			layers.append(layer_index)
			_piece_layers[index] = layers


func _bind_effects() -> void:
	_effect_weight.resize(DreadEffects.NAMES.size())
	_effect_layers.resize(DreadEffects.NAMES.size())
	for index: int in DreadEffects.NAMES.size():
		var layers: PackedInt32Array = PackedInt32Array()
		for layer_index: int in config.layers.size():
			if config.layers[layer_index].effects.has(DreadEffects.NAMES[index]):
				layers.append(layer_index)
		_effect_layers[index] = layers


func _key(index: int) -> String:
	for target: String in materials:
		if materials[target] == _param_material[index]:
			return "%s:%s" % [target, _param_name[index]]
	return ""


## Requests the music cue from the Famine layer's target (scaled by horror intensity) and
## whether the player is landlord.
func _choose_music(landlord: bool) -> void:
	var famine: float = 0.0
	for index: int in config.layers.size():
		if config.layers[index].input == RunCorrections.FAMINE:
			famine = maxf(famine, board.targets[index])
	famine *= DreadLayers.horror_intensity()
	Audio.music.request(MusicPlayer.SCORE.cue_for(famine, landlord))
