# Hướng dẫn Minh setup và dùng Claude API trong LobeChat

> Tóm tắt nhanh: Antigravity chỉ chuẩn bị sẵn tài liệu & prompt tại đây — Minh **tự dán vào LobeChat**, tuyệt đối **không** gửi hay lưu API key vào repo/chat. Quy trình này chỉ dùng **Claude API trong LobeChat** (không dùng Claude web).

---

## 5 bước làm trong LobeChat

### Bước 1: Tạo Assistant mới cho dự án
1. Mở LobeChat trên máy bạn -> vào mục tạo **Assistant** (Trợ lý mới).
2. Đặt tên dễ nhận: `The Fourth Floor · Soi Logic (Canon Critic)`.
3. Chọn Provider là **Anthropic (Claude API)** bằng API key bạn đã tự cấu hình sẵn trong Settings của LobeChat.
   - *Lưu ý*: Không dùng lịch sử chat rời rạc ngoài LobeChat hay Claude web để tránh trôi canon.

### Bước 2: Dán System Prompt
1. Mở file `docs/ai_workflow/CLAUDE_LOBECHAT_SYSTEM_PROMPT.md`.
2. Copy toàn bộ phần nằm trong khung code (từ dòng `Bạn là Cố vấn phản biện logic...` đến hết mục `Giới hạn an toàn`).
3. Dán vào ô **System Role / System Prompt** của Assistant vừa tạo.

### Bước 3: Chỉnh thông số Model phù hợp để soi logic
- **Temperature**: đặt thấp khoảng `0.25 – 0.35` (để Claude phân tích logic chặt, ít bịa thêm lore hoặc văn hoa).
- **History / Context Limit**: bật giới hạn lịch sử vừa đủ gọn (tránh nhồi phiên chat quá dài làm loạn canon cũ vs mới). Khi chuyển sang cảnh/vấn đề mới, mở **Topic mới** trong cùng Assistant.

### Bước 4: Nạp `CLAUDE_CANON_BRIEF.md` vào đầu phiên hỏi
1. Khi bắt đầu một phiên soi ý tưởng lớn (mở Topic mới), mở file `docs/ai_workflow/CLAUDE_CANON_BRIEF.md`.
2. Copy dán vào tin nhắn đầu tiên (hoặc đính kèm làm file ngữ cảnh cho Assistant nếu cấu hình LobeChat của bạn hỗ trợ Knowledge/Context), kèm dòng chốt:
   > *"Đây là Canon Brief hiện tại. Phần Đang cân nhắc chưa được chốt, không được coi là sự thật."*
3. Nếu vừa cập nhật canon mới sau khi duyệt với Muse, nhớ cập nhật lại đoạn dán mới thay cho Topic cũ.

### Bước 5: Hỏi bằng template & Đưa kết quả về cho Muse lọc
1. Mở `docs/ai_workflow/CLAUDE_FEASIBILITY_REVIEW_TEMPLATE.md`, điền đoạn **Ý tưởng cần soi** và gửi cho Claude.
2. Đọc phần **Tóm tắt 3–5 dòng** và **Bảng lỗ hổng** Claude trả về.
3. Copy câu trả lời của Claude gửi lại cho **Muse** để Muse:
   - Lọc cái hợp lý / bác cái suy diễn quá tay.
   - Cập nhật mục **Đã chốt / Đang cân nhắc / Bị bác** trong `DECISION_LOG.md`.
   - Khi Minh chốt xong hết, Muse mới đóng gói thành gói đặc tả cho Antigravity code.

---

## Nhắc nhanh để không trôi dự án
- Khi Claude đề xuất một ý tưởng nghe rất hay -> **chưa dùng ngay**, đưa về cho Muse đối chiếu canon trước.
- Không copy đoạn code dài hoặc bí mật/key/token cá nhân vào prompt hỏi kịch bản.
- Thấy Claude bắt đầu khen chung chung hoặc tự viết truyện dài dòng -> nhắc đúng 1 câu: *"Bám đúng System Prompt: trả lời 5 dòng tóm tắt trước, chỉ bẻ lỗ hổng và sửa tối thiểu, không viết lại kịch bản."*
