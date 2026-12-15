# Hướng dẫn Minh setup Claude API trong **Cherry Studio**

> Tóm tắt: Đã bỏ LobeChat (ép cloud login + agent mặc định bơm token thừa). Cherry Studio chạy 100% cục bộ BYOK trên máy, không tự chèn system prompt ẩn, tách được **3 Assistant** theo đúng vai trò. Minh **tự điền API key của mình trực tiếp trong Cherry Studio** — tuyệt đối không dán key vào prompt, chat hoặc repo.

---

## 5 bước setup trong Cherry Studio

### Bước 1: Cắm Provider & Phân tầng Model (Chống đốt quota)
1. Mở **Cherry Studio** -> **Settings (Cài đặt)** -> **Model Provider**.
2. Chọn đúng loại Provider theo nguồn API mày dùng:
   - Nếu cắm trực tiếp key Anthropic chính hãng -> chọn **Anthropic**.
   - Nếu đi qua API gateway chuẩn OpenAI -> chọn **OpenAI-compatible** (kiểm đúng Base URL `/v1` và thêm thủ công đúng Model ID mà gateway hỗ trợ).
3. Dán API Key của mày vào trực tiếp ô cấu hình của Cherry Studio.
4. Chia tầng Model rõ ràng trong Settings của Cherry Studio:
   - **Default Assistant Model** -> chọn **Sonnet** (dùng hằng ngày: nhanh, logic sắc, tiết kiệm quota).
   - **Quick Model** *(tự đặt tên chat / viết lại query tìm kiếm)* -> chọn **Haiku** (tuyệt đối không để Sonnet/Opus làm việc vặt này).
   - **Opus / Model suy luận cao nhất** -> chỉ giữ trong danh sách để tự tay đổi qua khi chạy **Hội Đồng Stress-Test** ở mốc lớn.

### Bước 2: Tạo 3 Assistant chuyên biệt (từ `CLAUDE_CHERRY_SYSTEM_PROMPTS.md`)
Mở `docs/ai_workflow/CLAUDE_CHERRY_SYSTEM_PROMPTS.md` và tạo đúng 3 Assistant riêng thay vì gộp chung 1 con:
1. **`T4F · 01 Soi Logic & Canon Critic`** -> dán Prompt #1 -> đặt Model mặc định là **Sonnet**.
2. **`T4F · 02 Hội Đồng Stress-Test`** -> dán Prompt #2 -> dùng **Sonnet** (hoặc **Opus** cho nút thắt kịch bản lớn).
3. **`T4F · 03 Hỏi Chặt Ra Spec`** -> dán Prompt #3 -> dùng **Sonnet**.

### Bước 3: Chỉnh thông số tối ưu cho suy luận chặt & tiết kiệm token
Trong phần cấu hình **Model Settings** của cả 3 Assistant:
- **Temperature**: đặt thấp **`0.25 – 0.35`** (buộc Claude bám logic nhân-quả và canon, không bay bổng bịa thêm tình tiết).
- **Max History / Context Messages**:
  - Đặt **`4 – 6`** tin nhắn gần nhất cho `01 Soi Logic` và `02 Hội Đồng` (chủ yếu bàn ngắn gọn trên từng vấn đề, tránh gửi lại cả trăm nghìn token lịch sử mỗi lượt).
  - Đặt **`8 – 12`** tin nhắn cho `03 Grill-to-Spec` để nhớ đủ 2–4 vòng hỏi đáp.
- **Web Search (🌐)**: **TẮT mặc định** khi soi kịch bản/canon *The Fourth Floor* (bật lên vừa tốn 5k–20k token vừa nhét rác web vào ngữ cảnh game). Chỉ bật tạm khi tra cứu thông tin đời thực ngoài game (với Query Model = Haiku).
- **MCP / Plugin**: tắt hết các MCP không liên quan trong 3 Assistant này.
- *Lưu ý kỹ thuật*: Không ép tham số `Extended Thinking` lạ trong custom params nếu gateway không hỗ trợ chuẩn; 3 khung suy luận (`Steelman -> Fault-Line -> Phản đề -> Tự phản biện`, `5 Góc Nhìn`, `Grill-to-Spec`) đã đủ ép Claude đào sâu ngay trên output chuẩn.

### Bước 4: Luật `1 Topic = 1 Vấn đề` & Nạp Canon Brief
1. Mỗi khi bàn một vấn đề mới -> bấm **New Topic** (không dồn nhiều cảnh vào 1 Topic cũ phình context).
2. Đầu Topic mới: dán [CLAUDE_CANON_BRIEF.md](file:///F:/TheFourthFloor/the-fourth-floor-demo/docs/ai_workflow/CLAUDE_CANON_BRIEF.md) (hoặc chỉ dán phần canon liên quan tới cảnh đang bàn) kèm câu:
   > *"Đây là Canon hiện tại. Mục Đang cân nhắc chưa được chốt, không được coi là sự thật."*
   *(Mẹo: nếu Canon Brief sau này dài hàng chục trang, có thể tạo **Knowledge Base cục bộ** trong Cherry Studio rồi gắn vào Assistant — nhưng với file ngắn hiện tại, dán trực tiếp ở tin nhắn đầu giúp Claude đọc đủ 100% ràng buộc không bị sót chunk).*
3. Dán câu hỏi từ [CLAUDE_FEASIBILITY_REVIEW_TEMPLATE.md](file:///F:/TheFourthFloor/the-fourth-floor-demo/docs/ai_workflow/CLAUDE_FEASIBILITY_REVIEW_TEMPLATE.md).

### Bước 5: Đóng phiên bằng Handoff & Đem về cho Muse lọc
1. Xong 1 chủ đề hoặc thấy Topic bắt đầu dài (~8–10 lượt) -> gõ đúng câu:
   > **`Xuất bàn giao cho Muse`**
2. Claude sẽ xuất bản nén **250–500 từ** (có sẵn mục `Ngõ cụt đã loại` để lần sau không bàn lòng vòng lại).
3. Copy bản nén đó gửi cho **Muse** để Muse lọc đúng/sai canon, cập nhật [DECISION_LOG.md](file:///F:/TheFourthFloor/the-fourth-floor-demo/docs/ai_workflow/DECISION_LOG.md), rồi khi mày chốt xong hết thì Muse mới đóng gói cho **Antigravity** code.

---

## Mẹo bẻ lại khi Claude có dấu hiệu trôi
- Thấy thiếu dòng `[Căn cứ: ...]` ở ngay dòng đầu -> nhắc: *"Trả lời lại theo đúng khóa `[Căn cứ: ...]` ở dòng 1, không suy diễn ngoài canon."*
- Thấy cả 5 góc nhìn trong `02 Hội Đồng` đồng loạt khen -> hỏi ngay: *"Đang đồng thuận 5/5 — xuất ngay khối Điểm mù chung và bẻ lại hướng này xem người chơi khó tính chê chỗ nào."*
- Tuyệt đối **không** mở file key hoặc copy API key/token vào chat bất kỳ lúc nào.
