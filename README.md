# The Fourth Floor — Demo (v0.2.0)

Bản demo mở đầu của dự án game kinh dị tâm lý 2D Pixel Art **The Fourth Floor** (Đồ án 2), đặt bối cảnh tại cửa hàng tiện lợi **M24** vào khuya lúc `22:17`.

> ⚠️ **Cảnh báo nhấp nháy / ánh sáng**: Bản demo có đèn huỳnh quang nhấp nháy nhẹ và hiệu ứng tắt/lịm đèn vào cuối ca đêm. Lần khởi động đầu có tùy chọn bật chế độ **Giảm nhấp nháy** (cũng có thể bật bất cứ lúc nào trong *Cài đặt*).

---

## Phạm vi bản demo
- **Màn hình tiêu đề trực tiếp** tại cửa hàng đêm, hỗ trợ **Tiếp tục** (checkpoint tự động), **Bắt đầu**, **Cài đặt**, và **Thoát**.
- **Không gian cửa hàng thống nhất mật độ pixel 1×** (`640 × 360` viewport scale nguyên) kèm chuyển động **4 hướng** + Y-sort theo chân + bóng tiếp xúc.
- **Chuỗi tương tác trọn vẹn**: ngồi giải bài tại bàn (`POV`) → chọn 1 trong 2 vị mì (`Mì Cay Hải Sản 18.000đ` / `Mì Gà Nấm Thanh 15.000đ`) → quét mã POS tại quầy → giữ `E` `1.9s` trụng nước sôi → thưởng thức 5 miếng ăn (`POV`) → thu dọn đồ lúc `22:17` → bước ra cửa rời cửa hàng.
- **Điện thoại diegetic 4 tab** (*Tin nhắn*, *Ghi chú*, *Hóa đơn*, *Ảnh*) cập nhật theo thời gian thực.
- **Tương tác & quan sát đời thường**: kiểm tra các kệ, tủ lạnh, tủ bánh bao, thùng phân loại với câu thoại thay đổi theo lần kiểm tra và trạng thái bữa ăn.

---

## Điều khiển

| Hành động | Bàn phím / Chuột | Gamepad |
| :--- | :--- | :--- |
| Di chuyển 4 hướng | `W A S D` hoặc phím mũi tên | Left Stick / D-Pad |
| Tương tác / Giữ trụng mì / Gắp mì | `E` / `Chuột trái` (tại điểm) | `A` (Cross) |
| Đọc tiếp hội thoại | `E` / `Enter` / `Space` / `Click` | `A` (Cross) |
| Mở / đóng Điện thoại diegetic | `Tab` / `F` | `Y` (Triangle) |
| Tạm dừng / Đóng điện thoại / Cài đặt | `Esc` | `Start` |

*Mọi phím hành động đều có thể đổi lại trực tiếp trong menu **Cài đặt -> Điều khiển** và tự động lưu vào `user://settings.cfg`.*

---

## Chạy từ mã nguồn & Chạy test tự động
- **Yêu cầu**: **Godot 4.7.2 Standard** (`GL Compatibility`, renderer `viewport` `640 × 360`).
- Mở project tại thư mục gốc `F:\TheFourthFloor\the-fourth-floor-demo` (hoặc repo đã clone) bằng Godot 4.7.2 rồi nhấn `F5` (chạy `scenes/main/main.tscn`).
- **Chạy test tự động headless** (PowerShell):
  ```powershell
  powershell -ExecutionPolicy Bypass -File .\tests\run_demo_tests.ps1
  ```
  (Kiểm tra thứ tự `PrologueProgress`, validation toàn bộ `.tres`, persistence cài đặt, Replay/Title không trùng session, an toàn Pause trong POV/thoại/ăn, và đi hết chuỗi demo.)

---

## Ghi công & Giấy phép (Credits & Licenses)
- **Mã nguồn, thiết kế kịch bản & Pixel Art** (`M24`, `B-Cola`, nhân vật, POV): Tự thiết kế cho dự án **The Fourth Floor**.
- **Typography**: `IBM Plex Sans` & `IBM Plex Mono` — **SIL Open Font License 1.1** (`assets/fonts/OFL.txt`).
- **Âm thanh (Ambience & SFX)**: Tổng hợp thủ tục cho dự án — **CC0 1.0 Universal (Public Domain)** (`assets/audio/AUDIO_LICENSE.txt`).
