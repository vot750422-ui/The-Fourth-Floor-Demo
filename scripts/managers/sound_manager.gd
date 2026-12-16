extends Node
## Centralized store speaker music, ambience loops, and CC0/randomized SFX manager.

const AMBIENCE_PATHS := {
	&"fridge": "res://assets/audio/ambience/amb_fridge_hum.ogg",
	&"fluorescent": "res://assets/audio/ambience/amb_fluorescent_buzz.ogg",
	&"ac": "res://assets/audio/ambience/amb_ac_air.ogg",
	&"street": "res://assets/audio/ambience/amb_street_night.ogg",
}
const BGM_SPEAKER_PATH := "res://assets/audio/bgm/bgm_store_speaker_lofi.ogg"
const BGM_DRONE_PATH := "res://assets/audio/bgm/bgm_title_drone.ogg"
const MUSIC_TITLE_PATH := "res://assets/audio/music/music_title_classical_7.ogg"
const MUSIC_STORE_PATH := "res://assets/audio/music/music_store_sweet_september_loop.ogg"

const FOOTSTEP_KEYS: Array[StringName] = [
	&"footstep_01", &"footstep_02", &"footstep_03", &"footstep_04", &"footstep_05"
]
const SLURP_KEYS: Array[StringName] = [
	&"noodle_slurp_01", &"noodle_slurp_02", &"noodle_slurp_03", &"noodle_slurp_04", &"noodle_slurp_05"
]
const SLURP_BITE_DBS: Array[float] = [-10.5, -9.5, -8.5, -8.0, -9.5]
const SLURP_BITE_PITCHES: Array[float] = [0.98, 0.99, 1.00, 1.01, 0.98]

const SFX_PATHS := {
	&"footstep_01": "res://assets/audio/sfx/sfx_footstep_01.wav",
	&"footstep_02": "res://assets/audio/sfx/sfx_footstep_02.wav",
	&"footstep_03": "res://assets/audio/sfx/sfx_footstep_03.wav",
	&"footstep_04": "res://assets/audio/sfx/sfx_footstep_04.wav",
	&"footstep_05": "res://assets/audio/sfx/sfx_footstep_05.wav",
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
	&"noodle_slurp_03": "res://assets/audio/sfx/sfx_noodle_slurp_03.wav",
	&"noodle_slurp_04": "res://assets/audio/sfx/sfx_noodle_slurp_04.wav",
	&"noodle_slurp_05": "res://assets/audio/sfx/sfx_noodle_slurp_05.wav",
	&"cup_set_down": "res://assets/audio/sfx/sfx_cup_set_down.wav",
	&"backpack_zip_close": "res://assets/audio/sfx/sfx_backpack_zip_close.wav",
	&"phone_vibrate": "res://assets/audio/sfx/sfx_phone_vibrate.wav",
	&"phone_unlock": "res://assets/audio/sfx/sfx_phone_unlock.wav",
	&"ui_hover": "res://assets/audio/sfx/sfx_ui_hover.wav",
	&"ui_select": "res://assets/audio/sfx/sfx_ui_select.wav",
	&"ui_cancel": "res://assets/audio/sfx/sfx_ui_cancel.wav",
	&"interact_ok": "res://assets/audio/sfx/sfx_interact_ok.wav",
	&"interact_fail": "res://assets/audio/sfx/sfx_interact_fail.wav",
	&"npc_scroll": "res://assets/audio/sfx/sfx_npc_scroll.wav",
	&"water_drip": "res://assets/audio/sfx/sfx_water_drip.wav",
	&"fluorescent_pop": "res://assets/audio/sfx/sfx_fluorescent_pop.wav",
	&"elevator_ding": "res://assets/audio/sfx/sfx_elevator_ding.wav",
	&"type_minh": "res://assets/audio/sfx/sfx_type_minh.wav",
	&"type_staff": "res://assets/audio/sfx/sfx_type_staff.wav",
	&"text_blip_breath": "res://assets/audio/sfx/sfx_text_blip_breath.wav",
	&"stomach_rumble": "res://assets/audio/sfx/sfx_stomach_rumble.wav",
	&"inhale": "res://assets/audio/sfx/sfx_inhale.wav",
	&"trash_toss": "res://assets/audio/sfx/sfx_trash_toss.wav",
}

