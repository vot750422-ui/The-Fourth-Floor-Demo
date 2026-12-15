# DECISION LOG — THE FOURTH FLOOR

> Quy ước: Chỉ mục trong **Đã chốt** mới là canon/đặc tả được phép đưa vào game. Mục **Đang cân nhắc** tuyệt đối không được mặc định là thật khi phân tích hoặc viết code.

---

## 1. Đã chốt (Canon & Thiết kế)

| Ngày | Hạng mục | Nội dung đã chốt | Nguồn |
|---|---|---|---|
| 2026-12-15 | **Thể loại & Tông game** | Kinh dị tâm lý narrative adventure / walking simulator 2D pixel art; slice-of-life đời thường Việt Nam chuyển sang liminal space. Không survival horror, không action/combat, không jumpscare rẻ. | Canon gốc + `KNOWLEDGE_MATRIX_PROLOGUE.md` |
| 2026-12-15 | **Vai trò Minh ở Prologue** | Minh là nạn nhân/sinh viên bình thường bị cuốn vào sự việc, không chủ động điều tra tầng bốn từ đầu. | Canon gốc + `04_YEU_CAU_ANTIGRAVITY_SETUP_CLAUDE.md` |
| 2026-12-15 | **Rào lore cửa hàng M24** | Phân cảnh M24 (`21:34 → 22:17`) giữ nhịp đời thường; 4 NPC cửa hàng không hé lore KTX hay tầng 4. Thông tin rải dần từ đường về & cổng/sảnh KTX. | `KNOWLEDGE_MATRIX_PROLOGUE.md` |
| 2026-12-15 | **Di chuyển & Camera v3** | Giữ tốc độ đi bộ ổn định `120 px/s` gọn tay (bỏ đi chậm tăng tốc `96→126` & look-ahead camera lag của v4); giữ hoạt ảnh 4 hướng + balo/cầm ly Đợt B. | Minh chơi thử & chốt 15/12/2026 |
| 2026-12-15 | **Âm thanh cửa hàng Sound V5** | Dùng 9 bộ SFX foley thực tế (bút chì, bụng réo, kéo ghế, 1 tiếng quét mã vạch, mở nắp ly trễ `0.42s` + loop rót nước, 5 miếng húp mì không lặp, khóa kéo balo, chuông cửa `door_chime` tự duck nhạc loa). | Minh duyệt gói Sound V5 |
| 2026-12-15 | **NPC POV 3 cự ly** | 2 khách mua tủ nước giữ nguyên mẫu 3/4 Orig và vẽ lại riêng bản đứng xa #1/#2 dưới ánh đèn trần trung tính, rời đi theo nhịp ăn mì #1/#2/#3. | Minh duyệt `goi_ve_lai_npc_orig (1).zip` |
| 2026-12-16 | **Mở đầu màn hình đen & 7 dòng lời dẫn** | Mở đầu màn hình đen chạy đúng 7 dòng lời dẫn nguyên văn (`Hồi mười tuổi...` -> `Chúng chỉ chờ đến ngày bạn quay lại.`), có khoảng lặng rõ trước `"Có những tiếng gọi không biến mất."`, sau dòng cuối đen thêm nhịp -> nghe tiếng bút rất nhỏ -> fade sáng vào POV bàn học -> bút dừng -> thoại Minh (`....` / `Sai nữa rồi.` / `Rốt cuộc mình đang thiếu chỗ nào?` -> bụng réo + `Đói rồi. Làm ly mì đã.`). Bỏ câu `...lại sai ở đoạn này.` và `Nốt tối nay thôi.`. | Minh & Muse chốt trong gói v6 |
| 2026-12-16 | **3 chế độ thoại** | Tách rõ: (1) Thoại điện ảnh tự chạy (mở đầu, viết bài, ăn mì, thu dọn, đường về, thang máy, gặp Lan) — không bấm E qua từng câu, có hold pause theo dấu câu và pause đồng hồ khi tạm dừng/mất focus; (2) Thoại tương tác (khám phá tự do, NPC, kiểm đồ, lựa chọn chờ người chơi); (3) Thoại môi trường tự hiện tự tắt. | Minh & Muse chốt trong gói v6 |
| 2026-12-16 | **Typewriter mặc định & Blip hơi thở** | Hoạt ảnh chữ chạy là **mặc định bắt buộc**, bỏ setting tắt typewriter (chỉ giữ tốc độ thoại & âm lượng âm chữ). Dùng duy nhất `sfx_text_blip_breath.wav` (~136Hz trầm hơi thở) phát theo cụm 2 ký tự không phải khoảng trắng, lệch pitch ±3%, không đưa file demo vào build. | Minh & Muse chốt trong gói v6 |
| 2026-12-16 | **Quy trình 4 bên** | Minh (đạo diễn/chốt cuối) — Muse (đồng bàn/giữ canon/lọc/kiểm chứng) — Claude API trong **Cherry Studio local BYOK** (cố vấn phản biện 3 Assistant: Soi Logic, Hội Đồng 5 Góc Nhìn, Grill-to-Spec; phân tầng Sonnet/Haiku/Opus; tắt Web Search khi soi canon; Handoff 250–500 từ) — Antigravity (code/test/báo cáo). | `WORKFLOW_MUSE_CLAUDE_ANTIGRAVITY.md` & `CLAUDE_SETUP_GUIDE_FOR_MINH.md` |

