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
		if entry.talk_count_min > 0:
			score += 2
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
			_mk_line("st_1a", "Nhân viên", &"staff", "Chào em. Tối nay muốn ăn gì cứ tự chọn ở dãy giữa nhé."),
			_mk_line("st_1b", "Nhân viên", &"staff", "Tủ bánh bao vừa hấp mẻ mới xong, trời khuya ăn cho ấm bụng."),
		]),
		_mk_entry("staff_intro_2", &"staff", &"store", s_none, s_none, &"", &"", 1, [
			_mk_line("st_2a", "Nhân viên", &"staff", "Ca đêm nay cũng vắng hơn mọi hôm, chủ yếu mấy bạn học khuya ghé mua mì."),
			_mk_line("st_2b", "Nhân viên", &"staff", "À, nhà vệ sinh tụi chị vừa khóa lau dọn sau 22 giờ rồi nha em."),
		]),
		_mk_entry("staff_intro_3", &"staff", &"store", s_none, s_prep, &"", &"", 2, [
			_mk_line("st_2c", "Nhân viên", &"staff", "Chị trực ca khuya tới sáu giờ sáng, ban ngày ngủ bù rồi chiều phụ mẹ bán hàng."),
		]),
		_mk_entry("staff_pour_stopped", &"staff", &"store", s_prep, s_prep, &"noodle_cup", &"", 0, [
			_mk_line("st_ps", "Nhân viên", &"staff", "Nãy thấy em buông vòi sớm, nước chưa ngập vạch ăn mì dễ bị sượng đó."),
		], &"pour_stopped"),
		_mk_entry("staff_pour_clean", &"staff", &"store", s_prep, s_prep, &"noodle_cup", &"", 0, [
			_mk_line("st_pc", "Nhân viên", &"staff", "Chế nước vừa vạch rồi đó em, đậy nắp tầm hai phút là mì chín đều."),
		], &"pour_clean"),
		_mk_entry("staff_cup_1", &"staff", &"store", s_paid, s_prep, &"noodle_cup", &"", 0, [
			_mk_line("st_3a", "Nhân viên", &"staff", "Cây nước nóng ngay cạnh bàn tròn đó em, nhấn vòi vừa tay thôi kẻo bắn."),
			_mk_line("st_3b", "Nhân viên", &"staff", "Giấy ăn với đũa thêm chị để sẵn trong hũ nhỏ trên quầy bar."),
		]),
		_mk_entry("staff_cup_2", &"staff", &"store", s_paid, s_prep, &"noodle_cup", &"", 1, [
			_mk_line("st_4a", "Nhân viên", &"staff", "Vị đó tối nay mấy bạn sinh viên mua nhiều nhất luôn đấy."),
		]),
		_mk_entry("staff_eat_fast", &"staff", &"store", s_eaten, s_eaten, &"", &"", 0, [
			_mk_line("st_ef", "Nhân viên", &"staff", "Ăn nhanh vậy khuya dễ nặng bụng đó em, uống miếng nước rồi hãy về."),
		], &"eat_fast"),
		_mk_entry("staff_eat_slow", &"staff", &"store", s_eaten, s_eaten, &"", &"", 0, [
			_mk_line("st_es", "Nhân viên", &"staff", "Ngồi ăn thong thả vậy dễ tiêu hơn hẳn, ngoài đường khuya giờ cũng mát."),
		], &"eat_slow"),
		_mk_entry("staff_eaten_1", &"staff", &"store", s_eaten, s_eaten, &"", &"", 0, [
			_mk_line("st_5a", "Nhân viên", &"staff", "Ăn xong rồi hả em. Ngoài đường khuya gió hơi lạnh, đi về cẩn thận nhé."),
		]),
	]
	staff.fallback_lines = [
		_mk_line("st_fb_0", "Nhân viên", &"staff", "Cần lấy thêm túi hay giấy ăn cứ bảo chị nhé."),
		_mk_line("st_fb_1", "Nhân viên", &"staff", "Mai rảnh ghé tiệm ủng hộ tiếp nha em."),
	]
	_profiles[&"staff"] = staff

	# 2. Cooler Girl (Cô gái tủ nước — ordinary student stranger)
	var girl := NpcChatProfile.new()
	girl.npc_id = &"cooler_girl"
	girl.display_name = "Cô gái tủ nước"
	girl.scene_id = &"store"
	girl.voice_id = &"cooler_girl"

	var g1 := _mk_entry("girl_intro_1", &"cooler_girl", &"store", s_none, s_prep, &"", &"", 0, [
		_mk_line("gl_1a", "Cô gái tủ nước", &"cooler_girl", "À... xin lỗi, theo cậu tối muộn thế này nên uống nước suối hay trà ô long cho đỡ ngấy nhỉ?"),
	])
	g1.choice_a_label = "Nước suối cho dễ ngủ."
	g1.choice_a_lines = [
		_mk_line("gl_1a_res", "Cô gái tủ nước", &"cooler_girl", "Ừ nhỉ, uống trà khuya quá lát lại khó ngủ. Cảm ơn cậu nhé."),
	]
	g1.choice_b_label = "Trà ô long đỡ ngán hơn."
	g1.choice_b_lines = [
		_mk_line("gl_1b_res", "Cô gái tủ nước", &"cooler_girl", "Nghe hợp lý phết, đồ không đường tối ăn kèm lại đỡ ngán hơn."),
	]

	var g2 := _mk_entry("girl_intro_2", &"cooler_girl", &"store", s_none, s_prep, &"", &"", 1, [
		_mk_line("gl_2a", "Cô gái tủ nước", &"cooler_girl", "Mai mình có bài kiểm tra tiết đầu, ở nhà buồn ngủ quá nên ra đây ngồi tỉnh táo chút."),
		_mk_line("gl_2b", "Cô gái tủ nước", &"cooler_girl", "À, dãy bàn góc trong có một ổ cắm bị lỏng đấy, nãy mình cắm thử không vào điện."),
	])
	var g3_life := _mk_entry("girl_intro_3", &"cooler_girl", &"store", s_none, s_prep, &"", &"", 2, [
		_mk_line("gl_2c", "Cô gái tủ nước", &"cooler_girl", "Mình mới tan ca làm thêm ngoài quán lúc chín rưỡi, tiện tạt qua mua chai nước về ôn bài."),
	])
	var g_pour_stop := _mk_entry("girl_pour_stopped", &"cooler_girl", &"store", s_prep, s_prep, &"noodle_cup", &"", 0, [
		_mk_line("gl_ps", "Cô gái tủ nước", &"cooler_girl", "Ủa nãy thấy cậu buông tay ở bình nước nóng sớm thế, nhớ chế đủ không mì còn cứng đấy."),
	], &"pour_stopped")
	var g3_spicy := _mk_entry("girl_cup_spicy", &"cooler_girl", &"store", s_unpaid, s_prep, &"noodle_cup", &"spicy", 0, [
		_mk_line("gl_3s", "Cô gái tủ nước", &"cooler_girl", "Ly mì hải sản đó cay lắm đấy, lát châm nước nóng nhớ canh vạch vừa đủ thôi."),
	])
	var g3_chicken := _mk_entry("girl_cup_chicken", &"cooler_girl", &"store", s_unpaid, s_prep, &"noodle_cup", &"chicken", 0, [
		_mk_line("gl_3c", "Cô gái tủ nước", &"cooler_girl", "Vị gà nấm thanh hơn hẳn, giờ khuya ăn vậy đỡ nóng ruột."),
	])
	girl.entries = [g1, g2, g3_life, g_pour_stop, g3_spicy, g3_chicken]
	girl.fallback_lines = [
		_mk_line("gl_fb_0", "Cô gái tủ nước", &"cooler_girl", "Mình lấy chai này xong cũng về luôn đây."),
		_mk_line("gl_fb_1", "Cô gái tủ nước", &"cooler_girl", "Cậu ăn tối tự nhiên nhé."),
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
			_mk_line("bp_1a", "Anh balo", &"backpack_guy", "Tầm sau 22 giờ mấy hộp cơm cuộn ở tủ này hay giảm giá, tiện cho ai tan ca muộn."),
		]),
		_mk_entry("bp_intro_2", &"backpack_guy", &"store", s_none, s_prep, &"", &"", 1, [
			_mk_line("bp_2a", "Anh balo", &"backpack_guy", "Xe buýt chuyến cuối khu này chạy ngang lúc 21 giờ rưỡi rồi."),
			_mk_line("bp_2b", "Anh balo", &"backpack_guy", "Giờ này quanh đây chỉ còn quán hủ tiếu đầu ngõ mở đèn tới khuya thôi."),
		]),
		_mk_entry("bp_intro_3", &"backpack_guy", &"store", s_none, s_prep, &"", &"", 2, [
			_mk_line("bp_2c", "Anh balo", &"backpack_guy", "Anh làm kiểm kho bến xe gần đây, hôm nào tăng ca cũng ghé tủ này lót dạ rồi mới về."),
		]),
		_mk_entry("bp_cup_spicy", &"backpack_guy", &"store", s_unpaid, s_prep, &"noodle_cup", &"spicy", 0, [
			_mk_line("bp_3s", "Anh balo", &"backpack_guy", "Vị cay hải sản nóng người phết, đêm gió ăn một ly là tỉnh ngủ luôn."),
		]),
		_mk_entry("bp_cup_chicken", &"backpack_guy", &"store", s_unpaid, s_prep, &"noodle_cup", &"chicken", 0, [
			_mk_line("bp_3c", "Anh balo", &"backpack_guy", "Mì gà nấm dễ nuốt hơn mấy vị cay, ăn xong ngủ cũng êm bụng."),
		]),
	]
	bg.fallback_lines = [
		_mk_line("bp_fb_0", "Anh balo", &"backpack_guy", "Anh chọn hộp này rồi ra thanh toán luôn đây."),
		_mk_line("bp_fb_1", "Anh balo", &"backpack_guy", "Chúc em ăn ngon miệng nhé."),
	]
	_profiles[&"backpack_guy"] = bg

	# 4. Bar Student (Cậu tai nghe — quiet, slight headphone lag)
	var bar := NpcChatProfile.new()
	bar.npc_id = &"bar_student"
	bar.display_name = "Cậu tai nghe"
	bar.scene_id = &"store"
	bar.voice_id = &"bar_student"

	var b1 := _mk_entry("bar_intro_1", &"bar_student", &"store", s_none, s_eaten, &"", &"", 0, [
		_mk_line("br_1a", "Cậu tai nghe", &"bar_student", "...Hả? À, xin lỗi, mình đang đeo tai nghe nên không để ý."),
		_mk_line("br_1b", "Cậu tai nghe", &"bar_student", "Mình bật list nhạc không lời nghe cho đỡ buồn ngủ thôi."),
	])
	b1.choice_a_label = "Nhạc nhẹ hợp ca khuya đấy."
	b1.choice_a_lines = [
		_mk_line("br_1a_res", "Cậu tai nghe", &"bar_student", "Ừ, nghe đều đều đỡ bị phân tâm hơn tiếng xe ngoài đường."),
	]
	b1.choice_b_label = "Ừ, thôi mình không làm phiền."
	b1.choice_b_lines = [
		_mk_line("br_1b_res", "Cậu tai nghe", &"bar_student", "Không sao đâu, giờ khuya tiệm yên tĩnh mà."),
	]

	var b2 := _mk_entry("bar_intro_2", &"bar_student", &"store", s_none, s_prep, &"", &"", 1, [
		_mk_line("br_2a", "Cậu tai nghe", &"bar_student", "Ngồi dãy bar sát kính nhìn ra phố đỡ mỏi mắt hơn ngồi phòng kín."),
	])
	var b2_life := _mk_entry("bar_intro_3", &"bar_student", &"store", s_none, s_eaten, &"", &"", 2, [
		_mk_line("br_2b", "Cậu tai nghe", &"bar_student", "Mình đang sửa dở bài thiết kế cuối kỳ nên ra đây ngồi tránh gõ phím ồn ào phòng trọ."),
	])
	var b3_spicy := _mk_entry("bar_cup_spicy", &"bar_student", &"store", s_unpaid, s_prep, &"noodle_cup", &"spicy", 0, [
		_mk_line("br_3s", "Cậu tai nghe", &"bar_student", "Mùi mì hải sản cay bay tới tận đây... chắc lát mình cũng lấy thêm một ly."),
	])
	var b3_chicken := _mk_entry("bar_cup_chicken", &"bar_student", &"store", s_unpaid, s_prep, &"noodle_cup", &"chicken", 0, [
		_mk_line("br_3c", "Cậu tai nghe", &"bar_student", "Mì gà nấm thơm dịu ghê, ngồi cạnh ngửi thôi đã thấy đói bụng rồi."),
	])
	var b_eat_fast := _mk_entry("bar_eat_fast", &"bar_student", &"store", s_eaten, s_eaten, &"", &"", 0, [
		_mk_line("br_ef", "Cậu tai nghe", &"bar_student", "Thấy cậu ăn loáng cái đã hết ly mì, tối nay còn chạy hạn bài nộp hả."),
	], &"eat_fast")
	var b_eat_slow := _mk_entry("bar_eat_slow", &"bar_student", &"store", s_eaten, s_eaten, &"", &"", 0, [
		_mk_line("br_es", "Cậu tai nghe", &"bar_student", "Cậu ngồi ăn từ tốn nhìn thư thả hẳn, ngoài đường giờ vắng xe rồi."),
	], &"eat_slow")
	var b4 := _mk_entry("bar_eaten_1", &"bar_student", &"store", s_eaten, s_eaten, &"", &"", 0, [
		_mk_line("br_4a", "Cậu tai nghe", &"bar_student", "Ngoài đường giờ vắng hẳn xe, mình ngồi thêm chút nữa rồi cũng thu đồ về."),
	])
	bar.entries = [b1, b2, b2_life, b3_spicy, b3_chicken, b_eat_fast, b_eat_slow, b4]
	bar.fallback_lines = [
		_mk_line("br_fb_0", "Cậu tai nghe", &"bar_student", "(Cậu ấy gật đầu nhẹ rồi đeo lại tai nghe.)"),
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