const AMB_TARGET_DB := {
	&"fridge": -16.0,
	&"fluorescent": -21.0,
	&"ac": -19.0,
	&"street": -21.0,
}
const SPEAKER_BASE_DB: float = -18.0
const TITLE_MUSIC_BASE_DB: float = -15.5
const TITLE_MUSIC_DUCKED_DB: float = -42.0
const DIALOGUE_DUCK_DB: float = -4.0

var _amb_players: Dictionary = {}
var _speaker_player: AudioStreamPlayer
var _bgm_player: AudioStreamPlayer
var _title_music_player: AudioStreamPlayer
var _pour_player: AudioStreamPlayer
var _pen_player: AudioStreamPlayer
var _footstep_randomizer: AudioStreamRandomizer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _blip_pool: Array[AudioStreamPlayer] = []
var _sfx_streams: Dictionary = {}
var _pool_cursor: int = 0
var _blip_cursor: int = 0
var _tweens: Dictionary = {}
var _speaker_duck_db: float = 0.0
var _speaker_duck_tween: Tween
var _dialogue_duck_db: float = 0.0
var _dialogue_duck_tween: Tween
var _active_title_music_path: String = ""
var _active_store_music_path: String = ""
var _last_slurp_idx: int = -1
var _exiting_store: bool = false
var _amb_clock: float = 0.0
var dev_ambience_offset_db: float = 0.0
var dev_ambience_muted: bool = false
var dev_speaker_offset_db: float = 0.0
var dev_speaker_muted: bool = false
var dev_sfx_offset_db: float = 0.0
var dev_sfx_muted: bool = false
var dev_type_offset_db: float = 0.0
var dev_type_muted: bool = false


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

	_speaker_player = AudioStreamPlayer.new()
	_speaker_player.name = "StoreSpeakerMusic"
	_speaker_player.bus = &"Music"
	_speaker_player.volume_db = -60.0
	var spk_path: String = MUSIC_STORE_PATH if ResourceLoader.exists(MUSIC_STORE_PATH) else BGM_SPEAKER_PATH
	_active_store_music_path = spk_path
	var spk_st: AudioStream = load(spk_path) as AudioStream
	if spk_st is AudioStreamOggVorbis:
		(spk_st as AudioStreamOggVorbis).loop = true
	_speaker_player.stream = spk_st
	add_child(_speaker_player)

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "BgmDrone"
	_bgm_player.bus = &"Music"
	_bgm_player.volume_db = -60.0
	var drone: AudioStream = load(BGM_DRONE_PATH) as AudioStream
	if drone is AudioStreamOggVorbis:
		(drone as AudioStreamOggVorbis).loop = true
	_bgm_player.stream = drone
	add_child(_bgm_player)

	_title_music_player = AudioStreamPlayer.new()
	_title_music_player.name = "TitleMusic"
	_title_music_player.bus = &"Music"
	_title_music_player.volume_db = -60.0
	var title_path: String = MUSIC_TITLE_PATH if ResourceLoader.exists(MUSIC_TITLE_PATH) else BGM_DRONE_PATH
	_active_title_music_path = title_path
	var title_st: AudioStream = load(title_path) as AudioStream
	if title_st is AudioStreamOggVorbis:
		(title_st as AudioStreamOggVorbis).loop = true
	_title_music_player.stream = title_st
	add_child(_title_music_player)

	_pour_player = AudioStreamPlayer.new()
	_pour_player.name = "WaterPourLoop"
	_pour_player.bus = &"SFX"
	_pour_player.volume_db = -11.0
	var pour_st: AudioStream = load(SFX_PATHS[&"water_pour"]) as AudioStream
	if pour_st is AudioStreamWAV:
		var pour_wav := pour_st as AudioStreamWAV
		var bps: int = 2 if pour_wav.format == AudioStreamWAV.FORMAT_16_BITS else 1
		var ch: int = 2 if pour_wav.stereo else 1
		var total_samples: int = int(pour_wav.data.size() / maxi(1, bps * ch))
		pour_wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		pour_wav.loop_begin = mini(2205, maxi(0, total_samples / 8))
		pour_wav.loop_end = maxi(pour_wav.loop_begin + 1000, total_samples - 2205)
	_pour_player.stream = pour_st
	add_child(_pour_player)

	_pen_player = AudioStreamPlayer.new()
	_pen_player.name = "PenWritePlayer"
	_pen_player.bus = &"SFX"
	_pen_player.volume_db = -60.0
	var pen_st: AudioStream = load(SFX_PATHS[&"pen_write"]) as AudioStream
	if pen_st is AudioStreamWAV:
		var pen_wav := pen_st as AudioStreamWAV
		var p_bps: int = 2 if pen_wav.format == AudioStreamWAV.FORMAT_16_BITS else 1
		var p_ch: int = 2 if pen_wav.stereo else 1
		var p_samples: int = int(pen_wav.data.size() / maxi(1, p_bps * p_ch))
		pen_wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		pen_wav.loop_begin = mini(4410, maxi(0, p_samples / 8))
		pen_wav.loop_end = maxi(pen_wav.loop_begin + 4410, p_samples - 4410)
	_pen_player.stream = pen_st
	add_child(_pen_player)

	for sfx_key: StringName in SFX_PATHS.keys():
		_sfx_streams[sfx_key] = load(SFX_PATHS[sfx_key]) as AudioStream

	_footstep_randomizer = AudioStreamRandomizer.new()
	_footstep_randomizer.random_pitch = 1.10
	_footstep_randomizer.random_volume_offset_db = 1.5
	for fk: StringName in FOOTSTEP_KEYS:
		var fst: AudioStream = _sfx_streams.get(fk, null) as AudioStream
		if fst != null:
			_footstep_randomizer.add_stream(-1, fst)

	for i: int in range(10):
		var sp := AudioStreamPlayer.new()
		sp.name = "SfxPool_%d" % i
		sp.bus = &"SFX"
		add_child(sp)
		_sfx_pool.append(sp)

	for bi: int in range(2):
		var bp := AudioStreamPlayer.new()
		bp.name = "BlipPool_%d" % bi
		bp.bus = &"SFX"
		add_child(bp)
		_blip_pool.append(bp)


