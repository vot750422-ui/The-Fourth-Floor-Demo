# The Fourth Floor — Demo (v0.3.0)

Bản demo mở đầu của dự án game kinh dị tâm lý / slice-of-life 2D Pixel Art **The Fourth Floor** (Đồ án 2), đặt bối cảnh một buổi tối khuya bình thường tại cửa hàng tiện lợi **M24**.

> ⚠️ **Cảnh báo ánh sáng & nội dung**: Trò chơi có ánh sáng đèn huỳnh quang ban đêm và không khí tĩnh lặng tâm lý. Lần khởi động đầu có tùy chọn bật **Giảm nhấp nháy** (cũng có thể bật bất cứ lúc nào trong *Cài đặt*).

---

## Phạm vi bản demo
- **Màn hình tiêu đề điện ảnh** trực tiếp tại bàn học trong cửa hàng khuya, hỗ trợ **Tiếp tục** (checkpoint tự động), **Bắt đầu**, **Cài đặt**, **Điều khiển**, **Credits**, và **Thoát**.
- **Không gian cửa hàng thống nhất mật độ pixel 1×** (`640 × 360` viewport scale nguyên) với bảng màu đêm khuya, chuyển động **4 hướng**, Y-sort theo chân và bóng tiếp xúc.
- **Chuỗi sinh hoạt đời thường trọn vẹn**: ngồi giải bài tại bàn (`POV`) → chọn 1 trong 2 vị mì (`Mì Cay Hải Sản 18.000đ` / `Mì Gà Nấm Thanh 15.000đ`) → quét mã POS tại quầy → giữ `E` `1.9s` trụng nước sôi → thưởng thức 5 miếng ăn (`POV`) → thu dọn đồ lúc `22:17` → tự do bước ra cửa rời cửa hàng.
- **Tán gẫu đời thường với 4 NPC cửa hàng** (*Nhân viên*, *Cô gái tủ nước*, *Anh balo*, *Cậu tai nghe*) thay đổi theo số lần nói và trạng thái cầm ly mì; có thể bỏ qua toàn bộ tán gẫu vẫn qua hết demo.
- **Nhạc loa cửa hàng diegetic** nhỏ dần theo khoảng cách khi bước gần cửa kính và tắt hẳn khi rời tiệm.
- **Điện thoại diegetic 4 tab** (*Tin*, *Ghi chú*, *Hóa đơn*, *Ảnh*) cập nhật theo thời gian thực + Pause menu dạng hóa đơn M24.

---

## Điều khiển

| Hành động | Bàn phím / Chuột | Gamepad |
| :--- | :--- | :--- |
| Di chuyển 4 hướng | `W A S D` hoặc phím mũi tên | Left Stick / D-Pad |
| Tương tác / Nói chuyện / Giữ trụng / Gắp mì | `E` / `Chuột trái` (tại điểm) | `A` (Cross) |
| Đọc tiếp hội thoại / Chọn đáp án | `E` / `Enter` / `Space` / `Click` | `A` (Cross) |
| Mở / đóng Điện thoại diegetic | `Tab` / `F` | `Y` (Triangle) |
| Tạm dừng / Thoát nhanh thoại tán gẫu | `Esc` | `Start` |

*Mọi phím hành động đều có thể đổi lại trực tiếp trong menu **Cài đặt -> Điều khiển** và tự động lưu vào `user://settings.cfg`.*

---

## Chạy từ mã nguồn & Chạy test tự động
- **Yêu cầu**: **Godot 4.7.2 Standard** (`GL Compatibility`, viewport `640 × 360`).
- Mở project bằng Godot 4.7.2 rồi nhấn `F5` (chạy `scenes/main/main.tscn`).
- **Chạy test tự động headless** (PowerShell):
  ```powershell
  powershell -ExecutionPolicy Bypass -File .\tests\run_demo_tests.ps1
  ```
  (Kiểm tra thứ tự `PrologueProgress`, validation `.tres`, không lore ký túc xá/tầng bốn trong demo cửa hàng, tán gẫu cả 4 NPC + bỏ qua tán gẫu, nhạc loa fade khi ra cửa, lưu/tải settings, Replay/Title, an toàn Pause, va chạm 4 hướng và E2E toàn chuỗi.)

---

## Ghi công & Giấy phép (Credits & Licenses)
- **Mã nguồn, thiết kế kịch bản & Pixel Art** (`M24`, `B-Cola`, nhân vật, POV): Team **The Fourth Floor** (`CC0 1.0`).
- **Typography**: `IBM Plex Sans` & `IBM Plex Mono` — **SIL Open Font License 1.1** (`assets/fonts/OFL.txt`).
- **Nhạc loa & SFX UI/Foley**: Kenney *Interface Sounds* & *RPG Audio* (`CC0 1.0`, `assets/audio/licenses/`), OpenGameArt *100 CC0 SFX* của `rubberduck` (`CC0 1.0`), cùng nhạc lo-fi dự án & placeholder ambience thủ tục (`CC0 1.0` — chi tiết đầy đủ từng file tại `assets/audio/AUDIO_LICENSE.txt`).
