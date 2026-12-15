class_name ExamineBarkDatabase
extends RefCounted
## Structured data-driven inspect entries supporting state & visit progression + world effects.


static func query_entry(
		interaction_id: StringName,
		noodle_state: int,
		visit_count: int,
		flavor: StringName
) -> Dictionary:
	var table: Array[Dictionary] = _get_entries_for_id(interaction_id)
	if table.is_empty():
		return {}
	var best: Dictionary = {}
	var best_score: int = -1
	for entry: Dictionary in table:
		var min_s: int = int(entry.get("min_state", 0))
		var max_s: int = int(entry.get("max_state", 99))
		if noodle_state < min_s or noodle_state > max_s:
			continue
		var req_visit: int = int(entry.get("visit", 0)) # 0 = any, 1 = first, 2 = repeat (>=2)
		if req_visit == 1 and visit_count > 1:
			continue
		if req_visit >= 2 and visit_count < 2:
			continue
		var flv: StringName = entry.get("flavor_filter", &"")
		if not flv.is_empty() and flv != flavor:
			continue
		var score: int = 0
		if min_s > 0 or max_s < 99:
			score += 4
		if req_visit > 0:
			score += 2
		if not flv.is_empty():
			score += 1
		if score >= best_score:
			best_score = score
			best = entry
	return best