func get_loaded_stream_count() -> int:
	var n: int = 0
	for p: AudioStreamPlayer in _amb_players.values():
		if p.stream != null:
			n += 1
	if _speaker_player.stream != null:
		n += 1
	if _bgm_player.stream != null:
		n += 1
	if _title_music_player != null and _title_music_player.stream != null:
		n += 1
	for st: AudioStream in _sfx_streams.values():
		if st != null:
			n += 1
	return n


func is_speaker_music_playing() -> bool:
	return is_instance_valid(_speaker_player) and _speaker_player.playing


func get_speaker_music_volume_db() -> float:
	return -60.0 if not is_instance_valid(_speaker_player) else _speaker_player.volume_db


func is_title_music_playing() -> bool:
	return is_instance_valid(_title_music_player) and _title_music_player.playing


func get_title_music_volume_db() -> float:
	return -60.0 if not is_instance_valid(_title_music_player) else _title_music_player.volume_db


func get_dialogue_duck_db() -> float:
	return _dialogue_duck_db


func get_active_music_paths() -> Dictionary:
	return {
		"title": _active_title_music_path,
		"store": _active_store_music_path,
	}


func start_title_ambience() -> void:
	_exiting_store = false
	_dialogue_duck_db = 0.0
	_fade_player(_bgm_player, -60.0, 0.4, false)
	_fade_player(_speaker_player, -60.0, 0.6, false)
	for key: StringName in _amb_players.keys():
		_fade_player(_amb_players[key], -60.0, 0.6, false)
	if is_instance_valid(_title_music_player) and not _title_music_player.playing:
		_title_music_player.volume_db = -60.0
	_fade_player(_title_music_player, _apply_dev_speaker_db(TITLE_MUSIC_BASE_DB), 2.0, true)


func fade_out_title_music(fade_sec: float = 1.6) -> void:
	if is_instance_valid(_title_music_player) and _title_music_player.playing:
		_fade_player(_title_music_player, -60.0, maxf(fade_sec, 0.08), false)