---

## 2. Đang cân nhắc (Chưa chốt — Không coi là Canon)

| Ngày | Chủ đề | Ghi chú trạng thái | Cần ai chốt |
|---|---|---|---|
| 2026-12-16 | **Mức che giấu cái chết của Lan / lời nói dối của bố** | Đang thảo luận cho các chương sau; chưa chốt mức độ tiết lộ hay động cơ cụ thể. | Minh + Muse (có thể nhờ Claude API soi lỗ hổng logic) |
| 2026-12-16 | **Các đề xuất cũ từ Claude trước v6** | Mọi gợi ý nội dung/twist/cơ chế từ các phiên trước chưa có chữ ký chốt của Minh đều giữ ở trạng thái nháp. | Minh + Muse |
| 2026-12-16 | **Cảnh sau cửa hàng (02 · Đường về phòng, 03 · Cổng & Sảnh KTX, 04 · Tầng bốn)** | Hiện mới có khung mạch thông tin tổng quát trong `KNOWLEDGE_MATRIX_PROLOGUE.md`; kịch bản chi tiết & thoại từng cảnh chưa chốt để code. | Minh + Muse |

---

## 3. Bị bác (Rejected)

| Ngày | Hạng mục bị bác | Lý do | Nguồn |
|---|---|---|---|
| 2026-12-15 | **Hé lore tầng 4 / thang máy / dị thường ngay trong M24** | Phá vỡ nhịp chuyển từ đời thường sang liminal; làm cửa hàng mất tự nhiên. | `KNOWLEDGE_MATRIX_PROLOGUE.md` |
| 2026-12-15 | **Di chuyển tăng tốc ì (`96→126 px/s`) + camera trễ look-ahead** | Cảm giác điều khiển nặng và thiếu gọn so với bản v3. | Minh chơi thử 15/12/2026 |
| 2026-12-16 | **Thoại mở đầu / dàn dựng bắt người chơi bấm E từng câu** | Bấm E liên tục làm gãy nhịp điện ảnh và cảm xúc cảnh. | Gói v6 (`02_MO_DAU_VA_THOAI_DIEN_ANH.md`) |
| 2026-12-16 | **Câu v4 `...lại sai ở đoạn này.` trước `Sai nữa rồi.`** | Lặp ý than sai bài hai lần liên tiếp. | Gói v6 (`02_MO_DAU_VA_THOAI_DIEN_ANH.md`) |
| 2026-12-16 | **Nút Tắt typewriter & Blip tổng hợp 8-bit 390Hz/560Hz** | Typewriter là mặc định bắt buộc; âm 8-bit chói và lạc tông trầm ám ảnh. | Gói v6 (`03_TYPEWRITER_SOUND_HOI_THO.md`) |
| 2026-12-16 | **Đưa `text_blip_hoi_tho_demo_mo_dau.wav` vào build game** | File này chỉ dùng nghe tham chiếu nhịp mở đầu, không đóng gói vào game. | Gói v6 (`00_DOC_TRUOC_TIEN.md`, `03_TYPEWRITER_SOUND_HOI_THO.md`) |
| 2026-12-16 | **Dùng Claude web hoặc cho Claude gửi yêu cầu thẳng Antigravity** | Gây trôi canon và sai luồng kiểm soát quyết định. | `WORKFLOW_MUSE_CLAUDE_ANTIGRAVITY.md` |
| 2026-12-16 | **Dùng LobeChat cho Claude API** | Ép cloud login/credits và agent mặc định bơm hàng chục nghìn token ẩn mỗi lượt; đã chuyển sang Cherry Studio desktop BYOK. | Minh chốt chuyển 16/12/2026 |