static func _get_entries_for_id(interaction_id: StringName) -> Array[Dictionary]:
	var ate: int = PrologueProgress.NoodleState.EATEN
	var paid: int = PrologueProgress.NoodleState.PAID
	var unpaid: int = PrologueProgress.NoodleState.UNPAID
	var none: int = PrologueProgress.NoodleState.NONE

	match interaction_id:
		&"store_hot_water":
			return [
				{
					"min_state": none, "max_state": unpaid, "visit": 0,
					"lines": [
						"Máy nước nóng còn âm ấm... lấy ly mì tính tiền trước rồi hẵng trụng.",
						"Vòi nước sôi nóng phết, bấm nhầm khi chưa có ly là bỏng tay như chơi.",
					],
				},
				{
					"min_state": PrologueProgress.NoodleState.PREPARED, "max_state": ate, "visit": 0,
					"lines": [
						"Nước sôi xong máy vẫn kêu rì rì đều đều.",
						"Đủ nước nóng rồi, không cần trụng thêm nữa đâu.",
					],
				},
			]
		&"store_noodles":
			return [
				{
					"min_state": unpaid, "max_state": PrologueProgress.NoodleState.PREPARED, "visit": 0,
					"lines": [
						"Cầm một ly là đủ ấm bụng rồi, lấy thêm ăn sao hết.",
						"Kệ mì này toàn mấy vị quen, đêm nào cày bài cũng ghé ngó.",
					],
				},
				{
					"min_state": ate, "max_state": ate, "visit": 0,
					"flavor_filter": &"spicy",
					"lines": ["Vẫn còn hơi cay đầu lưỡi từ ly hải sản vừa nãy, không ăn nổi nữa."],
				},
				{
					"min_state": ate, "max_state": ate, "visit": 0,
					"flavor_filter": &"chicken",
					"lines": ["Ly gà nấm vừa rồi ấm bụng thật, nhìn thêm ly nữa lại ngán."],
				},
			]
		&"store_checkout":
			return [
				{
					"min_state": none, "max_state": none, "visit": 0,
					"lines": [
						"Chưa cầm gì mà ra quầy đứng... ngại chết.",
						"Chị thu ngân nhìn màn hình suốt, giờ khuya cũng vắng khách dần.",
					],
				},
				{
					"min_state": unpaid, "max_state": ate, "visit": 1,
					"lines": ["Thanh toán xong xuôi rồi, không cần phiền chị ấy nữa."],
				},
				{
					"min_state": paid, "max_state": ate, "visit": 2,
					"world_effect": &"receipt_2217",
					"lines": [
						"Trên tờ hóa đơn mới in lúc nãy ghi giờ... 22:17?",
						"Bảng giá vẫn sáng trưng, chỉ có ngoài cửa vắng hẳn.",
					],
				},
			]
		&"store_desk":
			return [
				{
					"min_state": none, "max_state": paid, "visit": 0,
					"lines": [
						"Bụng cồn cào quá, làm ly mì lót dạ đã rồi tính tiếp.",
						"Còn nước mát trên bàn... ăn nhanh còn về.",
					],
				},
				{
					"min_state": ate, "max_state": ate, "visit": 0,
					"flavor_filter": &"spicy",
					"lines": ["Ly mì cay hải sản ăn sạch bách rồi, thu dọn đồ về ký túc xá thôi."],
				},
				{
					"min_state": ate, "max_state": ate, "visit": 0,
					"flavor_filter": &"chicken",
					"lines": ["Ly mì gà nấm hết nhẵn rồi, thu dọn đồ về ký túc xá thôi."],
				},
			]
		&"store_exit":
			return [
				{
					"min_state": none, "max_state": ate, "visit": 0,
					"lines": [
						"Ngoài trời khuya lạnh rồi... ăn no đã rồi hẵng bước ra.",
						"Cửa kính phản chiếu ánh đèn trong tiệm... hình như chậm lại một nhịp?",
					],
				},
			]
		&"store_examine_wc":
			return [
				{
					"min_state": none, "max_state": PrologueProgress.NoodleState.PREPARED, "visit": 0,
					"lines": [
						"Cửa nhà vệ sinh khoá hờ, bên trong đèn tắt tối om.",
						"Chưa cần đi, lát về ký túc xá hẵng hay.",
					],
				},
				{
					"min_state": ate, "max_state": ate, "visit": 1,
					"world_effect": &"wc_drip",
					"lines": ["Bên trong có tiếng nước nhỏ giọt đều đều... mà cửa vẫn khóa cứng."],
				},
				{
					"min_state": ate, "max_state": ate, "visit": 2,
					"world_effect": &"wc_drip",
					"lines": ["Nước rỉ ra thành vũng nhỏ dưới khe cửa tối om... tự nhiên thấy rờn rợn."],
				},
			]
		&"store_examine_trash":
			return [
				{
					"min_state": none, "max_state": PrologueProgress.NoodleState.PREPARED, "visit": 0,
					"lines": [
						"Thùng phân loại thức ăn thừa và rác nhựa gọn gàng phết.",
						"Mấy cửa hàng tiện lợi ban đêm sạch sẽ thật.",
					],
				},
				{
					"min_state": ate, "max_state": ate, "visit": 0,
					"lines": [
						"Mấy vệt nước sốt vẫn còn đọng dưới miệng thùng phân loại.",
						"Trong thùng toàn ly mì rỗng của ca tối.",
					],
				},
			]
		&"store_examine_bar_npc":
			return [
				{
					"min_state": none, "max_state": PrologueProgress.NoodleState.PREPARED, "visit": 1,
					"lines": ["Cậu bạn kia đeo tai nghe cắm mặt vào điện thoại nãy giờ chẳng nhúc nhích."],
				},
				{
					"min_state": none, "max_state": ate, "visit": 2,
					"world_effect": &"freeze_bar_npc",
					"lines": [
						"Đứng nhìn gần mới để ý... ngón tay cậu ta dừng hẳn trên màn hình rồi.",
						"Cả tiệm còn đúng cậu này với mình thức khuya.",
					],
				},
				{
					"min_state": ate, "max_state": ate, "visit": 1,
					"world_effect": &"freeze_bar_npc",
					"lines": ["Ngồi bất động từ lúc mình ăn tới giờ... màn hình điện thoại cũng tối thui."],
				},
			]
		&"store_examine_snack_shelf":
			return [
				{
					"min_state": none, "max_state": ate, "visit": 1,
					"lines": ["Snack khoai tây, kẹo dẻo, sô-cô-la... giá hơi chát so với ví sinh viên."],
				},
				{
					"min_state": none, "max_state": ate, "visit": 2,
					"lines": ["Mấy gói snack hàng trên cùng xếp ngược mặt nhãn vào trong..."],
				},
			]
		&"store_examine_cooler":
			return [
				{
					"min_state": none, "max_state": PrologueProgress.NoodleState.PREPARED, "visit": 1,
					"lines": ["Tủ lạnh kêu ù ù mát rượi... chị kia đứng chọn nước lâu ghê."],
				},
				{
					"min_state": none, "max_state": ate, "visit": 2,
					"world_effect": &"cooler_rotate_can",
					"lines": ["Khoan... hình như có một lon nước tự xoay mặt nhãn quay ngược vào trong?"],
				},
				{
					"min_state": ate, "max_state": ate, "visit": 1,
					"world_effect": &"cooler_rotate_can",
					"lines": ["Tủ nước sáng trưng giữa tiệm vắng... một lon ở ngăn giữa quay nhãn vào trong."],
				},
			]
		&"store_examine_drink_shelf":
			return [
				{
					"min_state": none, "max_state": ate, "visit": 1,
					"lines": ["Cà phê lon, trà đóng chai xếp thẳng tắp... uống giờ này chắc thức trắng tới sáng."],
				},
				{
					"min_state": none, "max_state": ate, "visit": 2,
					"lines": ["Ngày mai còn tiết sớm, tuyệt đối không đụng vào cà phê."],
				},
			]
		&"store_examine_freshfood":
			return [
				{
					"min_state": none, "max_state": PrologueProgress.NoodleState.PREPARED, "visit": 0,
					"lines": [
						"Tủ cơm nắm, kimbap... anh kia đang ngó mấy hộp cơm cuộn.",
						"Giờ này đồ ăn nóng chắc cũng hết phân nửa rồi.",
					],
				},
				{
					"min_state": ate, "max_state": ate, "visit": 0,
					"lines": [
						"Mấy khay cơm nắm trống gần hết, chỉ còn lác đác vài hộp cuối ngày.",
						"Mặt kính tủ mát lạnh ngắt, chẳng còn hơi ấm.",
					],
				},
			]
		&"store_examine_bun_warmer":
			return [
				{
					"min_state": none, "max_state": PrologueProgress.NoodleState.PREPARED, "visit": 0,
					"lines": [
						"Tủ hấp bánh bao hơi nước mờ cả mặt kính... nhìn thèm mà thôi ăn mì rồi.",
						"Bên trong còn mấy cái bánh bao nhân thịt ấm sực.",
					],
				},
				{
					"min_state": ate, "max_state": ate, "visit": 0,
					"world_effect": &"bun_warmer_dim",
					"lines": ["Đèn tủ bánh bao tắt rồi... mấy cái bánh bên trong xẹp hẳn xuống."],
				},
			]
		&"store_examine_extinguisher":
			return [
				{
					"min_state": none, "max_state": PrologueProgress.NoodleState.PREPARED, "visit": 0,
					"lines": [
						"Bình chữa cháy đặt ngay lối thoát hiểm, kim đồng hồ vẫn ở vạch xanh.",
						"Hi vọng tối nay về ký túc xá yên bình, không có chuyện gì...",
					],
				},
				{
					"min_state": ate, "max_state": ate, "visit": 0,
					"world_effect": &"extinguisher_red",
					"lines": ["Kim đồng hồ áp suất tụt xuống vạch đỏ rồi... nãy rõ ràng vẫn xanh mà."],
				},
			]
	return []