func start_opening_quiet_ambience(fade_sec: float = 1.4) -> void:
	var quiet_targets := {
		&"ac": -33.0,
		&"fluorescent": -35.0,
	}
	for key: StringName in quiet_targets.keys():
		var p: AudioStreamPlayer = _amb_players.get(key, null) as AudioStreamPlayer
		if is_instance_valid(p) and p.stream != null:
			if not p.playing:
				p.volume_db = -60.0
			_fade_player(p, _apply_dev_amb_db(float(quiet_targets[key])), maxf(fade_sec, 0.2), true)


func start_store_ambience(fade_sec: float = 0.9) -> void:
	_exiting_store = false
	_dialogue_duck_db = 0.0
	_fade_player(_bgm_player, -60.0, 0.4, false)
	_fade_player(_title_music_player, -60.0, 0.6, false)
	_fade_player(_speaker_player, _apply_dev_speaker_db(SPEAKER_BASE_DB), fade_sec, true)
	for key: StringName in _amb_players.keys():
		_fade_player(_amb_players[key], _apply_dev_amb_db(float(AMB_TARGET_DB[key])), fade_sec, true)


func update_store_listener_x(player_x: float, is_eating: bool = false, delta: float = 0.016) -> void:
	_amb_clock += delta
	if _exiting_store or not is_instance_valid(_speaker_player) or not _speaker_player.playing:
		return
	var active_tw: Tween = _tweens.get(_speaker_player, null) as Tween
	if is_instance_valid(active_tw) and active_tw.is_running():
		return

	# Organic slow breathing across coprime periods so 14-18s ambience loops don't feel static
	var breath_a: float = 0.65 * sin(_amb_clock * TAU / 19.0)
	var breath_b: float = 0.70 * sin(_amb_clock * TAU / 29.0 + 1.1)
	var breath_c: float = 0.65 * sin(_amb_clock * TAU / 37.0 + 2.3)

	var exit_t: float = clampf((player_x - 1020.0) / 480.0, 0.0, 1.0)
	var cooler_t: float = 1.0 - clampf(absf(player_x - 850.0) / 480.0, 0.0, 1.0)
	var study_t: float = 1.0 - clampf(absf(player_x - 360.0) / 600.0, 0.0, 1.0)

	var eat_duck: float = -3.5 if is_eating else 0.0
	var spk_target: float = _apply_dev_speaker_db(lerpf(SPEAKER_BASE_DB - cooler_t * 1.0 + eat_duck, -28.5, exit_t) + _speaker_duck_db + _dialogue_duck_db)
	_speaker_player.volume_db = lerpf(_speaker_player.volume_db, spk_target, 0.18)

	var fridge_p: AudioStreamPlayer = _amb_players.get(&"fridge", null) as AudioStreamPlayer
	if is_instance_valid(fridge_p) and fridge_p.playing:
		var fr_target: float = _apply_dev_amb_db(lerpf(-25.0, -12.5, cooler_t) + breath_a)
		fridge_p.volume_db = lerpf(fridge_p.volume_db, fr_target, 0.18)

	var fl_p: AudioStreamPlayer = _amb_players.get(&"fluorescent", null) as AudioStreamPlayer
	if is_instance_valid(fl_p) and fl_p.playing:
		var fl_target: float = _apply_dev_amb_db(lerpf(-22.5, -19.5, cooler_t) + breath_b * 0.6)
		fl_p.volume_db = lerpf(fl_p.volume_db, fl_target, 0.18)

	var ac_p: AudioStreamPlayer = _amb_players.get(&"ac", null) as AudioStreamPlayer
	if is_instance_valid(ac_p) and ac_p.playing:
		var ac_target: float = _apply_dev_amb_db(lerpf(-22.5, -19.0, study_t) + breath_c * 0.7)
		ac_p.volume_db = lerpf(ac_p.volume_db, ac_target, 0.18)

	var street_p: AudioStreamPlayer = _amb_players.get(&"street", null) as AudioStreamPlayer
	if is_instance_valid(street_p) and street_p.playing:
		var st_target: float = _apply_dev_amb_db(lerpf(-26.0, -13.5, exit_t) + breath_b * 0.5)
		street_p.volume_db = lerpf(street_p.volume_db, st_target, 0.18)


