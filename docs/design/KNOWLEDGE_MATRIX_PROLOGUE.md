# MA TRẬN TRI THỨC PROLOGUE ("AI BIẾT GÌ LÚC NÀO")

Tài liệu kiểm soát mạch thông tin nhằm **chặn tuyệt đối lỗi hé lore ký túc xá / tầng bốn quá sớm** trong phần cửa hàng tiện lợi, đồng thời giữ nguyên nhịp dẫn từ đời thường sang liminal ở các phân cảnh tiếp theo.

| Phân cảnh | Mốc giờ | Minh biết gì | Người chơi biết gì | NPC biết gì | Thông tin BỊ CẤM lộ |
|---|---|---|---|---|---|
| **01 · Cửa hàng tiện lợi M24** (`the-fourth-floor-demo`) | `21:34 → 22:17` | Đang làm dở bài Giải tích; đói bụng nên mua 1 ly mì; nhận tin bạn cùng phòng (Lâm) nhắc mua đồ ăn & để cửa khép hờ; thanh toán trừ ví sinh viên. | Không khí ca khuya bình thường, đèn sáng đều, nhạc loa nhẹ, 4 người lạ đời thường (nhân viên, cô gái tủ nước, anh balo, cậu tai nghe). | Chỉ nói chuyện ca đêm, nước uống, bài kiểm tra sáng mai, xe buýt cuối, món mì Minh chọn, cách Minh rót nước/ăn nhanh-chậm. | Mọi nhắc tới **tầng 4 / tầng bốn**, **thang máy trục trặc**, **BQL KTX**, **số điện thoại lạ**, **đèn chết rờn rợn**, **vũng nước WC**, **camera/bóng chậm**. |
| **02 · Đường về phòng** *(dự kiến chương sau)* | `22:17 → 22:26` | Phố khuya vắng xe hơn lúc mới vào tiệm; chỉ còn hàng quán thưa đèn. | Cảm giác chuyển nhịp: ánh sáng lạnh dần, mật độ âm thanh & người đi đường rút xuống. | Bà bán nước / sinh viên ngược chiều chỉ nhắc giờ khuya vắng hoặc quán sắp đóng. | Không nêu đích danh hiện tượng siêu nhiên tầng bốn hay giải thích "ngôi nhà ma". |
| **03 · Cổng & Sảnh KTX** *(dự kiến chương sau)* | `22:26 → 22:32` | Thang máy bảo trì hoặc chậm bất thường, hành lang yên ắng hơn mọi tối. | Bắt đầu gieo bất an bằng chi tiết vật lý bình thường (thông báo giấy, nút thang máy, hành lang vắng). | Bảo vệ sảnh / sinh viên chờ thang mệt mỏi muốn về phòng. | Không jumpscare tức thì hay lộ cơ chế dị thường tầng 4 trước khi lên tầng. |
| **04 · Tầng bốn** *(chính truyện)* | `22:33+` | Nhân vật bắt đầu đối diện sự sai lệch không gian / ký ức. | Toàn bộ manh mối ở 02–03 hội tụ; đồ vật quen bắt đầu đổi nghĩa. | Tùy kịch bản phân cảnh 04. | Giữ nhịp tâm lý tiết chế, ưu tiên chi tiết môi trường thay cho giải thích lời. |

## Quy tắc kiểm tra bắt buộc (Gate)
1. Mọi file `.tres`, `ExamineBarkDatabase`, `NpcChatDatabase` (scene `store`) và nội dung điện thoại trong `01 · M24` phải có `LORE_GREP_HITS = 0` với từ khóa: `tầng 4`, `tầng bốn`, `thang máy`, `BQL`, `số lạ`, `rờn rợn`, `camera chậm`.
2. Hành động nhỏ trong `01 · M24` (chọn vị mì, rót ngắt quãng/một mạch, ăn nhanh/chậm) chỉ làm thay đổi **phản ứng đời thường của NPC và ghi chú cá nhân** — không tạo nhánh truyện hay kết thúc rẽ nhánh.
3. Gỡ bỏ toàn bộ hành vi giải thích hộ cảm xúc trong examine bark; ưu tiên để đồ vật tự kể chi tiết cụ thể.
