# Mẫu prompt dùng với Claude API trong **Cherry Studio**

> Copy đúng mẫu hợp với việc đang làm và dán vào **Topic mới** trong Cherry Studio (đã nạp `CLAUDE_CANON_BRIEF.md`). Không dán API key hay thông tin bí mật vào đây.

---

## Mẫu 1 — Soi tính khả thi & Lỗ hổng (dán vào Assistant `01 Soi Logic`)

```markdown
## Bối cảnh / Canon liên quan
[Dán đoạn liên quan từ `CLAUDE_CANON_BRIEF.md`. Ghi rõ phần nào là **Đã chốt**, phần nào là **Đang cân nhắc**.]

## Ý tưởng cần soi
[Mô tả ngắn gọn 3–6 dòng ý tưởng Minh & Muse đang bàn.]

## Ràng buộc không được phá
- Minh là nạn nhân bị cuốn vào sự việc, không chủ động điều tra từ đầu.
- Cửa hàng M24 hoàn toàn bình thường; NPC cửa hàng không hé lore ký túc xá / tầng bốn.
- Không biến game thành survival horror, action/combat hoặc jumpscare rẻ.
- Thoại mở đầu & các cảnh dàn dựng liên tục chạy điện ảnh tự động; thoại NPC tự do mới tương tác bằng E và chờ lựa chọn.
- [Bổ sung 1–2 ràng buộc riêng của vấn đề này.]

## Câu hỏi cần phản biện
1. Ý tưởng này có đứng vững về logic nhân-quả, tâm lý nhân vật và trải nghiệm người chơi không?
2. Người chơi khó tính sẽ bắt bẻ ở đúng những chỗ nào?
3. Lỗ hổng nào là **Nghiêm trọng**, chỗ nào chỉ là **Trung bình / Nhỏ**?
4. Có phương án sửa tối thiểu nào (1–2 lựa chọn) để vá mà không phải viết lại lớn?
5. Đánh đổi của từng phương án là gì?
6. Khuyến nghị cuối, 3 chỗ chính câu trả lời của bạn có thể bị bắt bẻ, và tối đa 3 câu hỏi cần Minh/Muse chốt?

## Yêu cầu định dạng
- Dòng 1 bắt buộc: `[Căn cứ: ...]`
- Tiếp theo là **Tóm tắt 3–5 dòng** (kết luận trước).
- Bảng lỗ hổng theo mức nghiêm trọng -> Phương án vá tối thiểu + đánh đổi -> Tự phản biện & câu hỏi chốt.
- KHÔNG khen chung chung. KHÔNG tự viết lại toàn bộ cốt truyện nếu không được yêu cầu.
```

---

## Mẫu 2 — Chạy Hội Đồng 5 Góc Nhìn (dán vào Assistant `02 Hội Đồng Stress-Test`)

```markdown
[Căn cứ: Canon Brief đã dán]

Hãy đưa quyết định / ý tưởng sau qua Hội Đồng 5 Góc Nhìn (mỗi góc nhìn buộc chốt LÀM / BỎ / CÓ ĐIỀU KIỆN và bẻ lại ít nhất 1 góc nhìn khác):

**Quyết định đang cân nhắc**: [Mô tả ngắn 2–5 dòng]
**Điểm tôi đang băn khoăn nhất**: [Ví dụ: nhịp cảnh có bị lộ sớm không / có dư công code không / nhân vật hành xử có gượng không]
```

---

## Mẫu 3 — Lệnh đóng phiên xuất Handoff cho Muse (gõ ở cuối Topic)

```markdown
Xuất bàn giao cho Muse (tối đa 250–500 từ):
1. Điểm đã làm rõ (chưa phải canon)
2. Lỗ hổng đã xác nhận
3. Ngõ cụt đã loại (KHÔNG bàn lại ở phiên sau)
4. Việc cần Minh & Muse chốt tiếp
```