func get_spatial_mix_snapshot() -> Dictionary:
	return {
		"speaker_db": get_speaker_music_volume_db(),
		"fridge_db": _get_amb_db(&"fridge"),
		"fluorescent_db": _get_amb_db(&"fluorescent"),
		"ac_db": _get_amb_db(&"ac"),
		"street_db": _get_amb_db(&"street"),
	}


func _get_amb_db(key: StringName) -> float:
	var p: AudioStreamPlayer = _amb_players.get(key, null) as AudioStreamPlayer
	return -60.0 if not is_instance_valid(p) else p.volume_db


func fade_out_store_exit() -> void:
	_exiting_store = true
	stop_water_pour()
	_fade_player(_speaker_player, -60.0, 1.50, false)
	for key: StringName in [&"fridge", &"fluorescent", &"ac", &"street"]:
		_fade_player(_amb_players[key], -60.0, 1.80 if key == &"street" else 1.40, false)


func drop_fridge_hum(fade_sec: float = 1.2) -> void:
	_fade_player(_amb_players[&"fridge"], -60.0, fade_sec, false)
	_fade_player(_amb_players[&"ac"], -26.0, fade_sec, true)


func start_ending_drone() -> void:
	fade_out_store_exit()


func stop_all_ambience() -> void:
	_exiting_store = false
	if is_instance_valid(_dialogue_duck_tween):
		_dialogue_duck_tween.kill()
	_dialogue_duck_db = 0.0
	stop_water_pour()
	stop_pen_write(0.15)
	_fade_player(_title_music_player, -60.0, 0.4, false)
	_fade_player(_speaker_player, -60.0, 0.4, false)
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
	if dev_sfx_muted:
		return
	var st: AudioStream = _sfx_streams.get(sfx_name, null) as AudioStream
	if st == null or _sfx_pool.is_empty():
		return
	var player: AudioStreamPlayer = _sfx_pool[_pool_cursor]
	_pool_cursor = (_pool_cursor + 1) % _sfx_pool.size()
	player.stream = st
	player.volume_db = _apply_dev_sfx_db(volume_db)
	player.pitch_scale = pitch
	player.play()


func play_footstep(speed_ratio: float = 1.0) -> void:
	if dev_sfx_muted:
		return
	if _footstep_randomizer != null and _footstep_randomizer.streams_count > 0 and not _sfx_pool.is_empty():
		var player: AudioStreamPlayer = _sfx_pool[_pool_cursor]
		_pool_cursor = (_pool_cursor + 1) % _sfx_pool.size()
		player.stream = _footstep_randomizer
		player.volume_db = _apply_dev_sfx_db(-10.5)
		player.pitch_scale = clampf(0.95 + speed_ratio * 0.05, 0.88, 1.10)
		player.play()
		return
	var idx: int = randi_range(1, 3)
	play_sfx(StringName("footstep_0%d" % idx), -10.5, clampf(0.94 + speed_ratio * 0.06, 0.85, 1.15))


func play_slurp(bite_idx: int = -1) -> StringName:
	var idx: int = -1
	var vol_db: float = -9.0
	var pitch: float = randf_range(0.97, 1.03)
	if bite_idx >= 1 and bite_idx <= SLURP_KEYS.size():
		idx = bite_idx - 1
		vol_db = SLURP_BITE_DBS[idx]
		pitch = clampf(SLURP_BITE_PITCHES[idx] + randf_range(-0.015, 0.015), 0.97, 1.03)
	else:
		idx = randi_range(0, SLURP_KEYS.size() - 1)
		if SLURP_KEYS.size() > 1 and idx == _last_slurp_idx:
			idx = (idx + 1) % SLURP_KEYS.size()
		vol_db = -9.0 + randf_range(-1.5, 1.5)
	_last_slurp_idx = idx
	var key: StringName = SLURP_KEYS[idx]
	play_sfx(key, vol_db, pitch)
	return key


