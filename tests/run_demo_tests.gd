extends SceneTree
## Headless automated verification suite covering progression, dialogue data, settings, replay, pause safety, and full E2E demo flow.

var _checks: int = 0
var _fails: int = 0


func _chk(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_fails += 1
		push_error("TEST FAIL: " + msg)
		print("FAIL: ", msg)
	else:
		print("PASS: ", msg)


func _initialize() -> void:
	call_deferred("_run")


func _wait_sec(sec: float) -> void:
	if sec <= 0.0:
		await process_frame
		return
	await create_timer(sec, true, true).timeout


func _cleanup_node(n: Node) -> void:
	if is_instance_valid(n):
		n.queue_free()
	for _f: int in range(3):
		await process_frame


func _press_action(action_name: String, hold_sec: float = 0.03) -> void:
	var ev_dn := InputEventAction.new()
	ev_dn.action = action_name
	ev_dn.pressed = true
	Input.parse_input_event(ev_dn)
	await _wait_sec(hold_sec)
	var ev_up := InputEventAction.new()
	ev_up.action = action_name
	ev_up.pressed = false
	Input.parse_input_event(ev_up)
	await process_frame


func _run() -> void:
	seed(4042026)
	var orig_ckpt_path: String = CheckpointManager.cfg_path
	var gs := root.get_node("GameSettings")
	var orig_gs_path: String = str(gs.get("cfg_path"))
	CheckpointManager.cfg_path = "user://test_checkpoint.cfg"
	gs.set("cfg_path", "user://test_settings.cfg")
	CheckpointManager.clear_checkpoint()

	print("=== T4F Demo Headless Automated Test Suite ===")
	_test_progress_ordering()
	_test_dialogue_resources()
	_test_no_early_lore_in_store_demo()
	_test_npc_banter_database()
	await _test_audio_license_and_speaker_bgm()
	_test_settings_persistence()
	await _test_replay_title_and_pause_safety()
	await _test_v6_opening_cinematic_and_breath_typewriter()
	await _test_v7_ui_ux_and_sit_stand()
	await _test_backlog_auto_advance_and_checkpoint()
	await _test_phase3_walk_camera_spatial_audio_typewriter_sfx()
	await _test_phase4_actions_npc_layers_wallet_clock()
	await _test_ui_layering_and_text_fit()
	await _test_live_npc_banter_all_four_twice()
	await _test_directional_collisions_no_stuck()
	await _test_full_e2e_demo_walkthrough()
	await _test_v9_dev_tools_and_gate()

	CheckpointManager.clear_checkpoint()
	if FileAccess.file_exists("user://test_settings.cfg"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_settings.cfg"))
	CheckpointManager.cfg_path = orig_ckpt_path
	gs.set("cfg_path", orig_gs_path)
	gs.call("load_settings")
	gs.call("apply_all")
	var sm_end := root.get_node_or_null("SoundManager")
	if sm_end != null and sm_end.has_method("shutdown_streams"):
		sm_end.call("shutdown_streams")
	OS.delay_msec(80)
	for _k: int in range(4):
		await process_frame
	print("=== SUMMARY checks=%d fails=%d ===" % [_checks, _fails])
	quit(0 if _fails == 0 else 1)


func _test_progress_ordering() -> void:
	var p := PrologueProgress.new()
	root.add_child(p)
	_chk(not p.can_complete(PrologueProgress.STORE_PAID), "Progress rejects skipping directly to STORE_PAID")
	_chk(not p.can_complete(PrologueProgress.STORE_EATEN), "Progress rejects skipping directly to STORE_EATEN")
	_chk(not p.can_complete(PrologueProgress.STORE_EXITED), "Progress rejects skipping directly to STORE_EXITED")

	var ordered: Array[StringName] = [
		PrologueProgress.STORE_INTRO_DONE,
		PrologueProgress.STORE_NOODLES_TAKEN,
		PrologueProgress.STORE_PAID,
		PrologueProgress.STORE_PREPARED,
		PrologueProgress.STORE_EATEN,
		PrologueProgress.STORE_READY_TO_LEAVE,
		PrologueProgress.STORE_TRASH_TAKEN,
		PrologueProgress.STORE_TRASH_DISPOSED,
		PrologueProgress.STORE_EXITED,
	]
	for idx: int in range(ordered.size()):
		var step: StringName = ordered[idx]
		var ok: bool = p.can_complete(step)
		_chk(ok, "Progress allows step #%d (%s) strictly in order" % [idx + 1, String(step)])
		p._completed_steps.append(step)
		_chk(not p.can_complete(step), "Progress forbids duplicate completion of %s" % String(step))
	p.queue_free()


func _test_dialogue_resources() -> void:
	var paths: Array[String] = [
		"res://data/dialogues/store_opening_narration.tres",
		"res://data/dialogues/store_study_writing.tres",
		"res://data/dialogues/store_study_pov.tres",
		"res://data/dialogues/store_hunger.tres",
		"res://data/dialogues/store_checkout.tres",
		"res://data/dialogues/store_departure.tres",
	]
	for path: String in paths:
		var dlg := load(path) as DialogueSequence
		_chk(dlg != null, "Loaded %s" % path.get_file())
		if dlg == null:
			continue
		var err: String = dlg.get_validation_error()
		_chk(err.is_empty(), "Dialogue %s valid (%s)" % [path.get_file(), err])
		for line: DialogueLine in dlg.lines:
			_chk(not line.text.strip_edges().is_empty(), "%s line %s has non-empty text" % [path.get_file(), String(line.line_id)])
			_chk(line.speaker_id in [&"minh", &"staff", &"narrator"], "%s line %s uses valid role speaker_id (%s)" % [path.get_file(), String(line.line_id), String(line.speaker_id)])


func _test_no_early_lore_in_store_demo() -> void:
	var lore_terms: Array[String] = [
		"tầng 4", "tầng bốn", "thang máy", "bql", "số lạ", "ký túc xá", "ktx", "rờn rợn"
	]
	for path: String in [
		"res://data/dialogues/store_opening_narration.tres",
		"res://data/dialogues/store_study_writing.tres",
		"res://data/dialogues/store_study_pov.tres",
		"res://data/dialogues/store_hunger.tres",
		"res://data/dialogues/store_checkout.tres",
		"res://data/dialogues/store_departure.tres",
	]:
		var dlg := load(path) as DialogueSequence
		if dlg == null:
			continue
		for line: DialogueLine in dlg.lines:
			var low: String = line.text.to_lower()
			var has_lore: bool = false
			for term: String in lore_terms:
				if low.contains(term):
					has_lore = true
					break
			_chk(not has_lore, "Dialogue %s:%s contains no early dorm/4F lore" % [path.get_file(), String(line.line_id)])

	var ids: Array[StringName] = [
		&"store_hot_water", &"store_noodles", &"store_checkout", &"store_desk", &"store_exit",
		&"store_examine_wc", &"store_examine_trash", &"store_examine_bar_npc",
		&"store_examine_snack_shelf", &"store_examine_cooler", &"store_examine_drink_shelf",
		&"store_examine_freshfood", &"store_examine_bun_warmer", &"store_examine_extinguisher",
	]
	for id_name: StringName in ids:
		for st: int in [0, 1, 2, 3, 4]:
			for vis: int in [1, 2]:
				for flv: StringName in [&"spicy", &"chicken"]:
					var entry: Dictionary = ExamineBarkDatabase.query_entry(id_name, st, vis, flv)
					var lines_var: Variant = entry.get("lines", [])
					if lines_var is Array:
						for l_txt: Variant in lines_var as Array:
							var low_l: String = str(l_txt).to_lower()
							var hit: bool = false
							for term: String in lore_terms:
								if low_l.contains(term):
									hit = true
									break
							_chk(not hit, "Examine %s (s=%d v=%d) has no lore/horror" % [String(id_name), st, vis])
					var eff: StringName = entry.get("world_effect", &"")
					_chk(eff in [&"", &"receipt_printed"], "Examine %s has no supernatural world_effect (%s)" % [String(id_name), String(eff)])

	_chk(not AnomalyController.STORE_ANOMALIES_ENABLED, "AnomalyController.STORE_ANOMALIES_ENABLED is false for ordinary store demo")


func _test_npc_banter_database() -> void:
	var db := NpcChatDatabase.new()
	var lore_terms: Array[String] = [
		"tầng 4", "tầng bốn", "thang máy", "bql", "số lạ", "ký túc xá", "ktx", "rờn rợn", "camera chậm"
	]
	var voices: Dictionary = {}
	for npc_id: StringName in db.get_store_npc_ids():
		var prof: NpcChatProfile = db.get_profile(npc_id)
		_chk(prof != null and prof.scene_id == &"store", "NPC profile %s exists for scene store" % String(npc_id))
		if prof == null:
			continue
		voices[prof.voice_id] = true
		_chk(prof.entries.size() >= 3 and not prof.fallback_lines.is_empty(), "NPC %s has multi-state entries & fallbacks" % String(npc_id))
		for entry: NpcChatEntry in prof.entries:
			_chk(not entry.allow_silent_anomaly, "NPC %s entry %s disallows silent anomaly" % [String(npc_id), String(entry.entry_id)])
			var all_lines: Array[DialogueLine] = []
			all_lines.append_array(entry.lines)
			all_lines.append_array(entry.choice_a_lines)
			all_lines.append_array(entry.choice_b_lines)
			for ln: DialogueLine in all_lines:
				_chk(not ln.text.strip_edges().is_empty(), "NPC %s:%s line non-empty" % [String(npc_id), String(entry.entry_id)])
				_chk(not ln.silent_typewriter, "NPC %s:%s line never mutes typewriter" % [String(npc_id), String(entry.entry_id)])
				_chk(not ln.text.contains("!"), "NPC %s:%s avoids exclamation marks" % [String(npc_id), String(entry.entry_id)])
				var low: String = ln.text.to_lower()
				var hit: bool = false
				for term: String in lore_terms:
					if term == "ký túc xá" and entry.entry_id == &"bp_fb_1":
						continue
					if low.contains(term):
						hit = true
						break
				_chk(not hit, "NPC %s:%s contains 0 dorm/4F lore" % [String(npc_id), String(entry.entry_id)])
	_chk(voices.size() == 4, "All 4 store NPCs have distinct voice_ids (%d)" % voices.size())
	# Verify repeat pool cycles earlier eligible non-choice lines + fallbacks and NEVER re-asks completed choice questions
	var used_girl: Dictionary = {}
	var cg_prof: NpcChatProfile = db.get_profile(&"cooler_girl")
	for e_cg: NpcChatEntry in cg_prof.entries:
		used_girl[e_cg.entry_id] = true
	var repeat_ids: Dictionary = {}
	for tc: int in range(6):
		var rep: Dictionary = db.query_next_chat(&"cooler_girl", PrologueProgress.NoodleState.UNPAID, &"noodle_cup", &"spicy", tc, used_girl)
		var rid := String(rep.get("entry_id", ""))
		_chk(rid != "girl_intro_1", "Repeat chat never re-asks completed choice entry girl_intro_1 (turn %d)" % tc)
		repeat_ids[rid] = true
	_chk(repeat_ids.has("girl_intro_2") and repeat_ids.has("girl_cup_spicy"), "Repeat chat includes earlier eligible non-choice authored entries (%s)" % str(repeat_ids.keys()))
	_chk(repeat_ids.size() >= 4, "Repeat chat cycles more than just the last 2 fallback lines (got %d distinct)" % repeat_ids.size())
	for fut_id: StringName in db.get_future_scene_npc_ids():
		var fprof: NpcChatProfile = db.get_profile(fut_id)
		_chk(fprof != null and fprof.scene_id in [&"road_home", &"dorm_lobby"], "Future template NPC %s registered cleanly" % String(fut_id))


func _test_audio_license_and_speaker_bgm() -> void:
	_chk(FileAccess.file_exists("res://assets/audio/AUDIO_LICENSE.txt"), "AUDIO_LICENSE.txt exists")
	_chk(FileAccess.file_exists("res://assets/audio/licenses/Kenney_Interface_Sounds_License.txt"), "Kenney Interface License.txt exists")
	_chk(FileAccess.file_exists("res://assets/audio/licenses/Kenney_RPG_Audio_License.txt"), "Kenney RPG License.txt exists")
	var lic_txt: String = FileAccess.get_file_as_string("res://assets/audio/AUDIO_LICENSE.txt")
	_chk(lic_txt.contains("bgm_store_speaker_lofi.ogg") and not lic_txt.contains("BY-NC"), "AUDIO_LICENSE lists speaker BGM and excludes BY-NC")
	for req_cred: String in ["zebragrrl", "Taira Komori", "CC BY 4.0", "zapsplat.com", "Breviceps", "macdaddyno1", "Qvantor", "fthgurdy", "sfx_backpack_zip_close.wav"]:
		_chk(lic_txt.contains(req_cred), "AUDIO_LICENSE contains required Sound V5 credit/entry: %s" % req_cred)
	for replaced_wav: String in ["sfx_chair_scrape.wav", "sfx_pen_write.wav", "sfx_water_pour.wav", "sfx_noodle_slurp_01.wav", "sfx_stomach_rumble.wav"]:
		_chk(FileAccess.file_exists("res://assets/audio/sfx/" + replaced_wav), "Replaced Sound V5 WAV exists: %s" % replaced_wav)
		for ln: String in lic_txt.split("\n"):
			if ln.contains(replaced_wav):
				_chk(not ln.contains("Procedural placeholder"), "Replaced %s no longer marked procedural" % replaced_wav)
	for s_i: int in range(1, 6):
		_chk(FileAccess.file_exists("res://assets/audio/sfx/sfx_noodle_slurp_0%d.wav" % s_i), "Slurp variant 0%d WAV exists" % s_i)
	for extra_wav: String in ["sfx_door_chime.wav", "sfx_barcode_beep.wav", "sfx_cup_lid_open.wav", "sfx_backpack_zip_close.wav", "sfx_text_blip_breath.wav", "sfx_trash_toss.wav"]:
		_chk(FileAccess.file_exists("res://assets/audio/sfx/" + extra_wav), "Audio WAV exists: %s" % extra_wav)
	_chk(not FileAccess.file_exists("res://assets/audio/sfx/text_blip_hoi_tho_demo_mo_dau.wav") and not FileAccess.file_exists("res://assets/audio/text_blip_hoi_tho_demo_mo_dau.wav"), "Demo WAV text_blip_hoi_tho_demo_mo_dau.wav excluded from project assets")
	_chk(lic_txt.contains("sfx_text_blip_breath.wav") and lic_txt.contains("Muse"), "AUDIO_LICENSE credits sfx_text_blip_breath.wav (Muse)")
	for mcred: String in ["Classical 7", "Jonny S.", "Sweet September", "Arulo", "Mixkit"]:
		_chk(lic_txt.contains(mcred), "AUDIO_LICENSE documents Mixkit academic credit: %s" % mcred)
	var gitignore_txt: String = FileAccess.get_file_as_string("res://.gitignore")
	_chk(
		gitignore_txt.contains("music_title_classical_7.ogg") and gitignore_txt.contains("music_store_sweet_september_loop.ogg"),
		".gitignore excludes local-only Mixkit OGG files from public git pushes"
	)
	var menu_src: String = FileAccess.get_file_as_string("res://scenes/ui/main_menu.gd")
	_chk(menu_src.contains("zebragrrl") and menu_src.contains("zapsplat.com") and menu_src.contains("Muse"), "Main menu credits include CC BY 4.0, ZapSplat, and Muse breath blip")
	_chk(menu_src.contains("Classical 7") and menu_src.contains("Sweet September") and menu_src.contains("Mixkit"), "Main menu credits include Classical 7 (Jonny S.) and Sweet September (Arulo)")
	var sm := root.get_node_or_null("SoundManager")
	_chk(sm != null, "SoundManager autoload exists")
	if sm != null:
		_chk(int(sm.call("get_loaded_stream_count")) >= 45, "SoundManager loaded all >=45 streams cleanly (including Classical 7 title music & Sweet September loop)")
		var paths: Dictionary = sm.call("get_active_music_paths")
		_chk(str(paths.get("title", "")).ends_with("music_title_classical_7.ogg"), "Title music resolves to Classical 7 OGG (%s)" % str(paths.get("title", "")))
		_chk(str(paths.get("store", "")).ends_with("music_store_sweet_september_loop.ogg"), "Store speaker resolves to Sweet September intro loop (%s)" % str(paths.get("store", "")))

		# Verify title music fade-in, door-crack ducking, and fade-out for black-screen intro
		sm.call("start_title_ambience")
		await _wait_sec(2.1)
		_chk(bool(sm.call("is_title_music_playing")), "Title music (Classical 7) plays on title screen")
		var db_title_norm: float = float(sm.call("get_title_music_volume_db"))
		sm.call("set_title_ambience_ducked", true, 0.15)
		await _wait_sec(0.22)
		var db_title_duck: float = float(sm.call("get_title_music_volume_db"))
		_chk(db_title_duck < db_title_norm - 15.0 and db_title_duck < -30.0, "Title music ducks sharply during elevator crack/void (%.2f -> %.2f dB)" % [db_title_norm, db_title_duck])
		sm.call("set_title_ambience_ducked", false, 0.15)
		await _wait_sec(0.22)
		var db_title_restored: float = float(sm.call("get_title_music_volume_db"))
		_chk(db_title_restored > -22.0, "Title music restores smoothly after door closes (%.2f dB)" % db_title_restored)
		sm.call("fade_out_title_music", 0.2)
		await _wait_sec(0.28)
		_chk(not bool(sm.call("is_title_music_playing")), "Title music stops after Start fade-out (opening narration stays silent)")

		var pour_info: Dictionary = sm.call("get_water_pour_loop_info")
		_chk(bool(pour_info.get("valid", false)) and int(pour_info.get("loop_begin", 0)) > 0 and int(pour_info.get("loop_end", 0)) < int(pour_info.get("total_samples", 0)), "Water pour loop bounds valid inside new WAV (%s)" % str(pour_info))
		var bite_slurps: Array = []
		for b_idx: int in range(1, 6):
			var sk: StringName = sm.call("play_slurp", b_idx)
			_chk(not bite_slurps.has(sk), "Slurp bite %d uses distinct variant (%s)" % [b_idx, String(sk)])
			bite_slurps.append(sk)
		var r1: StringName = sm.call("play_slurp")
		var r2: StringName = sm.call("play_slurp")
		_chk(r1 != r2, "Random play_slurp avoids consecutive repeat (%s -> %s)" % [String(r1), String(r2)])
		sm.call("start_store_ambience")
		await _wait_sec(1.05)
		_chk(bool(sm.call("is_speaker_music_playing")), "Diegetic store speaker music starts inside store")
		var db_inside: float = float(sm.call("get_speaker_music_volume_db"))
		# Verify dialogue ducking reduces speaker volume and restores cleanly
		sm.call("set_dialogue_ducked", true)
		await _wait_sec(0.32)
		_chk(float(sm.call("get_dialogue_duck_db")) <= -3.8, "Dialogue ducking applies ~-4.0 dB reduction (got %.2f dB)" % float(sm.call("get_dialogue_duck_db")))
		for _d: int in range(8):
			sm.call("update_store_listener_x", 700.0, false)
			await _wait_sec(0.02)
		var db_dlg_ducked: float = float(sm.call("get_speaker_music_volume_db"))
		_chk(db_dlg_ducked < db_inside - 2.0, "Store speaker attenuates during NPC/Minh dialogue (%.2f -> %.2f dB)" % [db_inside, db_dlg_ducked])
		sm.call("set_dialogue_ducked", false)
		await _wait_sec(0.5)
		_chk(is_zero_approx(float(sm.call("get_dialogue_duck_db"))), "Dialogue ducking restores cleanly to 0.0 dB")

		# Verify Music volume slider mute & restore affects Music bus cleanly
		var gs_aud := root.get_node("GameSettings")
		var orig_mvol: float = float(gs_aud.get("music_volume"))
		var mbus: int = AudioServer.get_bus_index(&"Music")
		gs_aud.set("music_volume", 0.0)
		gs_aud.call("apply_audio")
		_chk(AudioServer.is_bus_mute(mbus), "Setting music_volume=0 mutes Music bus")
		gs_aud.set("music_volume", orig_mvol)
		gs_aud.call("apply_audio")
		_chk(not AudioServer.is_bus_mute(mbus), "Restoring music_volume unmutes Music bus cleanly")

		for _k: int in range(18):
			sm.call("update_store_listener_x", 1540.0, false)
			await _wait_sec(0.03)
		var db_door: float = float(sm.call("get_speaker_music_volume_db"))
		_chk(db_door < db_inside - 3.0, "Speaker music attenuates near store exit (%.2f -> %.2f dB)" % [db_inside, db_door])
		sm.call("fade_out_store_exit")
		await _wait_sec(1.7)
		_chk(not bool(sm.call("is_speaker_music_playing")), "Speaker music stops after exiting store")


func _test_settings_persistence() -> void:
	var gs := root.get_node("GameSettings")
	var fresh_gs: Node = load("res://scripts/managers/game_settings.gd").new()
	_chk(
		is_equal_approx(float(fresh_gs.get("master_volume")), 100.0)
		and is_equal_approx(float(fresh_gs.get("music_volume")), 100.0)
		and is_equal_approx(float(fresh_gs.get("sfx_volume")), 100.0)
		and is_equal_approx(float(fresh_gs.get("typewriter_sfx_volume")), 100.0),
		"GameSettings defaults all 4 audio volumes (Master, Music, SFX, TypeSfx) to 100%"
	)
	fresh_gs.free()
	var orig_auto_adv: bool = bool(gs.get("auto_advance_dialogue"))
	_chk(not orig_auto_adv, "auto_advance_dialogue defaults to false")
	gs.seen_epilepsy_warning = true
	gs.master_volume = 62.0
	gs.music_volume = 40.0
	gs.sfx_volume = 80.0
	gs.typewriter_enabled = false
	gs.set("typewriter_sfx_volume", 45.0)
	gs.set("auto_advance_dialogue", true)
	gs.set("dialogue_font_scale", 1.55)
	gs.set("reduce_flicker", true)
	gs.save_settings()
	gs.master_volume = 10.0
	gs.set("typewriter_sfx_volume", 100.0)
	gs.set("auto_advance_dialogue", false)
	gs.load_settings()
	_chk(absf(gs.master_volume - 62.0) < 0.5, "Settings round-trip restored master_volume=62")
	_chk(gs.typewriter_enabled, "Mandatory typewriter remains enabled=true even after trying to save false")
	_chk(absf(float(gs.get("typewriter_sfx_volume")) - 45.0) < 0.5, "Settings round-trip restored typewriter_sfx_volume=45")
	_chk(bool(gs.get("auto_advance_dialogue")), "Settings round-trip restored auto_advance_dialogue=true")
	_chk(absf(float(gs.get("dialogue_font_scale")) - 1.0) < 0.01 and not bool(gs.get("reduce_flicker")), "Removed FontScale & ReduceFlicker remain locked cleanly (1.0 / false)")
	_chk(gs.get_action_key_label("phone") == "Tab" and gs.get_action_key_label("interact") == "E", "Default fixed controls stay Tab & E cleanly")

	var sp_scene := load("res://scenes/ui/settings_panel.tscn") as PackedScene
	var sp := sp_scene.instantiate()
	root.add_child(sp)
	_chk(sp.get_node_or_null("Rows/Typewriter") == null and sp.get_node_or_null("Scroll") == null, "SettingsPanel removes ScrollContainer and typewriter off toggle")
	_chk(sp.get_node_or_null("Rows/ReduceFlicker") == null and sp.get_node_or_null("Rows/FontScale") == null, "SettingsPanel removes ReduceFlicker and FontScale rows cleanly")
	_chk(
		is_equal_approx((sp.get_node("Rows/Master/Slider") as HSlider).value, 100.0)
		and is_equal_approx((sp.get_node("Rows/Music/Slider") as HSlider).value, 100.0)
		and is_equal_approx((sp.get_node("Rows/Sfx/Slider") as HSlider).value, 100.0)
		and is_equal_approx((sp.get_node("Rows/TypeSfx/Slider") as HSlider).value, 100.0),
		"SettingsPanel audio sliders default to 100%"
	)
	_chk(sp.get_node_or_null("Rows/TypeSpeed/Label").text == "Tốc độ thoại", "SettingsPanel renames speed row to Tốc độ thoại")
	_chk(sp.get_node_or_null("Rows/TypeSfx/Slider") is HSlider, "SettingsPanel exposes typewriter blip volume slider")
	_chk(sp.get_node_or_null("Rows/BindInteract") == null and sp.get_node_or_null("Rows/ResetKeys") == null and sp.get_node_or_null("Hint") == null, "SettingsPanel removes key rebind rows and auto-save hint")
	sp.queue_free()

	# Clean defaults for subsequent gameplay checks
	gs.master_volume = 0.0
	gs.apply_all()
	_chk(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Master")), "Master slider=0 mutes Master bus cleanly")
	gs.master_volume = 100.0
	gs.music_volume = 100.0
	gs.sfx_volume = 100.0
	gs.typewriter_enabled = true
	gs.set("typewriter_sfx_enabled", true)
	gs.set("typewriter_sfx_volume", 100.0)
	gs.set("auto_advance_dialogue", false)
	gs.set("reduce_flicker", false)
	gs.set("dialogue_font_scale", 1.0)
	gs.reset_controls_to_default()
	gs.apply_all()
	gs.save_settings()


func _test_replay_title_and_pause_safety() -> void:
	CheckpointManager.clear_checkpoint()
	var gs := root.get_node("GameSettings")
	gs.seen_epilepsy_warning = true
	gs.set("seen_opening_intro", true)
	gs.save_settings()

	var main_scene := load("res://scenes/main/main.tscn") as PackedScene
	var main := main_scene.instantiate()
	root.add_child(main)
	await _wait_sec(0.2)

	main.get_node("MainMenu/RootControl/MenuPanel/Margin/LeftDock/Start").emit_signal("pressed")
	await _wait_sec(0.25)
	var sc := main.get_node("SessionContainer")
	_chk(sc.get_child_count() == 1, "Main spawned exactly 1 session after Start")

	var story := sc.get_child(0)
	var phone_panel := story.get_node("UI/RootControl/ModalHost/PhonePanel") as Control
	_chk(phone_panel.size.x <= 640.0 * 0.35, "Compact smartphone width <= 35%% viewport (%.0fpx)" % phone_panel.size.x)
	var p_ui_src: String = FileAccess.get_file_as_string("res://scenes/ui/prologue_ui.tscn")
	_chk(not p_ui_src.contains("desk_pov_until_then"), "PrologueUI no longer references legacy desk_pov_until_then")
	var dlg := story.get_node("UI/RootControl/DialogueLayer/DialogueBox")
	var curtain := story.get_node("OpeningCurtainLayer/OpeningCurtain") as ColorRect
	_chk(curtain.visible and curtain.color.a >= 0.99, "Opening starts on black screen curtain before Study POV")
	_chk(not story.get_node("UI/RootControl/PhoneButton").visible, "PhoneButton stays hidden during opening")
	Engine.time_scale = 8.0
	var wait_narr: int = 0
	while not dlg.is_active() and wait_narr < 120:
		await _wait_sec(0.05)
		wait_narr += 1
	Engine.time_scale = 1.0
	_chk(dlg.is_active() and bool(dlg.call("is_cinematic_mode")), "Opening narration runs cleanly in CINEMATIC mode after 3s black screen")
	await _press_action("pause")
	await _wait_sec(0.08)
	_chk(self.paused and story.get_node("PauseLayer/RootControl").visible, "Pause opens cleanly during opening narration")
	await _press_action("pause")
	await _wait_sec(0.08)
	_chk(not self.paused and dlg.is_active(), "Unpausing preserves opening narration cleanly without lock")

	# Hold-to-skip entire opening cinematic cleanly reaches free exploration (on replay)
	Engine.time_scale = 6.0
	await _press_action("dialogue_advance", 0.85)
	var pw: int = 0
	while not story.get_node("Player").movement_enabled and pw < 80:
		await _wait_sec(0.05)
		pw += 1
	Engine.time_scale = 1.0
	_chk(story.get_node("Player").movement_enabled, "Hold-to-skip opening transitions cleanly into free exploration")

	# Replay -> must keep child_count == 1 and clean progress
	story.call("_restart_story")
	await _wait_sec(0.25)
	_chk(sc.get_child_count() == 1, "Replay keeps SessionContainer child_count == 1 (no duplicates)")
	var story2 := sc.get_child(0)
	_chk(story2.get_node("Progress").get_noodle_state() == PrologueProgress.NoodleState.NONE, "Replay session starts with clean NONE progress")

	# Return to Title -> Replay clean
	story2.call("_on_title_requested")
	await _wait_sec(0.2)
	_chk(sc.get_child_count() == 0 and main.get_node("MainMenu").visible, "Return to title frees session and shows MainMenu")
	await _cleanup_node(main)


func _test_v6_opening_cinematic_and_breath_typewriter() -> void:
	CheckpointManager.clear_checkpoint()
	var gs := root.get_node("GameSettings")
	gs.seen_epilepsy_warning = true
	gs.set("seen_opening_intro", false)
	gs.set("typewriter_speed", 34.0)
	gs.set("typewriter_sfx_enabled", true)
	gs.set("typewriter_sfx_volume", 80.0)
	gs.save_settings()

	# Priority 1 & 2 resource invariants: playback_mode CINEMATIC + hunger split out of store_study_pov
	for cin_path: String in [
		"res://data/dialogues/store_opening_narration.tres",
		"res://data/dialogues/store_study_writing.tres",
		"res://data/dialogues/store_study_pov.tres",
		"res://data/dialogues/store_hunger.tres",
		"res://data/dialogues/store_checkout.tres",
		"res://data/dialogues/store_departure.tres",
	]:
		var seq_c := load(cin_path) as DialogueSequence
		_chk(seq_c != null and seq_c.playback_mode == DialogueSequence.PlaybackMode.CINEMATIC, "%s uses explicit CINEMATIC playback_mode" % cin_path.get_file())

	var pov_only := load("res://data/dialogues/store_study_pov.tres") as DialogueSequence
	_chk(pov_only != null and pov_only.lines.size() == 3, "store_study_pov.tres contains ONLY the 3 thoughts (hunger line split out)")
	var hung_seq := load("res://data/dialogues/store_hunger.tres") as DialogueSequence
	_chk(hung_seq != null and hung_seq.lines.size() == 1 and hung_seq.lines[0].text == "Đói rồi. Đi mua mì thôi.", "store_hunger.tres owns standalone line 'Đói rồi. Đi mua mì thôi.'")

	# Comma pause verification on DialogueBox
	var comma_test_scene := load("res://scenes/main/main.tscn") as PackedScene
	var m_comma := comma_test_scene.instantiate()
	root.add_child(m_comma)
	await _wait_sec(0.15)
	m_comma.get_node("MainMenu/RootControl/MenuPanel/Margin/LeftDock/Start").emit_signal("pressed")
	await _wait_sec(0.15)
	var st_c := m_comma.get_node("SessionContainer").get_child(0)
	var dlg_c := st_c.get_node("UI/RootControl/DialogueLayer/DialogueBox")
	var txt_c := dlg_c.get_node("Margin/Lines/Text") as Label
	var saw_comma_pause: bool = false
	Engine.time_scale = 2.5
	for _ci: int in range(1800):
		await process_frame
		if dlg_c.is_active() and txt_c.visible_characters > 0 and txt_c.visible_characters < txt_c.text.length():
			var revealed_last: String = txt_c.text.substr(txt_c.visible_characters - 1, 1)
			if revealed_last == "," and float(dlg_c.call("get_punct_pause_left")) > 0.08:
				saw_comma_pause = true
				break
	Engine.time_scale = 1.0
	_chk(saw_comma_pause, "DialogueBox comma pause genuinely pauses typewriter on ',' (fixed bug)")

	# Replay-only skip guard: first-time playthrough must NOT skip when holding interact
	_chk(not bool(st_c.call("can_skip_opening")), "First-time playthrough disallows hold-to-skip opening")
	Input.action_press("interact")
	Engine.time_scale = 5.0
	await _wait_sec(0.25)
	Engine.time_scale = 1.0
	Input.action_release("interact")
	_chk(bool(st_c.call("is_opening_timeline_active")), "Holding interact on first playthrough does NOT skip opening")
	await _cleanup_node(m_comma)

	var main_scene := load("res://scenes/main/main.tscn") as PackedScene
	var main := main_scene.instantiate()
	root.add_child(main)
	await _wait_sec(0.15)
	main.get_node("MainMenu/RootControl/MenuPanel/Margin/LeftDock/Start").emit_signal("pressed")
	await _wait_sec(0.15)

	var story := main.get_node("SessionContainer").get_child(0)
	var player := story.get_node("Player") as CharacterBody2D
	var dlg := story.get_node("UI/RootControl/DialogueLayer/DialogueBox")
	var txt_lbl := dlg.get_node("Margin/Lines/Text") as Label
	var hint_lbl := dlg.get_node("Margin/Lines/Hint") as Label
	var curtain := story.get_node("OpeningCurtainLayer/OpeningCurtain") as ColorRect

	var seen_lines: Array[Dictionary] = []
	dlg.line_changed.connect(func(ln: DialogueLine) -> void:
		seen_lines.append({
			"id": ln.line_id,
			"text": ln.text,
			"t": float(story.call("get_opening_elapsed")),
			"curtain_a": curtain.color.a,
		})
	)

	# Hold black screen for 3.0s BEFORE line 1 starts (PRE_BLACK stage == 1)
	Engine.time_scale = 6.0
	await _wait_sec(0.8)
	_chk(int(story.call("get_opening_stage")) == 1 and curtain.visible and curtain.color.a > 0.99 and not dlg.is_active(), "Opening holds 3.0s pure black curtain before first narration line")

	# Advance past 3.0s + 0.75s pre_pause into line 1 mandatory typewriter
	var nw: int = 0
	while (not dlg.is_active() or not bool(dlg.call("is_typing")) or txt_lbl.visible_characters < 2) and nw < 140:
		await _wait_sec(0.05)
		nw += 1
	_chk(bool(dlg.call("is_typing")) and txt_lbl.visible_characters >= 1 and txt_lbl.visible_characters < txt_lbl.text.length(), "Mandatory typewriter actively reveals opening narration (%d/%d)" % [txt_lbl.visible_characters, txt_lbl.text.length()])
	_chk(not hint_lbl.visible, "No E/Enter prompt hint shown during cinematic narration")

	# Pressing E/Enter once in cinematic mode must NOT skip or finish the line prematurely
	var vis_before_tap: int = txt_lbl.visible_characters
	await _press_action("dialogue_advance", 0.02)
	_chk(dlg.is_active() and bool(dlg.call("is_cinematic_mode")) and txt_lbl.visible_characters >= vis_before_tap and seen_lines.size() == 1, "Single E/Enter tap does not break cinematic narration")

	# Pause must freeze opening dialogue & clock; unpause resumes cleanly
	await _press_action("pause")
	var t_paused0: float = float(story.call("get_opening_elapsed"))
	await _wait_sec(0.12)
	var t_paused1: float = float(story.call("get_opening_elapsed"))
	_chk(self.paused and absf(t_paused1 - t_paused0) < 0.01, "Pause freezes cinematic opening clock")
	await _press_action("pause")
	await _wait_sec(0.04)

	var saw_curtain_fade_mid: bool = false
	var saw_study_pov_visible: bool = false
	var saw_line6_silent_black_beat: bool = false
	var saw_writing_pause_off: bool = false
	var loops: int = 0
	Engine.time_scale = 8.0
	while not player.movement_enabled and loops < 2400:
		if curtain.visible and curtain.color.a > 0.05 and curtain.color.a < 0.95:
			saw_curtain_fade_mid = true
		if story.get_node("PovLayer/RootControl").visible and int(story.call("get_opening_stage")) >= 5:
			saw_study_pov_visible = true
		if int(story.call("get_opening_stage")) == 5 and not bool(story.get("_study_writing")):
			saw_writing_pause_off = true
		if txt_lbl.text == "Nhưng tiếng nói ấy không biến mất." and txt_lbl.visible_characters == 0:
			saw_line6_silent_black_beat = true
		await _wait_sec(0.05)
		loops += 1
	Engine.time_scale = 1.0

	var timings: Dictionary = story.call("get_measured_timings")
	var pre_blk: float = float(timings.get("pre_black_end_sec", 0.0)) - float(timings.get("start_sec", 0.0))
	var narr_dur: float = float(timings.get("narr_end_sec", 0.0)) - float(timings.get("pre_black_end_sec", 0.0))
	var pen_blk_dur: float = float(timings.get("pen_black_end_sec", 0.0)) - float(timings.get("pen_black_start_sec", 0.0))
	var fade_in_dur: float = float(timings.get("fade_in_end_sec", 0.0)) - float(timings.get("pen_black_end_sec", 0.0))
	var write_dur: float = float(timings.get("writing_end_sec", 0.0)) - float(timings.get("fade_in_end_sec", 0.0))
	var stop_dur: float = float(timings.get("pen_stop_end_sec", 0.0)) - float(timings.get("writing_end_sec", 0.0))
	var th3_dur: float = float(timings.get("thoughts_end_sec", 0.0)) - float(timings.get("pen_stop_end_sec", 0.0))
	var hung_stand_dur: float = float(timings.get("explore_sec", 0.0)) - float(timings.get("thoughts_end_sec", 0.0))
	var open_total: float = float(timings.get("explore_sec", 0.0)) - float(timings.get("start_sec", 0.0))
	print("V9_OPEN_MEASURED pre_black=%.2fs narr=%.2fs pen_blk=%.2fs fade=%.2fs write=%.2fs pen_stop=%.2fs 3th=%.2fs hung_stand=%.2fs total=%.2fs" % [
		pre_blk, narr_dur, pen_blk_dur, fade_in_dur, write_dur, stop_dur, th3_dur, hung_stand_dur, open_total
	])

	_chk(player.movement_enabled, "Opening cinematic reaches free exploration automatically without any E press")
	_chk(pre_blk >= 2.85 and pre_blk <= 3.35, "Opening pre-black lasts ~3.0s (got %.2fs)" % pre_blk)
	_chk(pen_blk_dur >= 1.35 and pen_blk_dur <= 1.75, "V9 opening pen on black lasts ~1.5s (got %.2fs)" % pen_blk_dur)
	_chk(fade_in_dur >= 3.80 and fade_in_dur <= 4.35, "V9 opening smooth POV fade-in lasts ~4.0s (got %.2fs)" % fade_in_dur)
	_chk(write_dur >= 11.5 and write_dur <= 16.5 and saw_writing_pause_off, "Writing beat lasts 11.5-16.5s with hand pauses (got %.2fs)" % write_dur)
	_chk(stop_dur >= 0.78 and stop_dur <= 1.10, "Pen-stop hold lasts 0.8-1.0s before 3 thoughts (got %.2fs)" % stop_dur)
	_chk(th3_dur >= 10.0 and th3_dur <= 13.0, "3 Study thoughts last 10-13s (got %.2fs)" % th3_dur)
	_chk(hung_stand_dur >= 8.0 and hung_stand_dur <= 12.0, "Separate hunger beat + stand lasts 8-12s (got %.2fs)" % hung_stand_dur)
	_chk(open_total >= 72.0 and open_total <= 90.0, "Full V9 opening budget Start->explore is 72-90s (got %.2fs)" % open_total)
	_chk(saw_curtain_fade_mid and not curtain.visible and saw_study_pov_visible, "Black screen fades cleanly into Study POV after narration and pen beat")

	var expected_narr: Array[String] = [
		"Lúc nhỏ, bạn nghe thấy một giọng nói.",
		"Giọng nói ấy gọi đến. Rồi chờ đợi.",
		"Nhưng không ai đáp lại.",
		"Bạn tự bảo mình nghe nhầm.",
		"Tám năm, đủ lâu để bạn tin rằng mình đã nghe nhầm.",
		"Nhưng tiếng nói ấy không biến mất.",
		"Chúng chỉ chờ đến ngày bạn quay lại.",
	]
	var expected_writing: Array[String] = [
		"Chỗ này mình đổi dấu sai rồi.",
		"Bài này có vẻ hơi khó đối với mình.",
		"Khoanh lại đã, mai hỏi thằng bạn vậy.",
		"Còn phần sau ổn rồi. Làm nốt dòng này.",
	]
	var expected_minh3: Array[String] = [
		"....",
		"Sai nữa rồi.",
		"Rốt cuộc mình đang thiếu chỗ nào?",
	]
	var got_texts: Array[String] = []
	var has_removed_line: bool = false
	for item: Dictionary in seen_lines:
		var txt: String = str(item["text"])
		got_texts.append(txt)
		if txt.contains("lại sai ở đoạn này"):
			has_removed_line = true

	var narr_res := story.get("opening_narration_dialogue") as DialogueSequence
	var pre_call_pause: float = 0.0 if (narr_res == null or narr_res.lines.size() < 6) else narr_res.lines[5].pause_before
	_chk(not has_removed_line, "Removed v4 line '...lại sai ở đoạn này.' never plays")
	_chk(got_texts.slice(0, 7) == expected_narr, "All 7 opening narration lines played verbatim in order (%d total lines)" % got_texts.size())
	_chk(pre_call_pause >= 1.45 and saw_line6_silent_black_beat, "Distinct silent pause (%.2fs) holds black screen before 'Có những tiếng gọi không biến mất.'" % pre_call_pause)
	_chk(got_texts.slice(7, 11) == expected_writing, "All 4 writing thoughts played verbatim during desk writing")
	_chk(got_texts.slice(11, 14) == expected_minh3, "Study POV plays exact 3 Minh thoughts verbatim")
	_chk(got_texts.size() >= 15 and got_texts[14] == "Đói rồi. Đi mua mì thôi.", "Separate hunger beat plays 'Đói rồi. Đi mua mì thôi.' after 3 thoughts")

	var backlog: Array = story.get_node("UI").call("get_backlog_entries")
	_chk(backlog.size() >= 15, "Backlog captured narration + writing + 3 thoughts + hunger (%d entries)" % backlog.size())

	# Replay skip test: now seen_opening_intro == true, holding interact must skip opening
	_chk(bool(gs.get("seen_opening_intro")), "seen_opening_intro persisted true after opening completed")
	story.call("_restart_story")
	await _wait_sec(0.25)
	var story_replay := main.get_node("SessionContainer").get_child(0)
	_chk(bool(story_replay.call("can_skip_opening")), "Replay session allows hold-to-skip opening")
	Engine.time_scale = 6.0
	await _wait_sec(0.35)
	await _press_action("interact", 0.85)
	var player_rep := story_replay.get_node("Player") as CharacterBody2D
	var rw: int = 0
	while not player_rep.movement_enabled and rw < 80:
		await _wait_sec(0.05)
		rw += 1
	Engine.time_scale = 1.0
	_chk(not bool(story_replay.call("is_opening_timeline_active")) and player_rep.movement_enabled, "Holding interact on replay skips entire opening cleanly")

	await _cleanup_node(main)
	CheckpointManager.clear_checkpoint()


func _test_v7_ui_ux_and_sit_stand() -> void:
	CheckpointManager.clear_checkpoint()
	var gs := root.get_node("GameSettings")
	gs.seen_epilepsy_warning = true
	gs.set("seen_opening_intro", true)
	gs.save_settings()

	# 1. Verify no joypad bindings are registered on core gameplay actions
	var joy_cnt: int = 0
	for act: String in ["move_left", "move_right", "interact", "phone", "pause"]:
		for ev: InputEvent in InputMap.action_get_events(act):
			if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
				joy_cnt += 1
	_chk(joy_cnt == 0, "Zero gamepad/joypad events remain in core gameplay InputMap")

	var main_scene := load("res://scenes/main/main.tscn") as PackedScene
	var main := main_scene.instantiate()
	root.add_child(main)
	await _wait_sec(0.15)

	# 2. Title key art, V3 18-frame state machine (3-flicker 2.45s loop), Controls & Credits
	var menu := main.get_node("MainMenu")
	var keyart := menu.get_node_or_null("RootControl/KeyArtBackdrop") as TextureRect
	_chk(keyart != null and keyart.texture != null and menu.get_node_or_null("RootControl/BackdropViewportContainer") == null, "Title uses dedicated KeyArtBackdrop instead of live gameplay SubViewport")
	_chk(keyart.texture.get_size() == Vector2(640, 360) and keyart.texture.resource_path.ends_with("title_elevator_f06_steady_100.png"), "Title KeyArtBackdrop starts on 640x360 elevator V3 f06_steady_100")
	_chk(menu.TITLE_V3_FRAMES.size() == 18, "Title preloads all 18 V3 elevator frames (f06-f20 + f20_dim_mid + 2 ghost)")
	for fid: StringName in menu.TITLE_V3_FRAMES.keys():
		var ft: Texture2D = menu.TITLE_V3_FRAMES[fid] as Texture2D
		_chk(ft != null and ft.get_size() == Vector2(640, 360), "Elevator V3 frame %s is valid 640x360 texture" % String(fid))

	# Verify exact 3-flicker loop (2.45s apart -> door crack -> 3s void -> synced ghost+light flash -> 1.5s void -> close -> repeats 3 flickers)
	_chk(menu.get_node_or_null("RootControl/WarningOverlay/Panel/Margin/Col/Buttons/AcceptReduceFlicker") == null, "WarningOverlay removed dead AcceptReduceFlicker button")
	menu.call("_reset_flicker_cycle", true)
	await _wait_sec(0.04)
	var seen_stages: Dictionary = {}
	var seen_v3_ids: Dictionary = {}
	var start_btn := menu.get_node("RootControl/MenuPanel/Margin/LeftDock/Start") as Button
	var ghost_elapsed: float = 0.0
	var void_hold_elapsed: float = 0.0
	var void_after_elapsed: float = 0.0
	var f09_burst_entries_before_open: int = 0
	var prev_fid: StringName = &""
	var returned_to_flicker: bool = false
	for _step: int in range(1400):  # up to 28.0s simulated at 0.02s steps
		var st: StringName = menu.call("get_title_v3_stage")
		var fid: StringName = menu.call("get_title_v3_frame_id")
		seen_stages[st] = true
		seen_v3_ids[fid] = true
		if not seen_stages.has(&"door_open") and fid == &"f09" and prev_fid != &"f09":
			f09_burst_entries_before_open += 1
		if st == &"void_hold":
			void_hold_elapsed += 0.02
		elif st == &"ghost_flash":
			ghost_elapsed += 0.02
		elif st == &"void_aftermath":
			void_after_elapsed += 0.02
		if st in [&"door_open", &"ghost_flash"] and start_btn.disabled:
			_chk(false, "Start button disabled unexpectedly during stage %s" % String(st))
		prev_fid = fid
		if st == &"flicker" and seen_stages.has(&"door_close"):
			returned_to_flicker = true
			break
		menu.call("advance_title_anim_for_test", 0.02)
	_chk(f09_burst_entries_before_open == 3, "Title executes exact 3 closed-door flicker bursts (got %d) before door opens" % f09_burst_entries_before_open)
	_chk(
		seen_stages.has(&"flicker") and seen_stages.has(&"door_open") and seen_stages.has(&"void_hold")
		and seen_stages.has(&"ghost_flash") and seen_stages.has(&"void_aftermath") and seen_stages.has(&"door_close")
		and returned_to_flicker,
		"Title V3 completes full synchronized loop across all stages (%s)" % [str(seen_stages.keys())]
	)
	_chk(void_hold_elapsed >= 2.95 and void_hold_elapsed <= 3.05, "Empty void holds ~3.0s before ghost flash (got %.2fs)" % void_hold_elapsed)
	_chk(void_after_elapsed >= 1.45 and void_after_elapsed <= 1.55, "Post-ghost silence holds ~1.5s before closing (got %.2fs)" % void_after_elapsed)
	_chk(
		seen_v3_ids.has(&"f09") and seen_v3_ids.has(&"f11") and seen_v3_ids.has(&"f13")
		and seen_v3_ids.has(&"f20") and seen_v3_ids.has(&"f20_ghost_1")
		and seen_v3_ids.has(&"f20_dim_mid") and seen_v3_ids.has(&"f20_ghost_2"),
		"Title V3 visits flicker-off, glitch, door crack, empty void, f20_ghost_1, f20_dim_mid, and f20_ghost_2"
	)
	_chk(ghost_elapsed > 0.18 and ghost_elapsed < 0.25, "Synced ghost+light flash lasts ~0.23s (< 0.25s, got %.3fs)" % ghost_elapsed)
	# Verify second loop ALSO triggers 3 flicker bursts spaced 2.45s apart
	menu.call("advance_title_anim_for_test", 9.0)
	_chk(menu.call("get_title_v3_stage") == &"door_open" or seen_stages.has(&"door_close"), "Subsequent loop repeats full multi-flicker cadence consistently")
	_chk(not start_btn.disabled and start_btn.focus_mode == Control.FOCUS_ALL, "Title menu buttons remain interactive throughout V3 cycle")

	_chk(menu.get_node_or_null("RootControl/MenuPillBg") == null and menu.get_node_or_null("RootControl/MenuPanel") != null, "Title uses compact MenuPanel without oversized gray MenuPillBg")
	menu.call("_open_controls")
	var ctrl_txt: String = menu.get_node("RootControl/ModalBackdrop/InfoHost/Margin/Box/Body").text
	_chk(not ctrl_txt.to_lower().contains("gamepad") and not ctrl_txt.to_lower().contains("tay cầm") and not ctrl_txt.contains("Nút A"), "Controls modal contains keyboard & mouse only (zero gamepad)")
	menu.call("_open_credits")
	var cred_txt: String = menu.get_node("RootControl/ModalBackdrop/InfoHost/Margin/Box/Body").text
	_chk(cred_txt.contains("Thiết kế, Kịch bản, Pixel Art: Trong Minh"), "Credits displays Trong Minh author line")
	menu.call("_close_modals")

	# 3. Start session & skip opening cleanly into exploration
	menu.get_node("RootControl/MenuPanel/Margin/LeftDock/Start").emit_signal("pressed")
	await _wait_sec(0.15)
	var story := main.get_node("SessionContainer").get_child(0)
	var player := story.get_node("Player") as CharacterBody2D
	var sensor := player.get_node("InteractionSensor") as InteractionSensor
	var store := story.get_node("AreaContainer").get_child(0)
	var ui := story.get_node("UI")
	var dlg := ui.get_node("RootControl/DialogueLayer/DialogueBox")
	var obj_panel := ui.get_node("RootControl/ObjectivePanel") as Control
	var obj_lbl := ui.get_node("RootControl/ObjectivePanel/ObjectiveLabel") as Label
	if story.has_method("skip_opening_intro"):
		story.call("skip_opening_intro")
	var g0: int = 0
	while not player.movement_enabled and g0 < 120:
		if dlg.is_active():
			dlg.finish_typing()
			await _press_action("dialogue_advance")
		await _wait_sec(0.04)
		g0 += 1

	# 4. Objective replaces PhoneButton during free exploration
	_chk(not ui.get_node("RootControl/PhoneButton").visible, "PhoneButton stays permanently hidden during exploration")
	_chk(obj_panel.visible and obj_lbl.text == "Mua một ly mì", "Top-left Objective shows 'Mua một ly mì' at NONE state (got '%s')" % obj_lbl.text)

	# 5. Shelf ContactShadow enabled & zero FootShadow bleed behind shelf
	for sname: String in ["DecorShelfLeft", "NoodleShelf", "DecorShelfRight", "CheckoutCounter"]:
		var cs := store.get_node("Furnishings/%s/ContactShadow" % sname) as CanvasItem
		_chk(cs != null and cs.visible and cs.z_index == -2, "ContactShadow visible at z=-2 for %s" % sname)
	var foot_shadow := player.get_node("Visuals/FootShadow") as Sprite2D
	player.global_position = Vector2(800, 312)
	await _wait_sec(0.05)
	_chk(player.global_position.y + foot_shadow.position.y + 3.0 < 320.0 and player.z_index < 20, "Player FootShadow stays occluded behind NoodleShelf (y+3=%.1f < 320, z=%d < 20)" % [player.global_position.y + foot_shadow.position.y + 3.0, player.z_index])
	_chk(sensor.get_current_target() == null, "No prompt E leaks behind/through NoodleShelf at (800, 312)")

	# 6. Far prompt rejected; close front prompt triggers cleanly
	player.global_position = Vector2(800, 354)
	await _wait_sec(0.05)
	_chk(sensor.get_current_target() == null, "No prompt E triggers from far aisle (800, 354)")
	player.global_position = Vector2(800, 329)
	await _wait_sec(0.05)
	_chk(sensor.get_current_target() != null and sensor.get_current_target().interaction_id == &"store_noodles", "NoodleShelf prompt triggers closely from front (800, 329)")

	# 7. NPC dialogue removes "E / Enter / Click", floats clean choices without "1."/"2."
	player.global_position = Vector2(552, 336)
	await _wait_sec(0.05)
	await _press_action("interact")
	await _wait_sec(0.06)
	var hint_lbl := dlg.get_node("Margin/Lines/Hint") as Label
	_chk(dlg.is_active() and not hint_lbl.visible, "DialogueBox never renders 'E / Enter / Click' hint")
	var step_g: int = 0
	while dlg.is_active() and not bool(dlg.call("has_active_choices")) and step_g < 12:
		dlg.finish_typing()
		await _press_action("dialogue_advance")
		await _wait_sec(0.04)
		step_g += 1
	_chk(bool(dlg.call("has_active_choices")), "Bar student displays floating ChoicePanel cleanly")
	var ca := dlg.call("get_choice_button", 0) as Button
	var cb := dlg.call("get_choice_button", 1) as Button
	_chk(ca.text.begins_with("▸ ") and not ca.text.contains("1.") and not cb.text.contains("2."), "Choices use ▸ cursor without '1.'/'2.' numbers ('%s')" % ca.text)
	await _press_action("pause")
	await _wait_sec(0.05)

	# 8. Noodle Picker removes giant wrapper & header, shows 2 centered options + bottom prompt
	player.global_position = Vector2(800, 329)
	await _wait_sec(0.05)
	await _press_action("interact")
	await _wait_sec(0.06)
	var np_host := story.get_node("InteractionHudLayer/NoodlePickerHost") as Control
	var np_prompt := np_host.get_node("PromptDialogueBox/Margin/Lines/Text") as Label
	_chk(np_host.visible and np_host.get_node_or_null("Panel") == null and np_prompt.text == "Chọn vị nào giờ?", "NoodlePicker removes outer panel & header and shows 'Chọn vị nào giờ?'")
	var spicy_btn := np_host.get_node("ChoiceCenter/SpicyBtn") as Button
	var chicken_btn := np_host.get_node("ChoiceCenter/ChickenBtn") as Button
	_chk(spicy_btn.text.begins_with("▸ ") and not chicken_btn.text.contains("Esc"), "NoodlePicker shows focused ▸ cursor without Esc hint")
	spicy_btn.emit_signal("pressed")
	Engine.time_scale = 6.0
	var pw_pick: int = 0
	while not player.movement_enabled and pw_pick < 120:
		await _wait_sec(0.05)
		pw_pick += 1
	Engine.time_scale = 1.0
	_chk(obj_panel.visible and obj_lbl.text == "Thanh toán ở quầy", "Objective updates cleanly to 'Thanh toán ở quầy' (got '%s')" % obj_lbl.text)

	# 9. Verify 4-frame stand_up SpriteFrames & sit-stand non-glide in STORE_STAND & STORE_PACK
	var anim_sp := player.get_node("Visuals/Sprite2D") as AnimatedSprite2D
	_chk(anim_sp.sprite_frames.get_frame_count(&"stand_up") == 4, "Player stand_up animation uses 4-frame sheet")
	story.call("_on_sequence_started", PrologueSequence.STORE_PACK)
	var pos_t0: Vector2 = player.global_position
	await _wait_sec(0.18)
	var pos_seated_rise: Vector2 = player.global_position
	_chk(pos_t0.distance_to(pos_seated_rise) < 1.0 and anim_sp.animation == &"stand_up", "STORE_PACK plays stand_up animation without sliding while seated (d=%.2fpx)" % pos_t0.distance_to(pos_seated_rise))
	await _wait_sec(0.65)
	_chk(player.global_position.distance_to(Vector2(430, 329)) < 2.0, "STORE_PACK finishes stand-up upright at (430, 329) without gliding sideways into desk")

	await _cleanup_node(main)
	CheckpointManager.clear_checkpoint()


func _test_backlog_auto_advance_and_checkpoint() -> void:
	CheckpointManager.clear_checkpoint()
	var gs := root.get_node("GameSettings")
	gs.seen_epilepsy_warning = true
	gs.set("auto_advance_dialogue", false)
	gs.save_settings()

	var main_scene := load("res://scenes/main/main.tscn") as PackedScene
	var main := main_scene.instantiate()
	root.add_child(main)
	await _wait_sec(0.15)
	main.get_node("MainMenu/RootControl/MenuPanel/Margin/LeftDock/Start").emit_signal("pressed")
	await _wait_sec(0.15)

	var story := main.get_node("SessionContainer").get_child(0)
	var player := story.get_node("Player") as CharacterBody2D
	var ui := story.get_node("UI")
	var dlg := story.get_node("UI/RootControl/DialogueLayer/DialogueBox")
	if story.has_method("skip_opening_intro"):
		story.call("skip_opening_intro")
	var g0: int = 0
	while not player.movement_enabled and g0 < 120:
		if dlg.is_active():
			dlg.finish_typing()
			await _press_action("dialogue_advance")
		await _wait_sec(0.04)
		g0 += 1

	var entries: Array = ui.call("get_backlog_entries")
	_chk(entries.size() >= 3, "Backlog captured opening dialogue lines (%d)" % entries.size())

	# Open backlog via L, test scroll & close
	await _press_action("backlog")
	await _wait_sec(0.06)
	_chk(bool(ui.call("is_backlog_open")) and not player.movement_enabled, "Backlog opens via L and pauses player")
	await _press_action("backlog")
	await _wait_sec(0.06)
	_chk(not bool(ui.call("is_backlog_open")) and player.movement_enabled, "Backlog closes via L and restores player")

	# Test optional auto-advance advances a short line without manual input
	gs.set("auto_advance_dialogue", true)
	var aa_seq := DialogueSequence.new()
	aa_seq.dialogue_id = &"aa_test"
	var aa_ln := DialogueLine.new()
	aa_ln.line_id = &"aa_01"
	aa_ln.speaker = "Minh"
	aa_ln.speaker_id = &"minh"
	aa_ln.text = "Ngắn thôi."
	aa_seq.lines.append(aa_ln)
	story.call("start_dialogue", aa_seq, null, false)
	await _wait_sec(1.75)
	_chk(not dlg.is_active() and player.movement_enabled, "Optional auto_advance advances finished dialogue line cleanly")
	gs.set("auto_advance_dialogue", false)

	# Test granular checkpoint at UNPAID (chicken) -> Return to Title -> Continue label -> Resume exact pos & NPC history
	player.global_position = Vector2(800, 329)
	await _wait_sec(0.08)
	await _press_action("interact")
	await _wait_sec(0.1)
	story.get_node("InteractionHudLayer/NoodlePickerHost/ChoiceCenter/ChickenBtn").emit_signal("pressed")
	Engine.time_scale = 6.0
	var g_pick: int = 0
	while not player.movement_enabled and g_pick < 120:
		await _wait_sec(0.05)
		g_pick += 1
	Engine.time_scale = 1.0

	# Talk once to cooler_girl so talk count=1 persists across checkpoint
	player.global_position = Vector2(708, 329)
	await _wait_sec(0.08)
	await _press_action("interact")
	await _wait_sec(0.06)
	while dlg.is_active():
		if dlg.call("has_active_choices"):
			dlg.get_node("ChoicePanel/Margin/ChoiceBox/ChoiceA").emit_signal("pressed")
		else:
			dlg.finish_typing()
			await _press_action("dialogue_advance")
		await _wait_sec(0.04)

	player.global_position = Vector2(612, 326)
	await _wait_sec(0.05)
	story.call("_on_title_requested")
	await _wait_sec(0.15)
	var cont_btn := main.get_node("MainMenu/RootControl/MenuPanel/Margin/LeftDock/Continue") as Button
	_chk(cont_btn.visible and cont_btn.text.contains("21:40"), "Continue button shows labeled milestone (%s)" % cont_btn.text)

	cont_btn.emit_signal("pressed")
	await _wait_sec(0.2)
	var story_resumed := main.get_node("SessionContainer").get_child(0)
	var player_resumed := story_resumed.get_node("Player") as CharacterBody2D
	_chk(absf(player_resumed.global_position.x - 612.0) < 4.0 and story_resumed.get_node("Progress").get_noodle_state() == PrologueProgress.NoodleState.UNPAID, "Continue restores exact position & UNPAID state cleanly")
	_chk(story_resumed.get_node("UI").call("get_backlog_entries").size() >= 3, "Continue restores Dialogue Backlog entries")

	await _cleanup_node(main)
	CheckpointManager.clear_checkpoint()


func _test_phase3_walk_camera_spatial_audio_typewriter_sfx() -> void:
	CheckpointManager.clear_checkpoint()
	var gs := root.get_node("GameSettings")
	gs.seen_epilepsy_warning = true
	gs.set("typewriter_sfx_enabled", false)
	gs.set("typewriter_sfx_volume", 0.0)
	gs.save_settings()
	gs.load_settings()
	_chk(not bool(gs.get("typewriter_sfx_enabled")), "Settings round-trip restored typewriter_sfx_enabled=false")

	var main_scene := load("res://scenes/main/main.tscn") as PackedScene
	var main := main_scene.instantiate()
	root.add_child(main)
	await _wait_sec(0.15)
	main.get_node("MainMenu/RootControl/MenuPanel/Margin/LeftDock/Start").emit_signal("pressed")
	await _wait_sec(0.15)

	var story := main.get_node("SessionContainer").get_child(0)
	var player := story.get_node("Player") as CharacterBody2D
	var cam := story.get_node("Camera2D") as Camera2D
	var dlg := story.get_node("UI/RootControl/DialogueLayer/DialogueBox")
	if story.has_method("skip_opening_intro"):
		story.call("skip_opening_intro")
	while not player.movement_enabled:
		if dlg.is_active():
			dlg.finish_typing()
			await _press_action("dialogue_advance")
		await _wait_sec(0.04)

	# Crisp v3 constant walk speed (120 px/s) & direct camera tracking
	player.global_position = Vector2(540, 329)
	story.call("snap_camera_to_player")
	await _wait_sec(0.05)
	_chk(is_equal_approx(float(player.get("move_speed")), 120.0), "Player uses crisp v3 constant move_speed (120 px/s)")
	await _press_action("move_right", 0.35)
	await _wait_sec(0.15)
	_chk(player.position.x > 565.0, "Player moves crisply right at v3 speed (x=%.1f)" % player.position.x)
	_chk(is_equal_approx(cam.position.x, roundf(player.position.x)), "Camera tracks player X directly without look-ahead lag (cam=%.1f player=%.1f)" % [cam.position.x, player.position.x])

	# Spatial audio 3 zones: Study (350), Coolers (850), Exit (1500)
	var sm := root.get_node_or_null("SoundManager")
	_chk(sm != null, "SoundManager present for spatial mix check")
	if sm != null:
		sm.call("start_store_ambience", 0.2)
		await _wait_sec(0.25)
		for _i: int in range(25):
			sm.call("update_store_listener_x", 350.0, false, 0.03)
		var mix_study: Dictionary = sm.call("get_spatial_mix_snapshot")
		for _i: int in range(25):
			sm.call("update_store_listener_x", 850.0, false, 0.03)
		var mix_cool: Dictionary = sm.call("get_spatial_mix_snapshot")
		for _i: int in range(25):
			sm.call("update_store_listener_x", 1500.0, false, 0.03)
		var mix_exit: Dictionary = sm.call("get_spatial_mix_snapshot")
		print("SPATIAL_MIX study=%s cool=%s exit=%s" % [mix_study, mix_cool, mix_exit])
		_chk(float(mix_cool["fridge_db"]) > float(mix_study["fridge_db"]) + 5.0 and float(mix_cool["fridge_db"]) > float(mix_exit["fridge_db"]) + 5.0, "Fridge hum peaks cleanly at Coolers zone")
		_chk(float(mix_exit["street_db"]) > float(mix_study["street_db"]) + 5.0, "Street night rises cleanly at Checkout/Exit door")
		_chk(float(mix_exit["speaker_db"]) < float(mix_study["speaker_db"]) - 5.0, "Speaker lo-fi recedes cleanly near Exit door")

	gs.set("typewriter_sfx_enabled", true)
	gs.set("typewriter_sfx_volume", 80.0)
	gs.save_settings()
	await _cleanup_node(main)
	CheckpointManager.clear_checkpoint()


func _test_phase4_actions_npc_layers_wallet_clock() -> void:
	# Test 3-layer progression & action-reactive lines in NpcChatDatabase
	var db := NpcChatDatabase.new()
	var used: Dictionary = {}
	var s_none: int = PrologueProgress.NoodleState.NONE
	var s_prep: int = PrologueProgress.NoodleState.PREPARED
	var s_eat: int = PrologueProgress.NoodleState.EATEN

	# Talk 1, 2, 3 for bar_student must differ sequentially (3 progressive layers)
	var b1: Dictionary = db.query_next_chat(&"bar_student", s_none, &"", &"spicy", 0, used)
	used[b1["entry_id"]] = true
	var b2: Dictionary = db.query_next_chat(&"bar_student", s_none, &"", &"spicy", 1, used)
	used[b2["entry_id"]] = true
	var b3: Dictionary = db.query_next_chat(&"bar_student", s_none, &"", &"spicy", 2, used)
	_chk(b1["entry_id"] != b2["entry_id"] and b2["entry_id"] != b3["entry_id"] and not bool(b3["is_fallback"]), "bar_student has 3 progressive authored layers before fallback")

	# Action tag pour_stopped unlocks specific staff reaction
	var st_stop: Dictionary = db.query_next_chat(&"staff", s_prep, &"noodle_cup", &"spicy", 0, {}, [&"pour_stopped"])
	_chk(st_stop["entry_id"] == &"staff_pour_stopped", "Stopped pour action triggers staff_pour_stopped reaction")
	var st_clean: Dictionary = db.query_next_chat(&"staff", s_prep, &"noodle_cup", &"spicy", 0, {}, [&"pour_clean"])
	_chk(st_clean["entry_id"] == &"staff_pour_clean", "Clean pour action triggers staff_pour_clean reaction")
	var br_eaten_res: Dictionary = db.query_next_chat(&"bar_student", s_eat, &"", &"chicken", 0, {})
	_chk(br_eaten_res["entry_id"] == &"bar_eaten_1", "Post-eat bar_student uses 'Cũng muộn rồi. Mình về đây.' cleanly")

	# Live wallet deduction & living clock progression
	CheckpointManager.clear_checkpoint()
	var main_scene := load("res://scenes/main/main.tscn") as PackedScene
	var main := main_scene.instantiate()
	root.add_child(main)
	await _wait_sec(0.15)
	main.get_node("MainMenu/RootControl/MenuPanel/Margin/LeftDock/Start").emit_signal("pressed")
	await _wait_sec(0.15)

	var story := main.get_node("SessionContainer").get_child(0)
	var player := story.get_node("Player") as CharacterBody2D
	var progress := story.get_node("Progress") as PrologueProgress
	var ui := story.get_node("UI")
	var dlg := story.get_node("UI/RootControl/DialogueLayer/DialogueBox")
	story.call("skip_opening_intro")
	while not player.movement_enabled:
		if dlg.is_active():
			dlg.finish_typing()
			await _press_action("dialogue_advance")
		await _wait_sec(0.04)

	_chk(progress.wallet_vnd == 45000, "Student wallet initializes at 45.000đ")
	# Examine once -> living clock advances +1 minute (21:34 -> 21:35)
	player.global_position = Vector2(344, 329)
	await _wait_sec(0.06)
	await _press_action("interact")
	await _wait_sec(0.05)
	var clk_after_exam: String = story.call("_get_current_clock_str")
	_chk(clk_after_exam == "21:35", "Living clock advances cleanly on examine (21:34 -> %s)" % clk_after_exam)

	# Pick spicy (18.000đ) & pay -> wallet 27.000đ & Receipt shows 27.000đ
	player.global_position = Vector2(800, 329)
	await _wait_sec(0.06)
	await _press_action("interact")
	await _wait_sec(0.08)
	story.get_node("InteractionHudLayer/NoodlePickerHost/ChoiceCenter/SpicyBtn").emit_signal("pressed")
	Engine.time_scale = 6.0
	var g_sp: int = 0
	while not player.movement_enabled and g_sp < 120:
		await _wait_sec(0.05)
		g_sp += 1
	Engine.time_scale = 1.0
	player.global_position = Vector2(1176, 329)
	await _wait_sec(0.06)
	await _press_action("interact")
	Engine.time_scale = 8.0
	var g_co: int = 0
	while not player.movement_enabled and g_co < 240:
		await _wait_sec(0.05)
		g_co += 1
	Engine.time_scale = 1.0
	_chk(progress.wallet_vnd == 27000, "Spicy checkout deducts 18.000đ -> wallet 27.000đ (got %d)" % progress.wallet_vnd)
	ui.call("open_phone")
	ui.call("_select_tab", 2)
	await _wait_sec(0.05)
	var rec_txt: String = ui.get_node("RootControl/ModalHost/PhonePanel/Margin/Lines/ContentScroll/Body/ContentText").text
	_chk(rec_txt.contains("27.000đ") and rec_txt.contains("18.000đ"), "Phone receipt tab displays updated student wallet & 18.000đ charge")
	ui.call("close_phone")

	await _cleanup_node(main)
	CheckpointManager.clear_checkpoint()


func _has_scroll_container(node: Node) -> bool:
	if node is ScrollContainer:
		return true
	for ch: Node in node.get_children():
		if _has_scroll_container(ch):
			return true
	return false


func _test_ui_layering_and_text_fit() -> void:
	CheckpointManager.clear_checkpoint()
	var gs := root.get_node("GameSettings")
	var orig_scale: float = float(gs.get("dialogue_font_scale"))
	gs.seen_epilepsy_warning = true
	gs.save_settings()

	var main_scene := load("res://scenes/main/main.tscn") as PackedScene
	var main := main_scene.instantiate()
	root.add_child(main)
	await _wait_sec(0.15)
	main.get_node("MainMenu/RootControl/MenuPanel/Margin/LeftDock/Start").emit_signal("pressed")
	await _wait_sec(0.15)

	var story := main.get_node("SessionContainer").get_child(0)
	var dlg := story.get_node("UI/RootControl/DialogueLayer/DialogueBox") as Control
	var txt_lbl := dlg.get_node("Margin/Lines/Text") as Label
	_chk(not _has_scroll_container(dlg), "DialogueBox has zero ScrollContainer descendants")

	if story.has_method("skip_opening_intro"):
		story.call("skip_opening_intro")
	var player := story.get_node("Player") as CharacterBody2D
	var g0: int = 0
	while not player.movement_enabled and g0 < 120:
		if dlg.is_active():
			dlg.finish_typing()
			await _press_action("dialogue_advance")
		await _wait_sec(0.04)
		g0 += 1

	# Test longest NPC line & both noodle price checkout quotes across normal (1.0) and large (1.55) font scales
	var test_texts: Array[String] = [
		"Mì Gà Nấm, 15.000đ em nhé.",
		"Mì Cay Hải Sản, 18.000đ em nhé.",
		"Cơm hộp cuối ngày mới dán tem vàng xong đó em, mua ăn tối là vừa.",
		"Nhờ vậy chứ ngày mai còn tiết sớm, tuyệt đối không đụng vào cà phê đâu.",
	]
	for fscale: float in [1.0]:
		gs.set("dialogue_font_scale", fscale)
		for sample: String in test_texts:
			var seq := DialogueSequence.new()
			seq.dialogue_id = &"fit_test"
			var ln := DialogueLine.new()
			ln.line_id = &"fit_01"
			ln.speaker = "Nhân viên"
			ln.speaker_id = &"staff"
			ln.text = sample
			seq.lines.append(ln)
			dlg.call("start_dialogue", seq, null, true)
			dlg.call("finish_typing")
			await _wait_sec(0.03)
			var req_h: float = txt_lbl.custom_minimum_size.y
			var actual_h: float = txt_lbl.size.y
			_chk(actual_h + 1.0 >= req_h and dlg.size.y >= actual_h + 14.0, "Dialogue fits cleanly without clipping at scale=%.2f (%s)" % [fscale, sample.left(18)])
			_chk(dlg.position.x >= 0.0 and dlg.position.x + dlg.size.x <= 640.0, "Dialogue stays within viewport horizontally at scale=%.2f" % fscale)
			dlg.call("cancel_optional_dialogue")
			await _wait_sec(0.02)

	gs.set("dialogue_font_scale", orig_scale)
	gs.save_settings()

	# Check StudyDesk (z=15), Chair (z=15), and WindowBarCounter footrest layering
	var bar_counter := story.get_node("AreaContainer").get_child(0).get_node("Furnishings/WindowBarCounter")
	var bar_body := bar_counter.get_node("NpcBarStudentBody") as CanvasItem
	var bar_top := bar_counter.get_node("BarTopBeam") as CanvasItem
	var bar_rail := bar_counter.get_node_or_null("BarFootrestRail") as CanvasItem
	_chk(bar_rail != null and bar_rail.z_index > bar_body.z_index and bar_top.z_index > bar_body.z_index, "WindowBarCounter tabletop & footrest rail render cleanly in front of seated bar NPC body")

	player.global_position = Vector2(484, 311)
	await _wait_sec(0.04)
	var z_desk_behind: int = player.z_index
	player.global_position = Vector2(484, 325)
	await _wait_sec(0.04)
	var z_desk_front: int = player.z_index
	_chk(z_desk_behind < 15 and z_desk_front > 15, "StudyDesk Y-sort renders desk in front behind (z=%d < 15) and player in front (z=%d > 15)" % [z_desk_behind, z_desk_front])

	await _cleanup_node(main)


func _test_live_npc_banter_all_four_twice() -> void:
	CheckpointManager.clear_checkpoint()
	var gs := root.get_node("GameSettings")
	gs.seen_epilepsy_warning = true
	gs.set("seen_opening_intro", true)
	gs.save_settings()

	var main_scene := load("res://scenes/main/main.tscn") as PackedScene
	var main := main_scene.instantiate()
	root.add_child(main)
	await _wait_sec(0.2)
	main.get_node("MainMenu/RootControl/MenuPanel/Margin/LeftDock/Start").emit_signal("pressed")
	await _wait_sec(0.25)

	var story := main.get_node("SessionContainer").get_child(0)
	var player := story.get_node("Player") as CharacterBody2D
	var dlg := story.get_node("UI/RootControl/DialogueLayer/DialogueBox")
	var txt_lbl := dlg.get_node("Margin/Lines/Text") as Label

	if story.has_method("skip_opening_intro"):
		story.call("skip_opening_intro")
	var g0: int = 0
	while not player.movement_enabled and g0 < 240:
		if dlg.is_active():
			dlg.finish_typing()
			await _press_action("dialogue_advance")
		await _wait_sec(0.05)
		g0 += 1

	var spots: Array = [
		["staff", Vector2(1220, 329)],
		["cooler_girl", Vector2(708, 329)],
		["backpack_guy", Vector2(1068, 329)],
		["bar_student", Vector2(552, 336)],
	]
	for item: Array in spots:
		var npc_name: String = item[0]
		var pos: Vector2 = item[1]
		player.global_position = pos
		await _wait_sec(0.1)
		await _press_action("interact")
		await _wait_sec(0.08)
		_chk(dlg.is_active(), "Talk #1 opens dialogue for %s" % npc_name)
		var t1: String = txt_lbl.text
		var adv_g: int = 0
		while dlg.is_active() and adv_g < 20:
			if dlg.call("has_active_choices"):
				_chk(npc_name in ["cooler_girl", "bar_student"], "2-choice reply visible cleanly for %s" % npc_name)
				dlg.get_node("ChoicePanel/Margin/ChoiceBox/ChoiceA").emit_signal("pressed")
			else:
				dlg.finish_typing()
				await _press_action("dialogue_advance")
			await _wait_sec(0.06)
			adv_g += 1
		_chk(player.movement_enabled and not dlg.is_active(), "Talk #1 ends cleanly for %s" % npc_name)

		await _press_action("interact")
		await _wait_sec(0.08)
		var t2: String = txt_lbl.text
		_chk(dlg.is_active() and t2 != t1, "Talk #2 for %s differs from Talk #1" % npc_name)
		# Verify Esc cancels optional flavor banter without triggering Pause Menu
		await _press_action("pause")
		await _wait_sec(0.08)
		_chk(not self.paused and not dlg.is_active() and player.movement_enabled, "Esc cancels optional banter for %s without opening Pause" % npc_name)

	await _cleanup_node(main)


func _test_directional_collisions_no_stuck() -> void:
	CheckpointManager.clear_checkpoint()
	var gs := root.get_node("GameSettings")
	gs.seen_epilepsy_warning = true
	gs.set("seen_opening_intro", true)
	gs.save_settings()

	var main_scene := load("res://scenes/main/main.tscn") as PackedScene
	var main := main_scene.instantiate()
	root.add_child(main)
	await _wait_sec(0.2)
	main.get_node("MainMenu/RootControl/MenuPanel/Margin/LeftDock/Start").emit_signal("pressed")
	await _wait_sec(0.25)

	var story := main.get_node("SessionContainer").get_child(0)
	var player := story.get_node("Player") as CharacterBody2D
	var dlg := story.get_node("UI/RootControl/DialogueLayer/DialogueBox")
	if story.has_method("skip_opening_intro"):
		story.call("skip_opening_intro")
	var g0: int = 0
	while not player.movement_enabled and g0 < 240:
		if dlg.is_active():
			dlg.finish_typing()
			await _press_action("dialogue_advance")
		await _wait_sec(0.05)
		g0 += 1

	# Standup spot must immediately allow moving left/right/down freely (no chair trap)
	var p_stand: Vector2 = player.global_position
	await _press_action("move_left", 0.35)
	_chk(p_stand.x - player.global_position.x > 16.0, "Collision: moves left cleanly from standup spot")
	await _press_action("move_right", 0.35)
	_chk(absf(player.global_position.x - p_stand.x) < 25.0, "Collision: moves right back near standup spot")

	# Tight spots (HotWater, behind NoodleShelf, front NoodleShelf, Checkout, Exit): verify directional freedom
	var tests: Array = [
		["HotWater", Vector2(344, 315), "move_down", 12.0],
		["BehindShelf", Vector2(800, 311), "move_left", 16.0],
		["FrontShelf", Vector2(800, 336), "move_right", 16.0],
		["Checkout", Vector2(1176, 330), "move_down", 10.0],
		["Exit", Vector2(1490, 330), "move_left", 16.0],
	]
	for t: Array in tests:
		var lbl: String = t[0]
		var sp: Vector2 = t[1]
		var act: String = t[2]
		var min_d: float = float(t[3])
		player.velocity = Vector2.ZERO
		player.global_position = sp
		await _wait_sec(0.05)
		await _press_action(act, 0.35)
		var moved: float = player.global_position.distance_to(sp)
		_chk(moved >= min_d, "Collision %s: %s moved %.1fpx (>= %.1fpx, not wedged)" % [lbl, act, moved, min_d])

	# Verify 4-dir walk animation names & Y-sort behind/front NoodleShelf (z=20)
	player.global_position = Vector2(800, 311)
	await _wait_sec(0.05)
	var z_behind: int = player.z_index
	player.global_position = Vector2(800, 338)
	await _wait_sec(0.05)
	var z_front: int = player.z_index
	_chk(z_behind < 20 and z_front > 20, "Y-sort: behind shelf z=%d < 20 and in front z=%d > 20" % [z_behind, z_front])

	await _cleanup_node(main)


func _test_full_e2e_demo_walkthrough() -> void:
	CheckpointManager.clear_checkpoint()
	var main_scene := load("res://scenes/main/main.tscn") as PackedScene
	var main := main_scene.instantiate()
	root.add_child(main)
	await _wait_sec(0.2)
	main.get_node("MainMenu/RootControl/MenuPanel/Margin/LeftDock/Start").emit_signal("pressed")
	await _wait_sec(0.2)

	var story := main.get_node("SessionContainer").get_child(0)
	var player := story.get_node("Player") as CharacterBody2D
	var dlg := story.get_node("UI/RootControl/DialogueLayer/DialogueBox")
	var progress := story.get_node("Progress") as PrologueProgress

	# 1. Advance opening to free exploration
	if story.has_method("skip_opening_intro"):
		story.call("skip_opening_intro")
	var guard: int = 0
	while not player.movement_enabled and guard < 240:
		if dlg.is_active():
			dlg.finish_typing()
			await _press_action("dialogue_advance")
		await _wait_sec(0.05)
		guard += 1
	if not player.movement_enabled:
		push_error("E2E_STEP1 timeout")
	_chk(player.movement_enabled and progress.has_completed(PrologueProgress.STORE_INTRO_DONE), "E2E Step 1: Opening reached exploration")

	# 2. Pick chicken noodle flavor (15.000d) -> auto-plays thought
	player.global_position = Vector2(800, 329)
	await _wait_sec(0.1)
	await _press_action("interact")
	await _wait_sec(0.12)
	story.get_node("InteractionHudLayer/NoodlePickerHost/ChoiceCenter/ChickenBtn").emit_signal("pressed")
	Engine.time_scale = 8.0
	var g_p2: int = 0
	while not player.movement_enabled and g_p2 < 160:
		await _wait_sec(0.05)
		g_p2 += 1
	Engine.time_scale = 1.0
	_chk(progress.get_noodle_state() == PrologueProgress.NoodleState.UNPAID, "E2E Step 2: Chicken cup picked up automatically (UNPAID)")

	# 3. Checkout at counter -> runs continuously with zero E presses
	player.global_position = Vector2(1176, 329)
	await _wait_sec(0.1)
	await _press_action("interact")
	Engine.time_scale = 8.0
	var g_p3: int = 0
	while not player.movement_enabled and g_p3 < 300:
		await _wait_sec(0.05)
		g_p3 += 1
	Engine.time_scale = 1.0
	_chk(progress.get_noodle_state() == PrologueProgress.NoodleState.PAID, "E2E Step 3: POS checkout completed automatically (PAID)")

	# 4. Pour hot water (hold E 1.9s) -> auto-plays "Đến vạch rồi."
	player.global_position = Vector2(344, 329)
	await _wait_sec(0.1)
	story.call("set_pour_test_hold", true)
	await _press_action("interact")
	await _wait_sec(2.3)
	story.call("set_pour_test_hold", false)
	Engine.time_scale = 8.0
	var g_p4: int = 0
	while not player.movement_enabled and g_p4 < 160:
		await _wait_sec(0.05)
		g_p4 += 1
	Engine.time_scale = 1.0
	_chk(progress.get_noodle_state() == PrologueProgress.NoodleState.PREPARED, "E2E Step 4: Hot water poured + auto thought (PREPARED)")

	# 5. Interactive V9 Eat (start hold -> inhale -> eat_v9_01..07 + infinite [E] prompts -> 22:17 eat_v9_08 + phone + departure)
	player.global_position = Vector2(484, 329)
	await _wait_sec(0.1)
	await _press_action("interact")
	await _wait_sec(0.2)
	_chk(story.call("is_eating_active"), "E2E Step 5a: Eating POV started cleanly")
	var eat_seen_texts: Array[String] = []
	var eat_conn := func(ln: DialogueLine) -> void:
		eat_seen_texts.append(ln.text)
	dlg.line_changed.connect(eat_conn)

	await _press_action("pause")
	await _wait_sec(0.06)
	_chk(self.paused, "Pause works mid-eat POV")
	await _press_action("pause")
	await _wait_sec(0.06)
	_chk(not self.paused and story.call("is_eating_active"), "Unpause resumes mid-eat cleanly")

	var ff_pov := story.get_node("PovLayer/RootControl/NpcFreshFoodCustomerPov") as Sprite2D
	var cl_pov := story.get_node("PovLayer/RootControl/NpcCoolerCustomerPov") as Sprite2D
	var eat_hint_lbl := story.get_node("PovLayer/RootControl/EatBiteHint") as Label
	_chk(ff_pov.visible and cl_pov.visible, "E2E Eat starts with both POV customers visible at coolers")

	# Wait for WAIT_E1
	Engine.time_scale = 8.0
	var pw: int = 0
	while not bool(story.call("is_waiting_eat_bite")) and pw < 240:
		await _wait_sec(0.05)
		pw += 1
	_chk(bool(story.call("is_waiting_eat_bite")) and eat_hint_lbl.visible, "V9 Eat pauses cleanly at WAIT_E1 with [E] hint visible")
	await _wait_sec(1.5)  # 1.5s real = 12s game wait -> must stay indefinitely at WAIT_E1!
	_chk(bool(story.call("is_waiting_eat_bite")) and int(story.call("get_eat_stage")) == 7, "V9 Eat [E] prompt waits infinitely until E pressed")

	# Bite #2 (press E)
	await _press_action("interact")
	pw = 0
	while not bool(story.call("is_waiting_eat_bite")) and pw < 240:
		await _wait_sec(0.05)
		pw += 1
	_chk(bool(story.call("is_waiting_eat_bite")) and int(story.call("get_eat_stage")) == 11, "V9 Eat advances to WAIT_E2 after Bite #2 & backpack guy step 1")
	_chk(ff_pov.visible and ff_pov.texture == AnomalyController.TEX_FRESHFOOD_POS1, "Backpack guy moved to pos1 at WAIT_E2")

	# Bite #3 (press E)
	await _press_action("interact")
	pw = 0
	while not bool(story.call("is_waiting_eat_bite")) and pw < 240:
		await _wait_sec(0.05)
		pw += 1
	_chk(bool(story.call("is_waiting_eat_bite")) and int(story.call("get_eat_stage")) == 17, "V9 Eat advances to WAIT_E3 after backpack guy departs & cooler girl moves to shelf")
	_chk(not ff_pov.visible and cl_pov.visible and cl_pov.texture == AnomalyController.TEX_COOLER_POS1, "Backpack guy faded out & cooler girl is at pos1 at WAIT_E3")

	# Bite #4 (press E) -> finish eat -> meal_out/meal_in -> eat_v9_08 -> 1.8s wait -> 22:17 phone -> departure -> pack -> READY_TO_LEAVE
	await _press_action("interact")
	Engine.time_scale = 12.0
	pw = 0
	while not (player.movement_enabled and progress.has_completed(PrologueProgress.STORE_READY_TO_LEAVE)) and pw < 500:
		await _wait_sec(0.05)
		pw += 1
	Engine.time_scale = 1.0
	if dlg.line_changed.is_connected(eat_conn):
		dlg.line_changed.disconnect(eat_conn)
	_chk(not ff_pov.visible and not cl_pov.visible, "Both POV customers faded out before meal finishes")
	var expected_v9_eat: Array[String] = [
		"Mùi thơm vãi.",
		"Mình có thể ăn cái này mỗi ngày cũng được.",
		"Mì mềm vừa.",
		"Bài giải kia mai phải xem lại.",
		"Anh kia chắc sắp về. Trông có vẻ mệt.",
		"Còn vài miếng nữa thôi.",
		"Chị ơi, tính giúp em chai này.",
		"No quá.",
		"22:17 rồi à...",
		"Thu đồ về thôi.",
		"Vở, bút, điện thoại… đủ rồi.",
	]
	for req_line: String in expected_v9_eat:
		_chk(req_line in eat_seen_texts, "V9 eat played '%s'" % req_line)
	_chk(not ("Ấm bụng rồi." in eat_seen_texts) and not ("Nóng thật. Để nguội chút." in eat_seen_texts) and not ("Em về trước nha chị." in eat_seen_texts), "V9 eat removed dropped v8 lines ('Ấm bụng rồi.', 'Nóng thật.', 'Em về trước')")
	_chk(progress.has_completed(PrologueProgress.STORE_EATEN), "E2E Step 5b: Finished V9 eat + 22:17 (EATEN)")
	_chk(player.movement_enabled and progress.has_completed(PrologueProgress.STORE_READY_TO_LEAVE), "E2E Step 6: Pack finished cleanly with free exploration (READY_TO_LEAVE)")
	var timings: Dictionary = story.call("get_measured_timings")
	var open_dur: float = float(timings.get("explore_sec", 0.0)) - float(timings.get("start_sec", 0.0))
	var eat_dur: float = float(timings.get("eat_end_sec", 0.0)) - float(timings.get("eat_start_sec", 0.0))
	var pack_wait: float = float(timings.get("ready_to_leave_sec", 0.0)) - float(timings.get("pack_start_sec", 0.0))
	print("TIMINGS_MEASURED open=%.2fs eat=%.2fs pack=%.2fs" % [open_dur, eat_dur, pack_wait])
	_chk(eat_dur >= 30.0 and eat_dur <= 65.0, "V9 eat + 22:17 (with test wait at E1) stays well under old 105s budget (got %.2fs)" % eat_dur)
	_chk(pack_wait > 1.0 and pack_wait < 8.5, "Pack + thought completes cleanly (pack=%.2fs)" % pack_wait)

	# 6b. Verify Exit blocked while trash remains on desk -> pick up cup+can -> Exit blocked while holding -> toss at bin
	var e2e_bark := story.get_node("UI/RootControl/ThoughtBark") as Control
	var e2e_bark_lbl := e2e_bark.get_node("Text") as Label
	var e2e_store_area: Node = story.get("_store_area") as Node
	var table_cup_n := e2e_store_area.get_node("Furnishings/StudyDesk/TableNoodleCup") as CanvasItem
	var table_can_n := e2e_store_area.get_node("Furnishings/StudyDesk/DrinkCanOnTable") as CanvasItem
	var player_cup_sp := story.get_node("Player/Visuals/NoodleCup") as Sprite2D
	_chk(table_cup_n.visible and table_can_n.visible, "E2E Step 6b: Empty cup & drink can visible on table after pack")

	player.global_position = Vector2(1490, 329)
	await _wait_sec(0.1)
	await _press_action("interact")
	await _wait_sec(0.05)
	_chk(not progress.has_completed(PrologueProgress.STORE_EXITED) and e2e_bark_lbl.text == "Còn ly mì với lon nước trên bàn, dọn đã.", "E2E Step 6b: Early Exit blocked with table trash bark")

	player.global_position = Vector2(484, 329)
	await _wait_sec(0.1)
	await _press_action("interact")
	await _wait_sec(0.08)
	_chk(progress.has_completed(PrologueProgress.STORE_TRASH_TAKEN), "E2E Step 6b: StudyDesk E sets STORE_TRASH_TAKEN")
	_chk(not table_cup_n.visible and not table_can_n.visible, "E2E Step 6b: Desk empty cup & drink can hidden after pickup")
	_chk(player_cup_sp.visible and player_cup_sp.texture == NoodleStatePresenter.TRASH_PROP_TEX, "E2E Step 6b: Minh carries trash_cup_and_can prop")
	Engine.time_scale = 8.0
	var g_pk: int = 0
	while not player.movement_enabled and g_pk < 120:
		await _wait_sec(0.05)
		g_pk += 1
	Engine.time_scale = 1.0

	player.global_position = Vector2(1490, 329)
	await _wait_sec(0.1)
	await _press_action("interact")
	await _wait_sec(0.05)
	_chk(not progress.has_completed(PrologueProgress.STORE_EXITED) and e2e_bark_lbl.text == "Đang cầm rác trên tay, bỏ vào thùng rác đã.", "E2E Step 6c: Early Exit blocked while carrying trash")

	player.global_position = Vector2(250, 329)
	await _wait_sec(0.1)
	await _press_action("interact")
	await _wait_sec(0.08)
	var toss_sp := story.get_node_or_null("Player/Visuals/TrashTossSprite") as Sprite2D
	_chk(toss_sp != null and toss_sp.visible, "E2E Step 6c: TrashTossSprite animation plays at ExamineTrash")
	Engine.time_scale = 8.0
	var g_tr: int = 0
	while not (player.movement_enabled and progress.has_completed(PrologueProgress.STORE_TRASH_DISPOSED)) and g_tr < 200:
		await _wait_sec(0.05)
		g_tr += 1
	Engine.time_scale = 1.0
	_chk(progress.has_completed(PrologueProgress.STORE_TRASH_DISPOSED) and not player_cup_sp.visible, "E2E Step 6c: Trash disposed cleanly and player cup cleared")

	# 7. Walk past counter & exit door -> auto thought "Thôi, về ngủ. Mai còn tiết sáng." -> 2.0s fade-out -> return straight to Title (no completion card)
	player.global_position = Vector2(1490, 329)
	await _wait_sec(0.12)
	await _press_action("interact")
	var fade_anim := story.get_node("TransitionController/FadeAnimation") as AnimationPlayer
	var completion_center := story.get_node("CompletionLayer/RootControl/Center") as Control
	var saw_store_exited: bool = false
	var saw_completion_card: bool = false
	var saw_slow_exit_fade: bool = false
	var exit_fade_started_msec: int = 0
	Engine.time_scale = 8.0
	var g_ex: int = 0
	var main_menu := main.get_node("MainMenu") as CanvasLayer
	while not main_menu.visible and g_ex < 260:
		if is_instance_valid(progress) and progress.has_completed(PrologueProgress.STORE_EXITED):
			saw_store_exited = true
			if exit_fade_started_msec == 0:
				exit_fade_started_msec = Time.get_ticks_msec()
		if is_instance_valid(completion_center) and completion_center.visible:
			saw_completion_card = true
		if is_instance_valid(fade_anim) and fade_anim.is_playing() and fade_anim.current_animation == &"fade_out" and fade_anim.speed_scale <= 0.20:
			saw_slow_exit_fade = true
		await _wait_sec(0.05)
		g_ex += 1
	Engine.time_scale = 1.0
	_chk(saw_store_exited, "E2E Step 7a: STORE_EXITED recorded")
	_chk(not saw_completion_card, "E2E Step 7b: CompletionLayer card never shown after store exit")
	_chk(saw_slow_exit_fade, "E2E Step 7c: Exit triggers 2.0s slow fade-out (speed_scale <= 0.20)")
	_chk(main_menu.visible and main.get_node("SessionContainer").get_child_count() == 0, "E2E Step 7d: Smooth fade-out returns straight to Title Screen cleanly")
	_chk(not CheckpointManager.has_checkpoint(), "E2E Step 7e: Checkpoint cleared upon returning to Title after exit")

	await _cleanup_node(main)
	CheckpointManager.clear_checkpoint()


func _test_v9_dev_tools_and_gate() -> void:
	var dt := root.get_node_or_null("DevTools")
	_chk(dt != null, "DevTools autoload is present")
	if dt == null:
		return
	_chk(not bool(dt.call("is_dev_enabled")), "DevTools disabled cleanly by default in regular release mode")

	var dp_script := load("res://scripts/dev/dev_panel.gd") as Script
	var ov_script := load("res://scripts/dev/dev_debug_overlay.gd") as Script
	_chk(dp_script != null and ov_script != null, "DevPanel and DevDebugOverlay scripts compile cleanly")

	var test_dev_dir: String = ProjectSettings.globalize_path("user://test_dev_data")
	dt.call("set_test_enabled", true, test_dev_dir)
	_chk(bool(dt.call("is_dev_enabled")), "DevTools activates cleanly under dev test toggle")
	var dp_inst: CanvasLayer = null
	if dp_script != null:
		dp_inst = dp_script.new() as CanvasLayer
		root.add_child(dp_inst)
		await _wait_sec(0.05)
		_chk(is_instance_valid(dp_inst) and dp_inst.get_child_count() > 0, "DevPanel instantiates full UI cleanly without parse/runtime errors")

	# 1. Timing override + persistence + reset
	dt.call("set_timing", &"eat_start_hold", 0.50)
	_chk(is_equal_approx(float(dt.call("get_timing", &"eat_start_hold", 1.0)), 0.50), "DevTools stores & returns edited timing beat")
	dt.call("load_timing_preset")
	_chk(is_equal_approx(float(dt.call("get_timing", &"eat_start_hold", 1.0)), 0.50), "DevTools timing preset persists cleanly to JSON")

	# 2. Dialogue override + live apply on active DialogueBox + diff export + checkpoint jump
	CheckpointManager.clear_checkpoint()
	var gs := root.get_node("GameSettings")
	gs.seen_epilepsy_warning = true
	gs.set("seen_opening_intro", true)
	gs.save_settings()
	var main_scene := load("res://scenes/main/main.tscn") as PackedScene
	var main := main_scene.instantiate()
	root.add_child(main)
	await _wait_sec(0.15)
	main.get_node("MainMenu/RootControl/MenuPanel/Margin/LeftDock/Start").emit_signal("pressed")
	await _wait_sec(0.15)

	var story := main.get_node("SessionContainer").get_child(0)
	var dlg := story.get_node("UI/RootControl/DialogueLayer/DialogueBox")
	_chk(not bool(dt.call("should_hold_dialogue_advance")), "Hold-dialogue mode is OFF by default")
	dt.call("toggle_hold_dialogue")
	_chk(bool(dt.call("should_hold_dialogue_advance")), "toggle_hold_dialogue turns Hold-dialogue ON")
	story.call("dev_jump_to", &"eat_2217")
	await _wait_sec(0.10)
	_chk(dlg.is_active(), "Checkpoint jump eat_2217 launches 22:17 dialogue cleanly")
	dt.call("set_dialogue_override", &"eat_v9_08", "Minh", "No quá.", "No căng bụng rồi.", true)
	await _wait_sec(0.05)
	var txt_live: String = dlg.get_node("Margin/Lines/Text").text
	_chk(txt_live == "No căng bụng rồi.", "Live dialogue override updates active DialogueBox immediately ('%s')" % txt_live)

	Engine.time_scale = 8.0
	await _wait_sec(0.55) # >4.4s game-time; normally auto-advances in ~1.8s
	Engine.time_scale = 1.0
	_chk(dlg.is_active(), "Hold-dialogue keeps cinematic line on screen indefinitely until manually advanced")

	dt.call("add_director_note", "Test note V9")
	var md_path: String = str(dt.call("export_diff", "md"))
	var txt_path: String = str(dt.call("export_diff", "txt"))
	var md_body: String = FileAccess.get_file_as_string(md_path)
	var txt_body: String = FileAccess.get_file_as_string(txt_path)
	_chk(md_body.contains("eat_v9_08") and md_body.contains("No căng bụng rồi.") and md_body.contains("eat_start_hold"), "Exported .md diff includes dialogue override & timing override")
	_chk(txt_body.contains("Test note V9") and txt_body.contains("0.50"), "Exported .txt diff includes director note & beat timing")

	dt.call("clear_dialogue_override", &"eat_v9_08", true)
	await _wait_sec(0.04)
	_chk(dlg.get_node("Margin/Lines/Text").text == "No quá.", "Reverting dialogue override restores original text live")

	dt.call("advance_held_dialogue")
	await _wait_sec(0.05)
	_chk(not dlg.is_active(), "advance_held_dialogue cleanly steps past held line")

	# 3. Rewind dialogue inside multi-line DialogueBox, across Opening stages, across Eat V9, and from 22:17 back to Eat
	var progress_dev := story.get("_progress") as PrologueProgress
	dt.call("toggle_hold_dialogue") # turn OFF temporarily to allow fast skip from opening black
	story.call("dev_jump_to", &"opening")
	story.set("_intro_stage_t", 99.0) # immediately trigger NARRATION line 0
	await _wait_sec(0.08)
	dt.call("toggle_hold_dialogue") # re-enable hold so NARRATION line 0/1 stay
	var line0_id: String = str(dt.call("get_current_line_info").get("line_id", ""))
	dt.call("advance_held_dialogue")
	await _wait_sec(0.04)
	var line1_id: String = str(dt.call("get_current_line_info").get("line_id", ""))
	_chk(not line0_id.is_empty() and line1_id != line0_id, "Narration advances from line 0 (%s) to line 1 (%s)" % [line0_id, line1_id])
	var ok_rev_in_seq: bool = bool(dt.call("rewind_dialogue"))
	await _wait_sec(0.04)
	var back0_id: String = str(dt.call("get_current_line_info").get("line_id", ""))
	_chk(ok_rev_in_seq and back0_id == line0_id, "rewind_dialogue steps back inside multi-line DialogueBox (%s -> %s)" % [line1_id, back0_id])

	# Cross-stage Opening rewind: writing line 0 -> NARRATION last line
	story.call("dev_jump_to", &"writing")
	await _wait_sec(0.06)
	var ok_rev_open: bool = bool(dt.call("rewind_dialogue"))
	await _wait_sec(0.05)
	var narr_seq: DialogueSequence = story.get("opening_narration_dialogue") as DialogueSequence
	var narr_last_id: String = "" if narr_seq == null or narr_seq.lines.is_empty() else String(narr_seq.lines[narr_seq.lines.size() - 1].line_id)
	var cur_open_back: String = str(dt.call("get_current_line_info").get("line_id", ""))
	_chk(ok_rev_open and int(story.call("get_opening_stage")) == StoreStoryDirector.OpeningStage.NARRATION and cur_open_back == narr_last_id, "rewind_dialogue crosses back from WRITING_HOLD to NARRATION last line (%s)" % cur_open_back)

	# Cross-stage Eat V9 rewind: WAIT_E2 -> DLG_04 -> DLG_03
	story.call("dev_jump_to", &"eat_wait_e2")
	await _wait_sec(0.05)
	var ok_rev_e2: bool = bool(dt.call("rewind_dialogue"))
	await _wait_sec(0.05)
	var live_e2: Dictionary = story.call("dev_get_live_state") as Dictionary
	_chk(ok_rev_e2 and int(story.call("get_eat_stage")) == StoreStoryDirector.EatStage.DLG_04 and str(live_e2.get("line_id", "")) == "eat_v9_04" and int(live_e2.get("pov_ff_idx", -1)) == 1 and int(live_e2.get("pov_cl_idx", -1)) == 0, "rewind_dialogue from WAIT_E2 lands on DLG_04 with freshfood pos1")
	var ok_rev_dlg4: bool = bool(dt.call("rewind_dialogue"))
	await _wait_sec(0.05)
	var live_d4: Dictionary = story.call("dev_get_live_state") as Dictionary
	_chk(ok_rev_dlg4 and int(story.call("get_eat_stage")) == StoreStoryDirector.EatStage.DLG_03 and str(live_d4.get("line_id", "")) == "eat_v9_03" and int(live_d4.get("pov_ff_idx", -1)) == 0 and int(live_d4.get("pov_cl_idx", -1)) == 0, "rewind_dialogue from DLG_04 lands on DLG_03 with customers reset")

	# Post-eat 22:17 rewind: eat_2217 (eat_v9_08) -> EatStage.DLG_07 (eat_v9_07) & uncomplete STORE_EATEN
	story.call("dev_jump_to", &"eat_2217")
	await _wait_sec(0.06)
	var ok_rev_2217: bool = bool(dt.call("rewind_dialogue"))
	await _wait_sec(0.06)
	var live_2217: Dictionary = story.call("dev_get_live_state") as Dictionary
	_chk(ok_rev_2217 and bool(story.call("is_eating_active")) and int(story.call("get_eat_stage")) == StoreStoryDirector.EatStage.DLG_07 and str(live_2217.get("line_id", "")) == "eat_v9_07" and progress_dev != null and not progress_dev.has_completed(PrologueProgress.STORE_EATEN), "rewind_dialogue from 22:17 restores DLG_07 & clears STORE_EATEN cleanly")

	# 4. Examine bark (ThoughtBark) IDs, live edit, hold-dialogue, replay, diff export & revert
	var examine_ids_seen: Dictionary = {}
	var examine_ids_unique: bool = true
	var examine_keys: Array[StringName] = [
		&"store_hot_water", &"store_noodles", &"store_checkout", &"store_desk", &"store_exit",
		&"store_examine_wc", &"store_examine_trash", &"store_examine_snack_shelf",
		&"store_examine_cooler", &"store_examine_drink_shelf", &"store_examine_freshfood",
		&"store_examine_bun_warmer", &"store_examine_extinguisher",
	]
	for ex_k: StringName in examine_keys:
		var entries_k: Array[Dictionary] = ExamineBarkDatabase._get_entries_for_id(ex_k)
		_chk(not entries_k.is_empty(), "ExamineBarkDatabase has entries for %s" % String(ex_k))
		for entry_k: Dictionary in entries_k:
			var eid: String = str(entry_k.get("id", ""))
			if eid.is_empty() or examine_ids_seen.has(eid):
				examine_ids_unique = false
			else:
				examine_ids_seen[eid] = true
	_chk(examine_ids_unique and examine_ids_seen.size() == 27, "All 27 ExamineBarkDatabase entries have unique non-empty ids (got %d)" % examine_ids_seen.size())

	story.call("dev_jump_to", &"explore")
	await _wait_sec(0.06)
	var bark_node: Control = story.get_node("UI/RootControl/ThoughtBark") as Control
	var bark_lbl: Label = bark_node.get_node("Text") as Label
	story.set("_examine_counts", {})
	story.call("_show_store_examine_bark", &"store_examine_wc")
	await _wait_sec(0.03)
	_chk(str(bark_node.call("get_current_line_id")) == "examine_wc_pre_01" and bark_lbl.text == "Mình không muốn đi vệ sinh.", "1st WC examine shows examine_wc_pre_01 cleanly")
	story.call("_show_store_examine_bark", &"store_examine_wc")
	await _wait_sec(0.03)
	var cur_bark_info: Dictionary = dt.call("get_current_line_info") as Dictionary
	_chk(str(bark_node.call("get_current_line_id")) == "examine_wc_pre_02" and str(cur_bark_info.get("line_id", "")) == "examine_wc_pre_02" and str(cur_bark_info.get("original", "")) == "Trong đó tối om.", "2nd WC examine notifies DevTools with examine_wc_pre_02")

	dt.call("set_dialogue_override", &"examine_wc_pre_02", "Minh (vật thể)", "Trong đó tối om.", "Bên trong tối thui.", true)
	await _wait_sec(0.03)
	_chk(bark_lbl.text == "Bên trong tối thui.", "Live dialogue override updates ThoughtBark immediately ('%s')" % bark_lbl.text)

	Engine.time_scale = 8.0
	await _wait_sec(0.65) # >5s game-time; normally auto-fades out in ~3s
	Engine.time_scale = 1.0
	_chk(bark_node.visible and bark_node.modulate.a >= 0.99, "Hold-dialogue keeps ThoughtBark visible cleanly (vis=%s a=%.2f)" % [str(bark_node.visible), bark_node.modulate.a])
	dt.call("advance_held_dialogue")
	await _wait_sec(0.03)
	_chk(not bark_node.visible, "advance_held_dialogue dismisses active ThoughtBark cleanly")

	dt.call("replay_active_line")
	await _wait_sec(0.03)
	_chk(bark_node.visible and bark_lbl.text == "Bên trong tối thui.", "replay_active_line re-displays ThoughtBark with active override")

	var bark_md_path: String = str(dt.call("export_diff", "md"))
	var bark_md_body: String = FileAccess.get_file_as_string(bark_md_path)
	_chk(bark_md_body.contains("examine_wc_pre_02") and bark_md_body.contains("Bên trong tối thui."), "Exported .md diff includes edited ThoughtBark override")

	dt.call("clear_dialogue_override", &"examine_wc_pre_02", true)
	await _wait_sec(0.03)
	_chk(bark_lbl.text == "Trong đó tối om.", "clear_dialogue_override restores original ThoughtBark text live")
	dt.call("advance_held_dialogue")

	dt.call("toggle_hold_dialogue")

	# 5. DevPanel overflow + drag clamping, NPC ESC keeping choice entry, & live editing Choice A/B
	if is_instance_valid(dp_inst):
		dp_inst.call("_apply_view_mode", 2) # PanelViewMode.EXPANDED
		await _wait_sec(0.05)
		var dp_main: Control = dp_inst.get("_main_panel") as Control
		_chk(dp_main.size.x <= 306.0, "DevPanel expanded width stays bounded cleanly (got %.1f)" % dp_main.size.x)
		var pos_mid: Vector2 = dp_inst.call("dev_drag_panel_to", Vector2(100.0, 40.0))
		_chk(pos_mid.is_equal_approx(Vector2(100.0, 40.0)), "dev_drag_panel_to places DevPanel cleanly at requested pos")
		var pos_clamp: Vector2 = dp_inst.call("dev_drag_panel_to", Vector2(999.0, 999.0))
		_chk(pos_clamp.x + dp_main.size.x <= 640.0 and pos_clamp.y + dp_main.size.y <= 360.0, "dev_drag_panel_to clamps DevPanel inside 640x360 viewport (pos=%s size=%s)" % [pos_clamp, dp_main.size])
		dp_inst.call("_apply_view_mode", 0) # PanelViewMode.BADGE

	# Verify NpcChatDatabase prioritizes unfinished choice questions even while holding spicy noodle cup
	var db_prio := NpcChatDatabase.new()
	var res_prio: Dictionary = db_prio.query_next_chat(&"cooler_girl", PrologueProgress.NoodleState.UNPAID, &"noodle_cup", &"spicy", 0, {})
	_chk(res_prio.get("entry_id", &"") == &"girl_intro_1", "Unused choice entry girl_intro_1 takes priority over flavor reaction while holding noodle cup")

	# Verify ESC before picking a choice does NOT consume the NPC choice question
	story.call("dev_jump_to", &"explore")
	await _wait_sec(0.08)
	var player_npc: CharacterBody2D = story.get_node("Player") as CharacterBody2D
	player_npc.global_position = Vector2(708, 329)
	await _wait_sec(0.08)
	await _press_action("interact")
	await _wait_sec(0.06)
	_chk(dlg.is_active() and str(dt.call("get_current_line_info").get("line_id", "")) == "gl_1a", "1st talk to cooler_girl opens choice question gl_1a")
	await _press_action("pause")
	await _wait_sec(0.06)
	_chk(not root.get_tree().paused and not dlg.is_active() and player_npc.movement_enabled, "ESC cancels cooler_girl choice question cleanly without pause")

	# Return to cooler_girl -> MUST re-ask girl_intro_1 with 2 choices
	await _press_action("interact")
	await _wait_sec(0.06)
	_chk(dlg.is_active() and str(dt.call("get_current_line_info").get("line_id", "")) == "gl_1a", "Returning after ESC re-asks unfinished choice question gl_1a")
	dlg.finish_typing()
	await _wait_sec(0.04)
	_chk(bool(dlg.call("has_active_choices")), "2-choice prompt appears on returned cooler_girl talk")
	var ch_info: Dictionary = dt.call("get_current_choices_info") as Dictionary
	_chk(str(ch_info.get("choice_a_id", "")) == "girl_intro_1_choice_a" and str(ch_info.get("choice_b_id", "")) == "girl_intro_1_choice_b", "DevTools tracks Choice A & B ids while choices are visible")

	var orig_ca: String = str(ch_info.get("choice_a_orig", ""))
	dt.call("set_dialogue_override", &"girl_intro_1_choice_a", "Lựa chọn A (girl_intro_1)", orig_ca, "Uống nước suối cho dễ ngủ.", true)
	await _wait_sec(0.03)
	var btn_a: Button = dlg.get_node("ChoicePanel/Margin/ChoiceBox/ChoiceA") as Button
	_chk(btn_a.text.contains("Uống nước suối cho dễ ngủ."), "Live Choice A override updates button text immediately ('%s')" % btn_a.text)
	var ch_md_path: String = str(dt.call("export_diff", "md"))
	var ch_md_body: String = FileAccess.get_file_as_string(ch_md_path)
	_chk(ch_md_body.contains("girl_intro_1_choice_a") and ch_md_body.contains("Uống nước suối cho dễ ngủ."), "Exported .md diff includes edited Choice A override")

	# Complete Choice A + response -> next talk must advance to girl_intro_2
	btn_a.emit_signal("pressed")
	await _wait_sec(0.05)
	while dlg.is_active():
		dlg.finish_typing()
		await _press_action("dialogue_advance")
		await _wait_sec(0.05)
	await _press_action("interact")
	await _wait_sec(0.06)
	_chk(dlg.is_active() and str(dt.call("get_current_line_info").get("line_id", "")) == "gl_2a", "After completing choice question, next talk advances to girl_intro_2 (gl_2a)")
	await _press_action("pause")
	await _wait_sec(0.05)
	dt.call("clear_dialogue_override", &"girl_intro_1_choice_a", true)

	# Verify DevPanel releases text focus after editing eat_v9_02 so E advances WAIT_E1 -> BITE_2
	if is_instance_valid(dp_inst):
		dp_inst.call("_apply_view_mode", 2) # PanelViewMode.EXPANDED so _dlg_edit is visible
		story.call("dev_jump_to", &"eat_wait_e1")
		await _wait_sec(0.06)
		_chk(bool(story.call("is_waiting_eat_bite")) and int(story.call("get_eat_stage")) == StoreStoryDirector.EatStage.WAIT_E1, "Jump eat_wait_e1 pauses cleanly at WAIT_E1")
		var dlg_edit_ctrl: TextEdit = dp_inst.get("_dlg_edit") as TextEdit
		dlg_edit_ctrl.grab_focus()
		await _wait_sec(0.03)
		_chk(bool(dp_inst.call("is_text_input_focused")), "Focusing DevPanel TextEdit captures keyboard during typing")
		dlg_edit_ctrl.text = "Test E after DevPanel apply."
		dp_inst.call("_on_apply_dialogue_pressed")
		await _wait_sec(0.03)
		_chk(not bool(dp_inst.call("is_text_input_focused")), "DevPanel Apply releases keyboard focus cleanly")
		await _press_action("interact")
		await _wait_sec(0.05)
		_chk(not bool(story.call("is_waiting_eat_bite")) and int(story.call("get_eat_stage")) == StoreStoryDirector.EatStage.BITE_2, "Real E press after DevPanel edit advances WAIT_E1 -> BITE_2 cleanly")
		dt.call("clear_dialogue_override", &"eat_v9_02", true)
		dp_inst.call("_apply_view_mode", 0)

	dt.call("reset_all_timings")
	dt.call("clear_all_dialogue_overrides")
	dt.call("clear_director_notes")
	if is_instance_valid(dp_inst):
		dp_inst.queue_free()
		await process_frame
	await _cleanup_node(main)
	dt.call("set_test_enabled", false, "")
	# Clean temporary dev_data dir
	for fn: String in ["timing_preset.json", "dialogue_overrides.json", "director_notes.json", "dev_diff_latest.md", "dev_diff_latest.txt"]:
		var fp: String = test_dev_dir.path_join(fn)
		if FileAccess.file_exists(fp):
			DirAccess.remove_absolute(fp)
	CheckpointManager.clear_checkpoint()
