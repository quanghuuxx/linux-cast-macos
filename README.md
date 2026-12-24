# LinuxCast

Hiện và điều khiển desktop Linux trên điện thoại Android từ máy Mac, qua cáp USB.

## Cài đặt
Cần macOS 13 trở lên, Xcode Command Line Tools và `adb` (`brew install --cask android-platform-tools`).

```sh
scripts/make-app.sh    # tạo dist/LinuxCast.app, chạy trên Apple Silicon và Intel
```

## Sử dụng
1. Bật Gỡ lỗi USB trên điện thoại, cắm cáp và bật máy chủ `linux-cast` trên điện thoại.
2. Mở `LinuxCast.app`. App tự tìm điện thoại và tự nối lại khi mất kết nối.

| Phím | Tác dụng |
|---|---|
| Cmd | Thành Ctrl; đổi thành Super trong menu LinuxCast |
| Cmd+Ctrl+F | Toàn màn hình |
| Cmd+Shift+I | Bảng thông số |
| Cmd+Q | Thoát |

Các phím khác được gửi sang Linux, trừ tổ hợp macOS chiếm trước như Cmd+Tab. Chế độ 1:1 nằm trong menu Hiển thị, tốc độ cuộn nằm trong menu LinuxCast.

## Phát triển
```sh
swift build
swift test             # cần Xcode đầy đủ
```

Thử không cần điện thoại: tạo `sample.h265` bằng lệnh ffmpeg ở mục 9 của `docs/PLAN.md`, rồi chạy ở hai cửa sổ Terminal:

```sh
python3 tools/mock_server.py sample.h265
swift run -c release LinuxCast --connect 127.0.0.1:9999
```

Tài liệu: `docs/PLAN.md` (yêu cầu và giao thức), `docs/REVIEW.md` (chỗ sửa so với plan), `PROTOCOL-NOTES.md` (đề xuất giao thức).