func play_type_blip(speaker_id: StringName) -> void:
	if is_dev_type_muted():
		return
	var gs: Node = get_node_or_null("/root/GameSettings")
	var vol_pct: float = 80.0
	if gs != null:
		if not bool(gs.get("typewriter_sfx_enabled")):
			return
		var v_var: Variant = gs.get("typewriter_sfx_volume")
		if v_var != null:
			vol_pct = clampf(float(v_var), 0.0, 100.0)
	if vol_pct <= 0.0:
		return
	var pitch: float = 1.0
	var base_db: float = -7.0
	match speaker_id:
		&"narrator":
			pitch = 0.98
			base_db = -7.5
		&"staff":
			pitch = 1.03
			base_db = -7.0
		&"cooler_girl":
			pitch = 1.04
			base_db = -7.2
		&"backpack_guy":
			pitch = 0.97
			base_db = -7.0
		&"bar_student":
			pitch = 0.99
			base_db = -7.2
		&"lan":
			pitch = 1.02
			base_db = -7.2
		_:
			pitch = 1.00
			base_db = -7.0
	var st: AudioStream = _sfx_streams.get(&"text_blip_breath", null) as AudioStream
	if st == null or _blip_pool.is_empty():
		return
	var vol_db: float = base_db + linear_to_db(maxf(vol_pct / 100.0, 0.01)) + get_dev_type_gain_db()
	var bp: AudioStreamPlayer = _blip_pool[_blip_cursor % _blip_pool.size()]
	_blip_cursor = (_blip_cursor + 1) % _blip_pool.size()
	if is_instance_valid(bp):
		bp.stream = st
		bp.volume_db = vol_db
		bp.pitch_scale = clampf(pitch + randf_range(-0.025, 0.025), 0.92, 1.08)
		bp.play()


func play_ui_hover() -> void:
	play_sfx(&"ui_hover", -14.5, 1.00)


func play_ui_select() -> void:
	play_sfx(&"ui_select", -11.5, 0.97)


func play_ui_cancel() -> void:
	play_sfx(&"ui_cancel", -13.0, 0.94)


func play_interact_object() -> void:
	play_sfx(&"interact_ok", -11.5, randf_range(0.97, 1.03))


func play_title_flicker_buzz() -> void:
	play_sfx(&"fluorescent_pop", -17.5, randf_range(0.90, 1.05))


func play_title_door_slide(closing: bool = false) -> void:
	play_sfx(&"door_slide", -19.0, 0.78 if closing else 0.72)


func play_title_door_stop() -> void:
	play_sfx(&"door_slide", -23.5, 0.60)


func set_title_ambience_ducked(ducked: bool, fade_sec: float = 1.2) -> void:
	if _exiting_store or not is_instance_valid(_title_music_player) or not _title_music_player.playing:
		return
	var dur: float = maxf(fade_sec, 0.1)
	_fade_player(_title_music_player, _apply_dev_speaker_db(TITLE_MUSIC_DUCKED_DB if ducked else TITLE_MUSIC_BASE_DB), dur, true)


func set_dialogue_ducked(ducked: bool) -> void:
	if is_instance_valid(_dialogue_duck_tween):
		_dialogue_duck_tween.kill()
	var target: float = DIALOGUE_DUCK_DB if ducked else 0.0
	var dur: float = 0.25 if ducked else 0.45
	_dialogue_duck_tween = create_tween()
	_dialogue_duck_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_dialogue_duck_tween.tween_property(self, "_dialogue_duck_db", target, dur)


func get_water_pour_loop_info() -> Dictionary:
	if _pour_player == null or not (_pour_player.stream is AudioStreamWAV):
		return {"valid": false, "loop_begin": 0, "loop_end": 0, "total_samples": 0}
	var wav := _pour_player.stream as AudioStreamWAV
	var bps: int = 2 if wav.format == AudioStreamWAV.FORMAT_16_BITS else 1
	var ch: int = 2 if wav.stereo else 1
	var total_samples: int = int(wav.data.size() / maxi(1, bps * ch))
	return {
		"loop_begin": wav.loop_begin,
		"loop_end": wav.loop_end,
		"total_samples": total_samples,
		"valid": wav.loop_mode == AudioStreamWAV.LOOP_FORWARD and wav.loop_begin > 0 and wav.loop_begin < wav.loop_end and wav.loop_end < total_samples,
	}


