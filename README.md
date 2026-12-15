# The Fourth Floor — Store Demo

Bản demo mở đầu của dự án game kinh dị tâm lý 2D Pixel Art **The Fourth Floor** (Đồ án 2), được tách riêng từ lúc vào game đến khi nhân vật Minh rời khỏi cửa hàng tiện lợi lúc `22:17`.

## Phạm vi bản demo
- Màn hình tiêu đề (**Bắt đầu** / **Thoát game**)
- Phân cảnh cửa hàng tiện lợi (`1800 × 360`) kèm góc nhìn thứ nhất trên bàn học (`POV`, `960 × 540`)
- Chuỗi tương tác chính: viết bài tại bàn -> đói bụng -> chọn mì -> thanh toán -> trụng nước nóng -> ngồi ăn (`22:17`) -> thu dọn đồ -> bước ra cửa
- Các điểm tương tác phụ (`E`) quanh cửa hàng kèm suy nghĩ nhanh (`ThoughtBark`)
- Màn hình kết thúc bản demo với tùy chọn **Chơi lại** hoặc **Về màn hình chính**

## Điều khiển
| Phím | Tác dụng |
| :--- | :--- |
| `A / D` hoặc `← / →` | Di chuyển trái / phải |
| `W / S` hoặc `↑ / ↓` | Di chuyển lên / xuống trong phạm vi sàn cửa hàng |
| `E` | Tương tác / Quan sát đồ vật / Đọc thoại |
| `Enter` / `Click` | Đọc tiếp hội thoại |
| `Esc` | Mở / đóng Menu tạm dừng & Cài đặt |

## Môi trường phát triển
- Engine: **Godot 4.7.2 Standard** (`GL Compatibility`, `viewport` `640 × 360`)
- Ngôn ngữ: **GDScript**
- Đồ họa: **Pixel Art** (`.aseprite` + `.png`)
