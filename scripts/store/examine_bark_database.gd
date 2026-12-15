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
						"Bình nước sôi báo đèn xanh ở mức 95 độ.",
						"Khay hứng phía dưới còn hơi nước đọng, cạnh đó có cốc giấy.",
					],
				},
				{
					"min_state": PrologueProgress.NoodleState.PREPARED, "max_state": ate, "visit": 0,
					"lines": [
						"Vòi nước nóng tắt kêu rì nhẹ.",
						"Đã chế xong nước sôi vào ly.",
					],
				},
			]
		&"store_noodles":
			return [
				{
					"min_state": unpaid, "max_state": PrologueProgress.NoodleState.PREPARED, "visit": 0,
					"lines": [
						"Hai tầng mì ly xếp sát mép kệ, nhãn giá ghi 15K và 18K.",
						"Trên khay còn chỗ trống cạnh hai hộp mì bò hầm.",
					],
				},
				{
					"min_state": ate, "max_state": ate, "visit": 0,
					"flavor_filter": &"spicy",
					"lines": ["Vị ớt trên đầu lưỡi vẫn còn âm ấm, hai tầng mì trước mặt vẫn xếp đều."],
				},
				{
					"min_state": ate, "max_state": ate, "visit": 0,
					"flavor_filter": &"chicken",
					"lines": ["Mùi tiêu gà vẫn thoang thoảng quanh cổ áo, kệ mì giờ không có ai đứng gần."],
				},
			]
		&"store_checkout":
			return [
				{
					"min_state": none, "max_state": none, "visit": 0,
					"lines": [
						"Mặt quầy gọn, máy quét mã vạch xoay sẵn ra phía khách.",
						"Màn hình thu ngân sáng xanh, giỏ kẹo cao su xếp ngay mép kính.",
					],
				},
				{
					"min_state": unpaid, "max_state": ate, "visit": 1,
					"lines": ["Máy in nhiệt đã cắt gọn tờ hóa đơn vừa nãy."],
				},
				{
					"min_state": paid, "max_state": ate, "visit": 2,
					"lines": [
						"Tờ hóa đơn ghi mốc 21:48 còn nằm gọn trong túi áo.",
						"Màn hình treo trần vẫn chạy thực đơn đồ ăn khuya.",
					],
				},
			]
		&"store_desk":
			return [
				{
					"min_state": none, "max_state": paid, "visit": 0,
					"lines": [
						"Quyển vở giải tích vẫn mở ở trang dở, cây bút bi nằm chéo trên mép giấy.",
						"Lon nước đen đứng cạnh trang nháp chưa viết xong.",
					],
				},
				{
					"min_state": ate, "max_state": ate, "visit": 0,
					"flavor_filter": &"spicy",
					"lines": ["Vỏ ly mì cay nằm gọn cạnh quyển vở vừa gấp mép."],
				},
				{
					"min_state": ate, "max_state": ate, "visit": 0,
					"flavor_filter": &"chicken",
					"lines": ["Ly mì gà nấm trống đáy để sát chai nước và cuốn vở."],
				},
			]
		&"store_exit":
			return [
				{
					"min_state": none, "max_state": ate, "visit": 0,
					"lines": [
						"Bên ngoài cửa kính lác đác vài ánh đèn xe chạy qua vỉa hè.",
						"Cảm biến cửa tự động chớp xanh mờ mỗi lần có người bước lại gần.",
					],
				},
			]
		&"store_examine_wc":
			return [
				{
					"min_state": none, "max_state": PrologueProgress.NoodleState.PREPARED, "visit": 0,
					"lines": [
						"Biển xanh treo lệch nhẹ trên nắm cửa, tay gạt khóa từ bên ngoài.",
						"Đèn phía trong cửa kính mờ đang tắt.",
					],
				},
				{
					"min_state": ate, "max_state": ate, "visit": 1,
					"lines": ["Tấm biển báo khóa vệ sinh sau 22:00 vẫn treo nguyên trên tay nắm."],
				},
				{
					"min_state": ate, "max_state": ate, "visit": 2,
					"lines": ["Sàn trước cửa nhà vệ sinh khô ráo, cánh cửa khép sát khung."],
				},
			]
		&"store_examine_trash":
			return [
				{
					"min_state": none, "max_state": PrologueProgress.NoodleState.PREPARED, "visit": 0,
					"lines": [
						"Hai ngăn dán nhãn FOOD và TRASH phân tách bằng vách nhựa xám.",
						"Túi nilon đen lót khít miệng thùng, chưa đầy tới nửa ngăn.",
					],
				},
				{
					"min_state": ate, "max_state": ate, "visit": 0,
					"lines": [
						"Trong ngăn FOOD có thêm vài ly mì giấy rỗng mới bỏ vào.",
						"Nắp lật vẫn sạch, bên cạnh dựng cây lau nhà cán nhôm.",
					],
				},
			]
		&"store_examine_bar_npc":
			return [
				{
					"min_state": none, "max_state": PrologueProgress.NoodleState.PREPARED, "visit": 1,
					"lines": ["Cậu bạn đeo tai nghe chụp đầu, hai khuỷu tay tì lên mặt quầy trắng."],
				},
				{
					"min_state": none, "max_state": ate, "visit": 2,
					"lines": [
						"Màn hình điện thoại trước mặt cậu ấy sáng hắt nhẹ lên ống tay áo vàng đất.",
						"Trên quầy bar chỉ có hộp giấy ăn đặt gọn một góc.",
					],
				},
				{
					"min_state": ate, "max_state": ate, "visit": 1,
					"lines": ["Ngoài cậu bạn ở quầy kính, dãy ghế bar không còn ai khác."],
				},
			]
		&"store_examine_snack_shelf":
			return [
				{
					"min_state": none, "max_state": ate, "visit": 1,
					"lines": ["Các gói snack phồng xếp nghiêng theo từng rổ lưới trắng."],
				},
				{
					"min_state": none, "max_state": ate, "visit": 2,
					"lines": ["Tem giá nhỏ kẹp dọc thanh kệ, vài gói kẹo ngậm còn nguyên hộp."],
				},
			]
		&"store_examine_cooler":
			return [
				{
					"min_state": none, "max_state": PrologueProgress.NoodleState.PREPARED, "visit": 1,
					"lines": ["Hơi lạnh phả nhẹ qua khe gioăng cửa kính, hơi nước mờ góc dưới tủ."],
				},
				{
					"min_state": none, "max_state": ate, "visit": 2,
					"lines": ["Trà ô long với nước suối xếp đều mặt trước, đèn tủ hắt ánh xanh nhạt."],
				},
				{
					"min_state": ate, "max_state": ate, "visit": 1,
					"lines": ["Ngăn giữa hở đúng một khoảng trống bằng bề ngang chai trà."],
				},
			]
		&"store_examine_drink_shelf":
			return [
				{
					"min_state": none, "max_state": ate, "visit": 1,
					"lines": ["Lon cà phê sữa với trà đóng chai xếp hai hàng quay nhãn ra ngoài."],
				},
				{
					"min_state": none, "max_state": ate, "visit": 2,
					"lines": ["Hàng nước tăng lực trên tầng cao còn đầy nguyên lốc chưa khui."],
				},
			]
		&"store_examine_freshfood":
			return [
				{
					"min_state": none, "max_state": PrologueProgress.NoodleState.PREPARED, "visit": 0,
					"lines": [
						"Tem vàng giảm giá cuối ngày dán ở mép hộp cơm cuộn và tam giác.",
						"Khay dưới cùng còn hai hộp cơm bò xào bọc màng thực phẩm.",
					],
				},
				{
					"min_state": ate, "max_state": ate, "visit": 0,
					"lines": [
						"Mấy khay cơm nắm vơi gần hết, đèn tủ đồ ăn vẫn hắt sáng lên sàn.",
						"Góc tủ bên phải còn đúng một phần sandwich nguội.",
					],
				},
			]
		&"store_examine_bun_warmer":
			return [
				{
					"min_state": none, "max_state": PrologueProgress.NoodleState.PREPARED, "visit": 0,
					"lines": [
						"Hơi nước đọng từng giọt bên trong cửa kính mờ của tủ hấp bốn tầng.",
						"Tầng giữa còn ba cái bánh bao xá xíu đặt trên giấy lót trắng.",
					],
				},
				{
					"min_state": ate, "max_state": ate, "visit": 0,
					"lines": ["Đèn sợi đốt trong tủ bánh bao hắt quầng vàng dịu lên mặt quầy."],
				},
			]
		&"store_examine_extinguisher":
			return [
				{
					"min_state": none, "max_state": PrologueProgress.NoodleState.PREPARED, "visit": 0,
					"lines": [
						"Bình bột đỏ đặt sát góc tường cửa ra, kim đồng hồ nằm đúng vạch xanh.",
						"Góc nền gạch quanh chân bình sạch bóng.",
					],
				},
				{
					"min_state": ate, "max_state": ate, "visit": 0,
					"lines": ["Tem kiểm định treo trên cổ van ghi tháng gần đây."],
				},
			]
	return []
