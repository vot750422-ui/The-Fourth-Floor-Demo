extends Node
## Centralized procedural ambience, sparse drone BGM, and pooled SFX manager.

const AMBIENCE_PATHS := {
	&"fridge": "res://assets/audio/ambience/amb_fridge_hum.ogg",
	&"fluorescent": "res://assets/audio/ambience/amb_fluorescent_buzz.ogg",
	&"ac": "res://assets/audio/ambience/amb_ac_air.ogg",
	&"street": "res://assets/audio/ambience/amb_street_night.ogg",
}
const BGM_DRONE_PATH := "res://assets/audio/bgm/bgm_title_drone.ogg"

const SFX_PATHS := {
	&"footstep_01": "res://assets/audio/sfx/sfx_footstep_01.wav",
	&"footstep_02": "res://assets/audio/sfx/sfx_footstep_02.wav",
	&"footstep_03": "res://assets/audio/sfx/sfx_footstep_03.wav",
	&"chair_scrape": "res://assets/audio/sfx/sfx_chair_scrape.wav",
	&"page_turn": "res://assets/audio/sfx/sfx_page_turn.wav",
	&"pen_write": "res://assets/audio/sfx/sfx_pen_write.wav",
	&"door_chime": "res://assets/audio/sfx/sfx_door_chime.wav",
	&"door_slide": "res://assets/audio/sfx/sfx_door_slide.wav",
	&"barcode_beep": "res://assets/audio/sfx/sfx_barcode_beep.wav",
	&"cash_coins": "res://assets/audio/sfx/sfx_cash_coins.wav",
	&"receipt_print": "res://assets/audio/sfx/sfx_receipt_print.wav",
	&"cup_pickup": "res://assets/audio/sfx/sfx_cup_pickup.wav",
	&"cup_lid_open": "res://assets/audio/sfx/sfx_cup_lid_open.wav",
	&"water_pour": "res://assets/audio/sfx/sfx_water_pour.wav",
	&"noodle_slurp_01": "res://assets/audio/sfx/sfx_noodle_slurp_01.wav",
	&"noodle_slurp_02": "res://assets/audio/sfx/sfx_noodle_slurp_02.wav",
	&"cup_set_down": "res://assets/audio/sfx/sfx_cup_set_down.wav",
	&"phone_vibrate": "res://assets/audio/sfx/sfx_phone_vibrate.wav",
	&"phone_unlock": "res://assets/audio/sfx/sfx_phone_unlock.wav",
	&"ui_hover": "res://assets/audio/sfx/sfx_ui_hover.wav",
	&"ui_select": "res://assets/audio/sfx/sfx_ui_select.wav",
	&"interact_ok": "res://assets/audio/sfx/sfx_interact_ok.wav",
	&"interact_fail": "res://assets/audio/sfx/sfx_interact_fail.wav",
	&"npc_scroll": "res://assets/audio/sfx/sfx_npc_scroll.wav",
	&"water_drip": "res://assets/audio/sfx/sfx_water_drip.wav",
	&"fluorescent_pop": "res://assets/audio/sfx/sfx_fluorescent_pop.wav",
	&"elevator_ding": "res://assets/audio/sfx/sfx_elevator_ding.wav",
	&"type_minh": "res://assets/audio/sfx/sfx_type_minh.wav",
	&"type_staff": "res://assets/audio/sfx/sfx_type_staff.wav",
}

const AMB_TARGET_DB := {
	&"fridge": -11.0,
	&"fluorescent": -17.0,
	&"ac": -15.0,
	&"street": -19.0,
}