func start_water_pour() -> void:
	if _pour_player == null or _pour_player.stream == null:
		return
	if _tweens.has(_pour_player):
		var old_tw: Tween = _tweens[_pour_player] as Tween
		if is_instance_valid(old_tw):
			old_tw.kill()
	_pour_player.pitch_scale = 0.96
	_pour_player.volume_db = -40.0
	if not _pour_player.playing:
		_pour_player.play()
	var tw: Tween = create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_pour_player, "volume_db", _apply_dev_sfx_db(-11.0), 0.10)
	_tweens[_pour_player] = tw


func set_water_pour_progress(p: float) -> void:
	if _pour_player != null and _pour_player.playing:
		_pour_player.pitch_scale = lerpf(0.96, 1.06, clampf(p, 0.0, 1.0))


func play_door_chime(chime_db: float = -10.0, slide_db: float = -14.0, slide_delay_sec: float = 0.05) -> void:
	play_sfx(&"door_chime", chime_db, 0.78)
	if slide_delay_sec > 0.005:
		var tw_slide: Tween = create_tween()
		tw_slide.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw_slide.tween_interval(clampf(slide_delay_sec, 0.01, 0.08))
		tw_slide.tween_callback(func() -> void:
			play_sfx(&"door_slide", slide_db, 0.60)
		)
	else:
		play_sfx(&"door_slide", slide_db, 0.60)
	if is_instance_valid(_speaker_duck_tween):
		_speaker_duck_tween.kill()
	_speaker_duck_db = -1.8
	_speaker_duck_tween = create_tween()
	_speaker_duck_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_speaker_duck_tween.tween_interval(0.8)
	_speaker_duck_tween.tween_property(self, "_speaker_duck_db", 0.0, 1.8)


func start_pen_write(target_db: float = -16.0, fade_in: float = 0.70) -> void:
	if _pen_player == null or _pen_player.stream == null:
		return
	if _tweens.has(_pen_player):
		var old_tw: Tween = _tweens[_pen_player] as Tween
		if is_instance_valid(old_tw):
			old_tw.kill()
	_pen_player.volume_db = -42.0
	_pen_player.pitch_scale = 1.0
	_pen_player.play()
	var tw: Tween = create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_pen_player, "volume_db", _apply_dev_sfx_db(target_db), maxf(fade_in, 0.05))
	_tweens[_pen_player] = tw


func stop_pen_write(fade_out: float = 0.20) -> void:
	if _pen_player == null or not _pen_player.playing:
		return
	if _tweens.has(_pen_player):
		var old_tw: Tween = _tweens[_pen_player] as Tween
		if is_instance_valid(old_tw):
			old_tw.kill()
	var tw: Tween = create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_pen_player, "volume_db", -50.0, maxf(fade_out, 0.05))
	tw.tween_callback(_pen_player.stop)
	_tweens[_pen_player] = tw


func stop_water_pour() -> void:
	if _pour_player == null or not _pour_player.playing:
		return
	if _tweens.has(_pour_player):
		var old_tw: Tween = _tweens[_pour_player] as Tween
		if is_instance_valid(old_tw):
			old_tw.kill()
	var tw: Tween = create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_pour_player, "volume_db", -60.0, 0.13)
	tw.tween_callback(_pour_player.stop)
	_tweens[_pour_player] = tw


