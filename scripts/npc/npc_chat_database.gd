class_name NpcChatDatabase
extends RefCounted
## Data-driven ordinary banter catalog for the 4 store NPCs plus reusable schema slots
## reserved for post-store scenes (road_home, dorm_lobby) in later chapters.

var _profiles: Dictionary = {}


func _init() -> void:
	_build_store_profiles()
	_register_future_scene_profiles()


func get_profile(npc_id: StringName) -> NpcChatProfile:
	return _profiles.get(npc_id, null) as NpcChatProfile


func get_store_npc_ids() -> Array[StringName]:
	return [&"staff", &"cooler_girl", &"backpack_guy", &"bar_student"]


func get_future_scene_npc_ids() -> Array[StringName]:
	return [&"street_vendor", &"road_student", &"dorm_guard", &"lobby_student"]


func query_next_chat(
		npc_id: StringName,
		noodle_state: int,
		held_item: StringName,
		flavor: StringName,
		talk_count: int,
		used_entry_ids: Dictionary,
		action_tags: Array[StringName] = []
) -> Dictionary:
	var profile: NpcChatProfile = get_profile(npc_id)
	if profile == null:
		return {}

	var best_entry: NpcChatEntry = null
	var best_score: int = -1
	for entry: NpcChatEntry in profile.entries:
		if used_entry_ids.get(entry.entry_id, false):
			continue
		if noodle_state < entry.min_noodle_state or noodle_state > entry.max_noodle_state:
			continue
		if talk_count < entry.talk_count_min or talk_count > entry.talk_count_max:
			continue
		if not entry.required_held_item.is_empty() and entry.required_held_item != held_item:
			continue
		if not entry.required_flavor.is_empty() and entry.required_flavor != flavor:
			continue
		if not entry.required_action_tag.is_empty() and not (entry.required_action_tag in action_tags):
			continue

		var score: int = 1
		if not entry.required_action_tag.is_empty():
			score += 8
		if not entry.required_held_item.is_empty():
			score += 6
		if not entry.required_flavor.is_empty():
			score += 4
		if entry.min_noodle_state > 0 or entry.max_noodle_state < 99:
			score += 3
		if entry.min_noodle_state == entry.max_noodle_state:
			score += 2
		if entry.talk_count_min > 0:
			score += 2
		if not entry.choice_a_label.is_empty() and noodle_state < PrologueProgress.NoodleState.EATEN:
			score += 12
		if score > best_score:
			best_score = score
			best_entry = entry

	if best_entry != null:
		var seq := DialogueSequence.new()
		seq.dialogue_id = best_entry.entry_id
		seq.lines = best_entry.lines.duplicate()
		return {
			"entry_id": best_entry.entry_id,
			"entry": best_entry,
			"sequence": seq,
			"is_fallback": false,
		}

	if profile.fallback_lines.is_empty():
		return {}
	var fb_idx: int = posmod(talk_count, profile.fallback_lines.size())
	var fb_line: DialogueLine = profile.fallback_lines[fb_idx]
	var fb_seq := DialogueSequence.new()
	fb_seq.dialogue_id = StringName("%s_fallback_%d" % [String(npc_id), fb_idx])
	fb_seq.lines = Array([fb_line], TYPE_OBJECT, &"Resource", DialogueLine)
	return {
		"entry_id": fb_seq.dialogue_id,
		"entry": null,
		"sequence": fb_seq,
		"is_fallback": true,
	}


func _mk_line(id_str: String, speaker: String, speaker_id: StringName, txt: String) -> DialogueLine:
	var l := DialogueLine.new()
	l.line_id = StringName(id_str)
	l.speaker = speaker
	l.speaker_id = speaker_id
	l.text = txt
	l.line_type = DialogueLine.LineType.SPOKEN
	l.silent_typewriter = false
	return l


