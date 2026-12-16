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
					"id": "examine_hot_water_pre",
					"min_state": none, "max_state": unpaid, "visit": 0,
					"lines": [
						"Đèn xanh rồi. Nước nóng sẵn.",
						"Khay còn đọng nước.",
					],
				},
				{
					"id": "examine_hot_water_post",
					"min_state": PrologueProgress.NoodleState.PREPARED, "max_state": ate, "visit": 0,
					"lines": [
						"Vòi vừa tắt mà còn kêu rì.",
						"Ly mì trụng xong rồi.",
					],
				},
			]
		&"store_noodles":
			return [
				{
					"id": "examine_noodles_mid",
					"min_state": unpaid, "max_state": PrologueProgress.NoodleState.PREPARED, "visit": 0,
					"lines": [
						"Mì Cay Hải Sản 18.000đ, Mì Gà Nấm Thanh 15.000đ.",
						"Chắc vừa có người lấy một ly.",
					],
				},
				{
					"id": "examine_noodles_ate_spicy",
					"min_state": ate, "max_state": ate, "visit": 0,
					"flavor_filter": &"spicy",
					"lines": ["Miệng vẫn còn cay."],
				},
				{
					"id": "examine_noodles_ate_chicken",
					"min_state": ate, "max_state": ate, "visit": 0,
					"flavor_filter": &"chicken",
					"lines": ["Ăn xong rồi mà mùi mì vẫn còn."],
				},
			]
		&"store_checkout":
			return [
				{
					"id": "examine_checkout_none",
					"min_state": none, "max_state": none, "visit": 0,
					"lines": [
						"Máy quét im rồi.",
						"Màn hình xanh quá.",
					],
				},
				{
					"id": "examine_checkout_v1",
					"min_state": unpaid, "max_state": ate, "visit": 1,
					"lines": ["Hóa đơn vẫn còn đây."],
				},
				{
					"id": "examine_checkout_v2",
					"min_state": paid, "max_state": ate, "visit": 2,
					"lines": ["Hóa đơn vẫn ở trong túi."],
				},
			]
		&"store_desk":
			return [
				{
					"id": "examine_desk_pre",
					"min_state": none, "max_state": paid, "visit": 0,
					"lines": [
						"Bài còn mở đúng chỗ mình đang làm.",
						"Lon nước để đây từ nãy.",
					],
				},
				{
					"id": "examine_desk_ate_spicy",
					"min_state": ate, "max_state": ate, "visit": 0,
					"flavor_filter": &"spicy",
					"lines": ["Ly mì hết rồi. Vở cũng cất rồi."],
				},
				{
					"id": "examine_desk_ate_chicken",
					"min_state": ate, "max_state": ate, "visit": 0,
					"flavor_filter": &"chicken",
					"lines": ["Ly mì hết sạch rồi."],
				},
			]
		&"store_exit":
			return [
				{
					"id": "examine_exit",
					"min_state": none, "max_state": ate, "visit": 0,
					"lines": [
						"Ngoài kia vẫn có xe chạy.",
						"Đèn cảm biến vừa sáng.",
					],
				},
			]
		&"store_examine_wc":
			return [
				{
					"id": "examine_wc_pre",
					"min_state": none, "max_state": PrologueProgress.NoodleState.PREPARED, "visit": 0,
					"lines": [
						"Mình không muốn đi vệ sinh.",
						"Trong đó tối om.",
					],
				},
				{
					"id": "examine_wc_ate_v1",
					"min_state": ate, "max_state": ate, "visit": 1,
					"lines": ["Vẫn khóa sau 22 giờ."],
				},
				{
					"id": "examine_wc_ate_v2",
					"min_state": ate, "max_state": ate, "visit": 2,
					"lines": ["Không nghe tiếng động bên trong."],
				},
			]
		&"store_examine_trash":
			return [
				{
					"id": "examine_trash_pre",
					"min_state": none, "max_state": PrologueProgress.NoodleState.PREPARED, "visit": 0,
					"lines": [
						"Thùng chia hai ngăn. Mình bỏ ly mì vào ngăn nào nhỉ?",
						"Túi rác còn chưa đầy.",
					],
				},
				{
					"id": "examine_trash_ate",
					"min_state": ate, "max_state": ate, "visit": 0,
					"lines": ["Có mấy ly mì giấy người ta vừa bỏ vào."],
				},
			]
		&"store_examine_snack_shelf":
			return [
				{
					"id": "examine_snack",
					"min_state": none, "max_state": ate, "visit": 0,
					"lines": ["Mình không cần nước tăng lực."],
				},
			]
		&"store_examine_cooler":
			return [
				{
					"id": "examine_cooler_pre_v1",
					"min_state": none, "max_state": PrologueProgress.NoodleState.PREPARED, "visit": 1,
					"lines": ["Kính tủ lạnh đọng hơi nước."],
				},
				{
					"id": "examine_cooler_v2",
					"min_state": none, "max_state": ate, "visit": 2,
					"lines": ["Nước suối với trà ô long vẫn còn đầy."],
				},
				{
					"id": "examine_cooler_ate_v1",
					"min_state": ate, "max_state": ate, "visit": 1,
					"lines": ["Có người vừa lấy một chai trà."],
				},
			]
		&"store_examine_drink_shelf":
			return [
				{
					"id": "examine_drink",
					"min_state": none, "max_state": ate, "visit": 0,
					"lines": ["Ở đây có đủ loại cơm hộp và kimbap. Có cả snack nữa."],
				},
			]
		&"store_examine_freshfood":
			return [
				{
					"id": "examine_freshfood_pre",
					"min_state": none, "max_state": PrologueProgress.NoodleState.PREPARED, "visit": 0,
					"lines": ["Cơm cuộn có tem giảm giá rồi."],
				},
				{
					"id": "examine_freshfood_ate",
					"min_state": ate, "max_state": ate, "visit": 0,
					"lines": ["Cơm nắm vơi gần hết rồi."],
				},
			]
		&"store_examine_bun_warmer":
			return [
				{
					"id": "examine_bun_warmer",
					"min_state": none, "max_state": PrologueProgress.NoodleState.PREPARED, "visit": 0,
					"lines": [
						"Kính tủ hấp mờ hết rồi.",
						"Bánh bao còn nóng.",
					],
				},
			]
		&"store_examine_extinguisher":
			return [
				{
					"id": "examine_extinguisher_pre",
					"min_state": none, "max_state": PrologueProgress.NoodleState.PREPARED, "visit": 0,
					"lines": ["Kim vẫn ở vạch xanh."],
				},
				{
					"id": "examine_extinguisher_ate",
					"min_state": ate, "max_state": ate, "visit": 0,
					"lines": ["Bình này còn tem kiểm định."],
				},
			]
	return []