func shutdown_streams() -> void:
	_exiting_store = false
	for k: Variant in _tweens.keys():
		var tw: Tween = _tweens[k] as Tween
		if is_instance_valid(tw):
			tw.kill()
	_tweens.clear()
	for p: AudioStreamPlayer in _amb_players.values():
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	if is_instance_valid(_speaker_player):
		_speaker_player.stop()
		_speaker_player.stream = null
	if is_instance_valid(_bgm_player):
		_bgm_player.stop()
		_bgm_player.stream = null
	if is_instance_valid(_title_music_player):
		_title_music_player.stop()
		_title_music_player.stream = null
	if is_instance_valid(_speaker_duck_tween):
		_speaker_duck_tween.kill()
	_speaker_duck_db = 0.0
	if is_instance_valid(_dialogue_duck_tween):
		_dialogue_duck_tween.kill()
	_dialogue_duck_db = 0.0
	if is_instance_valid(_pen_player):
		_pen_player.stop()
		_pen_player.stream = null
	if is_instance_valid(_pour_player):
		_pour_player.stop()
		_pour_player.stream = null
	for sp: AudioStreamPlayer in _sfx_pool:
		if is_instance_valid(sp):
			sp.stop()
			sp.stream = null
	for bp: AudioStreamPlayer in _blip_pool:
		if is_instance_valid(bp):
			bp.stop()
			bp.stream = null
	_sfx_streams.clear()
	_footstep_randomizer = null


func set_dev_group_mix(group: StringName, offset_db: float, muted: bool) -> void:
	match group:
		&"ambience":
			dev_ambience_offset_db = clampf(offset_db, -36.0, 12.0)
			dev_ambience_muted = muted
			for key: StringName in _amb_players.keys():
				var p: AudioStreamPlayer = _amb_players[key] as AudioStreamPlayer
				if is_instance_valid(p) and p.playing:
					p.volume_db = _apply_dev_amb_db(float(AMB_TARGET_DB.get(key, -20.0)))
		&"speaker":
			dev_speaker_offset_db = clampf(offset_db, -36.0, 12.0)
			dev_speaker_muted = muted
			if is_instance_valid(_speaker_player) and _speaker_player.playing:
				_speaker_player.volume_db = _apply_dev_speaker_db(SPEAKER_BASE_DB + _speaker_duck_db + _dialogue_duck_db)
			if is_instance_valid(_title_music_player) and _title_music_player.playing:
				_title_music_player.volume_db = _apply_dev_speaker_db(TITLE_MUSIC_BASE_DB)
			if is_instance_valid(_bgm_player) and _bgm_player.playing:
				_bgm_player.volume_db = _apply_dev_speaker_db(SPEAKER_BASE_DB)
		&"sfx":
			dev_sfx_offset_db = clampf(offset_db, -36.0, 12.0)
			dev_sfx_muted = muted
			if is_instance_valid(_pen_player) and _pen_player.playing:
				_pen_player.volume_db = _apply_dev_sfx_db(-18.0)
			if is_instance_valid(_pour_player) and _pour_player.playing:
				_pour_player.volume_db = _apply_dev_sfx_db(-11.0)
		&"type":
			dev_type_offset_db = clampf(offset_db, -36.0, 12.0)
			dev_type_muted = muted


func reset_dev_mix() -> void:
	set_dev_group_mix(&"ambience", 0.0, false)
	set_dev_group_mix(&"speaker", 0.0, false)
	set_dev_group_mix(&"sfx", 0.0, false)
	set_dev_group_mix(&"type", 0.0, false)


func get_dev_mix_snapshot() -> Dictionary:
	return {
		"ambience_db": dev_ambience_offset_db, "ambience_muted": dev_ambience_muted,
		"speaker_db": dev_speaker_offset_db, "speaker_muted": dev_speaker_muted,
		"sfx_db": dev_sfx_offset_db, "sfx_muted": dev_sfx_muted,
		"type_db": dev_type_offset_db, "type_muted": dev_type_muted,
	}


func get_dev_type_gain_db() -> float:
	return -80.0 if dev_type_muted else dev_type_offset_db


func is_dev_type_muted() -> bool:
	return dev_type_muted


func _apply_dev_amb_db(base_db: float) -> float:
	return -80.0 if dev_ambience_muted else clampf(base_db + dev_ambience_offset_db, -80.0, 0.0)


func _apply_dev_speaker_db(base_db: float) -> float:
	return -80.0 if dev_speaker_muted else clampf(base_db + dev_speaker_offset_db, -80.0, 0.0)


func _apply_dev_sfx_db(base_db: float) -> float:
	return -80.0 if dev_sfx_muted else clampf(base_db + dev_sfx_offset_db, -80.0, 0.0)


func _exit_tree() -> void:
	shutdown_streams()