func _mk_entry(
		id_str: String,
		npc_id: StringName,
		scene_id: StringName,
		min_st: int,
		max_st: int,
		held_req: StringName,
		flavor_req: StringName,
		t_min: int,
		lines_arr: Array[DialogueLine],
		action_req: StringName = &""
) -> NpcChatEntry:
	var e := NpcChatEntry.new()
	e.entry_id = StringName(id_str)
	e.npc_id = npc_id
	e.scene_id = scene_id
	e.min_noodle_state = min_st
	e.max_noodle_state = max_st
	e.required_held_item = held_req
	e.required_flavor = flavor_req
	e.required_action_tag = action_req
	e.talk_count_min = t_min
	e.lines = lines_arr
	return e


func _build_store_profiles() -> void:
	var s_none: int = PrologueProgress.NoodleState.NONE
	var s_unpaid: int = PrologueProgress.NoodleState.UNPAID
	var s_paid: int = PrologueProgress.NoodleState.PAID
	var s_prep: int = PrologueProgress.NoodleState.PREPARED
	var s_eaten: int = PrologueProgress.NoodleState.EATEN

	# 1. Store Staff (Nhân viên)
	var staff := NpcChatProfile.new()
	staff.npc_id = &"staff"
	staff.display_name = "Nhân viên"
	staff.scene_id = &"store"
	staff.voice_id = &"staff"
	staff.entries = [
		_mk_entry("staff_intro_1", &"staff", &"store", s_none, s_none, &"", &"", 0, [
			_mk_line("st_1a", "Nhân viên", &"staff", "Chào em. Mì với đồ ăn ở dãy giữa nha."),
			_mk_line("st_1b", "Nhân viên", &"staff", "Bánh bao mới hấp xong đó em."),
		]),
		_mk_entry("staff_intro_2", &"staff", &"store", s_none, s_none, &"", &"", 1, [
			_mk_line("st_2a", "Nhân viên", &"staff", "Ca này vắng ghê. Chắc lát nữa mới đông."),
		]),
		_mk_entry("staff_pour_stopped", &"staff", &"store", s_prep, s_prep, &"noodle_cup", &"", 0, [
			_mk_line("st_ps", "Nhân viên", &"staff", "Nãy em nhả vòi sớm quá. Nước đủ vạch chưa?"),
		], &"pour_stopped"),
		_mk_entry("staff_pour_clean", &"staff", &"store", s_prep, s_prep, &"noodle_cup", &"", 0, [
			_mk_line("st_pc", "Nhân viên", &"staff", "Đủ vạch rồi đó em. Đậy nắp chờ mì chín nha."),
		], &"pour_clean"),
		_mk_entry("staff_cup_1", &"staff", &"store", s_paid, s_prep, &"noodle_cup", &"", 0, [
			_mk_line("st_3a", "Nhân viên", &"staff", "Đũa với giấy ăn ở hũ cạnh quầy nha em."),
		]),
		_mk_entry("staff_eaten_1", &"staff", &"store", s_eaten, s_eaten, &"", &"", 0, [
			_mk_line("st_5a", "Nhân viên", &"staff", "Xong rồi hả em? Đồ trên bàn nhớ lấy nha."),
		]),
	]
	staff.fallback_lines = [
		_mk_line("st_fb_0", "Nhân viên", &"staff", "Cần thêm giấy ăn không em?"),
		_mk_line("st_fb_1", "Nhân viên", &"staff", "Cảm ơn em nha."),
	]
	_profiles[&"staff"] = staff

	# 2. Cooler Girl (Cô gái tủ nước — ordinary student stranger)
	var girl := NpcChatProfile.new()
	girl.npc_id = &"cooler_girl"
	girl.display_name = "Cô gái tủ nước"
	girl.scene_id = &"store"
	girl.voice_id = &"cooler_girl"

	var g1 := _mk_entry("girl_intro_1", &"cooler_girl", &"store", s_none, s_prep, &"", &"", 0, [
		_mk_line("gl_1a", "Cô gái tủ nước", &"cooler_girl", "Bạn ơi, uống trà ô long giờ này có khó ngủ không?"),
	])
	g1.choice_a_label = "Nước suối đi. Trà giờ này chắc khó ngủ."
	g1.choice_a_lines = [
		_mk_line("gl_1a_res", "Cô gái tủ nước", &"cooler_girl", "Ừ ha. Mình lấy nước suối vậy. Cảm ơn bạn nha."),
	]
	g1.choice_b_label = "Trà ô long chắc đỡ ngấy hơn."
	g1.choice_b_lines = [
		_mk_line("gl_1b_res", "Cô gái tủ nước", &"cooler_girl", "Ừ, uống với mì chắc vừa."),
	]

	var g2 := _mk_entry("girl_intro_2", &"cooler_girl", &"store", s_none, s_prep, &"", &"", 1, [
		_mk_line("gl_2a", "Cô gái tủ nước", &"cooler_girl", "Mai kiểm tra tiết đầu mà mình còn chưa ôn xong."),
	])
	var g3_life := _mk_entry("girl_intro_3", &"cooler_girl", &"store", s_none, s_prep, &"", &"", 2, [
		_mk_line("gl_2c", "Cô gái tủ nước", &"cooler_girl", "Mình lấy chai nước rồi về ôn tiếp đây."),
	])
	var g_pour_stop := _mk_entry("girl_pour_stopped", &"cooler_girl", &"store", s_prep, s_prep, &"noodle_cup", &"", 0, [
		_mk_line("gl_ps", "Cô gái tủ nước", &"cooler_girl", "Nãy bạn nhả vòi sớm quá. Mì đủ nước chưa?"),
	], &"pour_stopped")
	var g3_spicy := _mk_entry("girl_cup_spicy", &"cooler_girl", &"store", s_unpaid, s_prep, &"noodle_cup", &"spicy", 0, [
		_mk_line("gl_3s", "Cô gái tủ nước", &"cooler_girl", "Mì Cay Hải Sản à? Mình ăn cay kém lắm."),
	])
	var g3_chicken := _mk_entry("girl_cup_chicken", &"cooler_girl", &"store", s_unpaid, s_prep, &"noodle_cup", &"chicken", 0, [
		_mk_line("gl_3c", "Cô gái tủ nước", &"cooler_girl", "Mì Gà Nấm Thanh à? Mình cũng hay lấy vị này."),
	])
	girl.entries = [g1, g2, g3_life, g_pour_stop, g3_spicy, g3_chicken]
	girl.fallback_lines = [
		_mk_line("gl_fb_0", "Cô gái tủ nước", &"cooler_girl", "Mình lấy chai này rồi về nha."),
		_mk_line("gl_fb_1", "Cô gái tủ nước", &"cooler_girl", "Bạn ăn ngon nha."),
	]
	_profiles[&"cooler_girl"] = girl

	# 3. Backpack Guy (Anh balo — ordinary night-shift worker)
	var bg := NpcChatProfile.new()
	bg.npc_id = &"backpack_guy"
	bg.display_name = "Anh balo"
	bg.scene_id = &"store"
	bg.voice_id = &"backpack_guy"
	bg.entries = [
		_mk_entry("bp_intro_1", &"backpack_guy", &"store", s_none, s_prep, &"", &"", 0, [
			_mk_line("bp_1a", "Anh balo", &"backpack_guy", "Cơm cuộn này sắp giảm giá rồi. Anh đợi tem vàng đây."),
		]),
		_mk_entry("bp_intro_2", &"backpack_guy", &"store", s_none, s_prep, &"", &"", 1, [
			_mk_line("bp_2a", "Anh balo", &"backpack_guy", "Chuyến xe buýt cuối chạy rồi."),
		]),
		_mk_entry("bp_cup_spicy", &"backpack_guy", &"store", s_unpaid, s_prep, &"noodle_cup", &"spicy", 0, [
			_mk_line("bp_3s", "Anh balo", &"backpack_guy", "Mì Cay Hải Sản à? Anh ăn cay kém."),
		]),
		_mk_entry("bp_cup_chicken", &"backpack_guy", &"store", s_unpaid, s_prep, &"noodle_cup", &"chicken", 0, [
			_mk_line("bp_3c", "Anh balo", &"backpack_guy", "Mì Gà Nấm Thanh à? Vị này chắc dễ ăn hơn."),
		]),
	]
	bg.fallback_lines = [
		_mk_line("bp_fb_0", "Anh balo", &"backpack_guy", "Anh lấy hộp này rồi, ra tính tiền đây."),
		_mk_line("bp_fb_1", "Anh balo", &"backpack_guy", "Ừ, em ăn ngon nha."),
	]
	_profiles[&"backpack_guy"] = bg

	# 4. Bar Student (Cậu tai nghe — quiet, slight headphone lag)
	var bar := NpcChatProfile.new()
	bar.npc_id = &"bar_student"
	bar.display_name = "Cậu tai nghe"
	bar.scene_id = &"store"
	bar.voice_id = &"bar_student"

	var b1 := _mk_entry("bar_intro_1", &"bar_student", &"store", s_none, s_eaten, &"", &"", 0, [
		_mk_line("br_1a", "Cậu tai nghe", &"bar_student", "Ơ, cậu gọi mình à? Xin lỗi, tai nghe hơi to."),
		_mk_line("br_1b", "Cậu tai nghe", &"bar_student", "Mình nghe nhạc cho đỡ buồn ngủ."),
	])
	b1.choice_a_label = "Nghe nhạc đỡ buồn ngủ ha."
	b1.choice_a_lines = [
		_mk_line("br_1a_res", "Cậu tai nghe", &"bar_student", "Ừ. Không có nhạc chắc mình ngủ gục rồi."),
	]
	b1.choice_b_label = "Ừ, mình hỏi chút thôi."
	b1.choice_b_lines = [
		_mk_line("br_1b_res", "Cậu tai nghe", &"bar_student", "Không sao. Mình nghỉ tay chút thôi."),
	]

	var b2 := _mk_entry("bar_intro_2", &"bar_student", &"store", s_none, s_prep, &"", &"", 1, [
		_mk_line("br_2a", "Cậu tai nghe", &"bar_student", "Ngồi sát kính đỡ bí hơn."),
	])
	var b2_life := _mk_entry("bar_intro_3", &"bar_student", &"store", s_none, s_eaten, &"", &"", 2, [
		_mk_line("br_2b", "Cậu tai nghe", &"bar_student", "Mình đang sửa bài, ngồi đây yên hơn."),
	])
	var b3_spicy := _mk_entry("bar_cup_spicy", &"bar_student", &"store", s_unpaid, s_prep, &"noodle_cup", &"spicy", 0, [
		_mk_line("br_3s", "Cậu tai nghe", &"bar_student", "Mì Cay Hải Sản à? Ngửi thơm ghê."),
	])
	var b3_chicken := _mk_entry("bar_cup_chicken", &"bar_student", &"store", s_unpaid, s_prep, &"noodle_cup", &"chicken", 0, [
		_mk_line("br_3c", "Cậu tai nghe", &"bar_student", "Mì Gà Nấm Thanh à? Mùi thơm thật."),
	])
	var b4 := _mk_entry("bar_eaten_1", &"bar_student", &"store", s_eaten, s_eaten, &"", &"", 0, [
		_mk_line("br_4a", "Cậu tai nghe", &"bar_student", "Cũng muộn rồi. Mình về đây."),
	])
	bar.entries = [b1, b2, b2_life, b3_spicy, b3_chicken, b4]
	bar.fallback_lines = [
		_mk_line("br_fb_0", "Cậu tai nghe", &"bar_student", "Ừm."),
		_mk_line("br_fb_1", "Cậu tai nghe", &"bar_student", "Về cẩn thận nhé."),
	]
	_profiles[&"bar_student"] = bar


func _register_future_scene_profiles() -> void:
	# Structural skeletons reserved for later chapters (road_home & dorm_lobby).
	# Kept empty in store demo so zero post-store lore ships inside store gameplay.
	var future_specs: Array = [
		[&"street_vendor", "Bà bán nước", &"road_home", &"cooler_girl"],
		[&"road_student", "Sinh viên ngược chiều", &"road_home", &"minh"],
		[&"dorm_guard", "Bảo vệ sảnh", &"dorm_lobby", &"backpack_guy"],
		[&"lobby_student", "Sinh viên chờ thang", &"dorm_lobby", &"bar_student"],
	]
	for spec: Array in future_specs:
		var prof := NpcChatProfile.new()
		prof.npc_id = spec[0]
		prof.display_name = spec[1]
		prof.scene_id = spec[2]
		prof.voice_id = spec[3]
		_profiles[prof.npc_id] = prof
