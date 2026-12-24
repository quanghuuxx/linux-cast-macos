# Review plan (2026-12-24)

`docs/PLAN.md` là bản gốc, giữ nguyên. Chỗ nào file này khác PLAN thì theo file này.
Các đề xuất cần phía điện thoại đồng ý nằm ở `PROTOCOL-NOTES.md`.

## Đã kiểm chứng là đúng
- Mã phím macOS mục 7 khớp hết với `HIToolbox/Events.h`.
- Lệnh ffmpeg mục 9 cho 600 khung, mỗi khung đúng 2 lát, không có B-frame.
- Đỏ BT.601 giải mã nhầm bằng BT.709 ra (255, 25, 0), đúng như mục 6.

## Cần sửa so với plan
1. **CLT không chạy được unit test (mục 3).** `swift build` chạy được, nhưng `swift test` báo thiếu
   cả `XCTest` lẫn `Testing`. Build và đóng gói chỉ cần CLT; chạy test cần Xcode.
2. **Bản universal (mục 3).** `swift build --arch arm64 --arch x86_64` cũng đòi Xcode.
   `scripts/make-app.sh` build từng kiến trúc rồi ghép bằng `lipo`.
3. **Phím trùng mã (mục 7).** Plan chỉ nói mã 29, nhưng Cmd phải và Ctrl phải cùng thành 97 cũng bị.
   Đếm số phím vật lý đang giữ cho mỗi mã evdev: chỉ gửi nhấn khi 0→1, nhả khi 1→0.
4. **Cmd+Shift+I (mục 7 và 8).** Mục 8 dùng để bật bảng thông số nhưng mục 7 không giữ lại cho app.
   Thêm vào danh sách giữ lại, cùng Cmd+Q và Cmd+Ctrl+F.
5. **Khung bị mất (mục 6).** VideoToolbox có thể không báo lỗi khi thiếu khung tham chiếu mà chỉ ra hình hỏng.
   Dùng `seq`: thấy nhảy số thì xử lý như giải mã lỗi. Chế độ thử "bỏ một khung" kiểm đúng chỗ này.
6. **Máy chủ giả lập (mục 9).** File mẫu chỉ có một khung khóa ở đầu (`keyint=600`), nên xin khung khóa
   có thể phải chờ tới 10 giây. Khi nhận REQUEST_KEYFRAME, máy chủ quay về đầu file.
   Nó cũng phải tách VPS/SPS/PPS ra gửi bằng VIDEO_CONFIG, vì `repeat-headers=1` để chúng trong luồng.
7. **Gộp di chuột (mục 7).** Giới hạn 4 ms phải gửi cả vị trí cuối sau khi chuột dừng.
   Gửi vị trí mới nhất trước cả SCROLL, không chỉ trước nút bấm.
8. **Con trỏ (mục 7).** Plan nói con trỏ nằm sẵn trong video, nhưng thử với điện thoại thật (2026-12-24) thì không có,
   và điện thoại trả caps = 0 khi xin CURSOR_SHAPE. Vì vậy app để nguyên con trỏ macOS trên vùng hình.
   Nếu sau này điện thoại vẽ con trỏ vào video thì phải ẩn con trỏ macOS lại.

## Hạn chế cần biết
- Chỉ tiêu 10 ms (mục 10) chỉ đo phần trên Mac. Điện thoại đã tốn trung bình 16–19 ms, đỉnh gần 50 ms,
  nên độ trễ cảm nhận chủ yếu do điện thoại, và 60 fps ổn định khó đạt.
- Bảng phím chưa có phím số bên phải và phím ISO (mã macOS 10). Bàn phím MacBook kiểu US không bị ảnh hưởng.
- Độ đúng của màu và bộ mã hóa thật chỉ chốt được với `~/linux-cast/out.h265` từ điện thoại.
