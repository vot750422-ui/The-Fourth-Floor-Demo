# Quy trình làm việc Minh — Muse — Claude — Antigravity

> Áp dụng cho dự án **The Fourth Floor** (repo hiện tại: `the-fourth-floor-demo` — Prologue Demo cửa hàng tiện lợi M24 và các chương tiếp theo).

---

## 1. Phân vai đã chốt (16/12/2026)

| Vai trò | Trách nhiệm chính | Giới hạn cứng |
|---|---|---|
| **Minh** | **Đạo diễn & Người quyết định cuối.** | Ý tưởng nào Minh không chốt thì **không** được đưa vào game hoặc coi là canon. |
| **Muse** | Cùng Minh bàn và chốt ý tưởng; giữ canon; lọc phản hồi từ Claude; đóng gói đặc tả cho Antigravity; kiểm chứng độc lập kết quả. | Không tự bỏ qua bước kiểm chứng; không gửi đặc tả mơ hồ chưa chốt. |
| **Claude API (Cherry Studio)** | Cố vấn phản biện logic, hội đồng 5 góc nhìn, hỏi chặt ra spec nháp ở các mốc lớn. Chạy local **BYOK trong Cherry Studio** (tách 3 Assistant riêng). | **Không dùng Claude web.** Không dùng LobeChat. Không phải đạo diễn; không có quyền chốt canon; không tự thêm lore/NPC/ending/cơ chế; không gửi yêu cầu thẳng cho Antigravity. |
| **Antigravity** | Triển khai code, art, sound, test tự động theo đúng gói đã chốt; báo cáo kèm bằng chứng lệnh/ảnh/log. | Không tự thêm lore/NPC/cơ chế ngoài đặc tả; làm trên branch riêng, không sửa trực tiếp `main`, không tự push khi Minh chưa yêu cầu. |

---

## 2. Luồng 9 bước chuẩn

1. **Minh + Muse bàn ý tưởng**: thảo luận hướng đi, cảm xúc cảnh, nhịp kể.
2. **Muse chốt nháp ngắn**: tách rõ 3 mục **Đã chốt / Đang cân nhắc / Bị bác**.
3. **Minh đưa sang Claude API trong Cherry Studio** *(chỉ ở mốc lớn, chỗ nghi hổng logic, hoặc cần grill ra spec — mở đúng 1 Topic mới = 1 vấn đề)*:
   - Nạp [CLAUDE_CANON_BRIEF.md](file:///F:/TheFourthFloor/the-fourth-floor-demo/docs/ai_workflow/CLAUDE_CANON_BRIEF.md).
   - Chọn đúng Assistant trong 3 mẫu (`01 Soi Logic` / `02 Hội Đồng Stress-Test` / `03 Grill-to-Spec`) từ [CLAUDE_CHERRY_SYSTEM_PROMPTS.md](file:///F:/TheFourthFloor/the-fourth-floor-demo/docs/ai_workflow/CLAUDE_CHERRY_SYSTEM_PROMPTS.md).
   - Xong phiên -> gõ `"Xuất bàn giao cho Muse"` lấy bản nén `250–500 từ` kèm danh sách `Ngõ cụt đã loại`.
4. **Muse lọc phản hồi của Claude**: giữ điểm hữu ích, loại bỏ phần suy diễn vượt canon hoặc xung đột tông game.
5. **Minh chốt lần cuối**.
6. **Muse đóng gói đặc tả**: tổng hợp thành gói nâng cấp rõ ràng (tài liệu + checklist + asset đính kèm nếu có) cho Antigravity.
7. **Antigravity triển khai trên branch riêng**:
   - Nền repo hiện tại: `main` ở baseline demo (`2988017`); các nhánh nâng cấp dùng prefix `antigravity/nang-cap-*`.
   - Kiểm tra `git status`, branch và commit trước khi sửa.
   - Commit riêng từng giai đoạn; chạy test tự động + import Godot sạch; tổng hợp báo cáo ngắn ở đầu.
8. **Muse kiểm chứng độc lập**: đối chiếu báo cáo & checklist nghiệm thu.
9. **Minh chơi thử bằng mắt / tai / tay cầm** rồi mới quyết định gộp nhánh.

---

## 3. Bộ tài liệu chuẩn trong `docs/ai_workflow/`

- `WORKFLOW_MUSE_CLAUDE_ANTIGRAVITY.md` — quy trình 4 bên & luồng 9 bước.
- `DECISION_LOG.md` — nhật ký `Đã chốt / Đang cân nhắc / Bị bác`.
- `CLAUDE_CHERRY_SYSTEM_PROMPTS.md` — bộ 3 System Prompt cho Cherry Studio (`Soi Logic`, `Hội Đồng 5 Góc Nhìn`, `Grill-to-Spec`).
- `CLAUDE_CANON_BRIEF.md` — bản Canon Brief ngắn gọn dán đầu Topic mới.
- `CLAUDE_FEASIBILITY_REVIEW_TEMPLATE.md` — mẫu prompt hỏi soi tính khả thi, chạy stress-test và xuất bàn giao.
- `CLAUDE_SETUP_GUIDE_FOR_MINH.md` — hướng dẫn 5 bước cài Cherry Studio, phân tầng model và chống đốt token.

---

## 4. Nguyên tắc chống lệch hướng

- **Một kênh lệnh duy nhất vào code**: Claude chỉ xuất phản biện/bàn giao lại cho Minh & Muse, tuyệt đối **không** gửi prompt/yêu cầu thẳng từ Claude sang Antigravity.
- **1 Topic = 1 Vấn đề**: giữ lịch sử Cherry Studio gọn (`4–6` lượt hoặc `8–12` cho grill), hết việc thì xuất Handoff `250–500 từ` rồi mở Topic mới.
- **Không biến đề xuất thành canon**: mọi gợi ý hay của Claude chỉ ở trạng thái **Đang cân nhắc** trong `DECISION_LOG.md` cho tới khi Minh và Muse chốt.
- **Không khẳng định khi chưa có bằng chứng**: chưa chạy test / chưa mở scene kiểm tra thì ghi rõ là chưa kiểm chứng.
- **Bảo mật tuyệt đối**: không hỏi, không nhận, không ghi API key, mật khẩu, token hoặc đường dẫn riêng tư vào repo, prompt hay báo cáo.