var _amb_players: Dictionary = {}
var _bgm_player: AudioStreamPlayer
var _pour_player: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_streams: Dictionary = {}
var _pool_cursor: int = 0
var _tweens: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for key: StringName in AMBIENCE_PATHS.keys():
		var p := AudioStreamPlayer.new()
		p.name = "Amb_" + String(key)
		p.bus = &"Music"
		p.volume_db = -60.0
		var st: AudioStream = load(AMBIENCE_PATHS[key]) as AudioStream
		if st is AudioStreamOggVorbis:
			(st as AudioStreamOggVorbis).loop = true
		p.stream = st
		add_child(p)
		_amb_players[key] = p

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "BgmDrone"
	_bgm_player.bus = &"Music"
	_bgm_player.volume_db = -60.0
	var drone: AudioStream = load(BGM_DRONE_PATH) as AudioStream
	if drone is AudioStreamOggVorbis:
		(drone as AudioStreamOggVorbis).loop = true
	_bgm_player.stream = drone
	add_child(_bgm_player)

	_pour_player = AudioStreamPlayer.new()
	_pour_player.name = "WaterPourLoop"
	_pour_player.bus = &"SFX"
	_pour_player.volume_db = -6.0
	var pour_st: AudioStream = load(SFX_PATHS[&"water_pour"]) as AudioStream
	if pour_st is AudioStreamWAV:
		(pour_st as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
		(pour_st as AudioStreamWAV).loop_begin = 4000
		(pour_st as AudioStreamWAV).loop_end = 90000
	_pour_player.stream = pour_st
	add_child(_pour_player)

	for sfx_key: StringName in SFX_PATHS.keys():
		_sfx_streams[sfx_key] = load(SFX_PATHS[sfx_key]) as AudioStream

	for i: int in range(10):
		var sp := AudioStreamPlayer.new()
		sp.name = "SfxPool_%d" % i
		sp.bus = &"SFX"
		add_child(sp)
		_sfx_pool.append(sp)


func get_loaded_stream_count() -> int:
	var n: int = 0
	for p: AudioStreamPlayer in _amb_players.values():
		if p.stream != null:
			n += 1
	if _bgm_player.stream != null:
		n += 1
	for st: AudioStream in _sfx_streams.values():
		if st != null:
			n += 1
	return n


func start_title_ambience() -> void:
	_fade_player(_bgm_player, -14.0, 1.0, true)
	_fade_player(_amb_players[&"fridge"], -18.0, 1.0, true)
	for key: StringName in [&"fluorescent", &"ac", &"street"]:
		_fade_player(_amb_players[key], -60.0, 0.6, false)


func start_store_ambience() -> void:
	_fade_player(_bgm_player, -60.0, 0.8, false)
	for key: StringName in _amb_players.keys():
		_fade_player(_amb_players[key], float(AMB_TARGET_DB[key]), 0.9, true)


func drop_fridge_hum(fade_sec: float = 1.2) -> void:
	# Simulates post-22:17 compressor shutdown to create sudden uncanny silence.
	_fade_player(_amb_players[&"fridge"], -60.0, fade_sec, false)
	_fade_player(_amb_players[&"ac"], -26.0, fade_sec, true)


func start_ending_drone() -> void:
	stop_water_pour()
	for key: StringName in _amb_players.keys():
		_fade_player(_amb_players[key], -60.0, 0.7, false)
	_fade_player(_bgm_player, -15.0, 1.1, true)


func stop_all_ambience() -> void:
	stop_water_pour()
	_fade_player(_bgm_player, -60.0, 0.4, false)
	for key: StringName in _amb_players.keys():
		_fade_player(_amb_players[key], -60.0, 0.4, false)


func _fade_player(player: AudioStreamPlayer, target_db: float, dur: float, keep_playing: bool) -> void:
	if player == null or player.stream == null:
		return
	if _tweens.has(player):
		var old_tw: Tween = _tweens[player] as Tween
		if is_instance_valid(old_tw):
			old_tw.kill()
	if keep_playing and not player.playing:
		player.play()
	var tw: Tween = create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(player, "volume_db", target_db, maxf(dur, 0.05))
	if not keep_playing:
		tw.tween_callback(player.stop)
	_tweens[player] = tw


func play_sfx(sfx_name: StringName, volume_db: float = -2.0, pitch: float = 1.0) -> void:
	var st: AudioStream = _sfx_streams.get(sfx_name, null) as AudioStream
	if st == null or _sfx_pool.is_empty():
		return
	var player: AudioStreamPlayer = _sfx_pool[_pool_cursor]
	_pool_cursor = (_pool_cursor + 1) % _sfx_pool.size()
	player.stream = st
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.play()


func play_footstep(speed_ratio: float = 1.0) -> void:
	var idx: int = randi_range(1, 3)
	var key: StringName = StringName("footstep_0%d" % idx)
	play_sfx(key, -9.0, clampf(0.94 + speed_ratio * 0.06 + randf_range(-0.05, 0.05), 0.85, 1.15))


func play_slurp() -> void:
	var key: StringName = &"noodle_slurp_01" if randi() % 2 == 0 else &"noodle_slurp_02"
	play_sfx(key, -3.5, randf_range(0.96, 1.05))


func play_type_blip(speaker_id: StringName) -> void:
	var key: StringName = &"type_staff" if speaker_id == &"staff" else &"type_minh"
	play_sfx(key, -15.5, randf_range(0.95, 1.05))


func play_ui_hover() -> void:
	play_sfx(&"ui_hover", -10.0, 1.0)


func play_ui_select() -> void:
	play_sfx(&"ui_select", -7.0, 1.0)


func start_water_pour() -> void:
	if _pour_player != null and _pour_player.stream != null and not _pour_player.playing:
		_pour_player.pitch_scale = 0.94
		_pour_player.play()


func set_water_pour_progress(p: float) -> void:
	if _pour_player != null and _pour_player.playing:
		_pour_player.pitch_scale = lerpf(0.92, 1.14, clampf(p, 0.0, 1.0))


func stop_water_pour() -> void:
	if _pour_player != null and _pour_player.playing:
		_pour_player.stop()
