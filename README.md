# LinuxCast

Hiện và điều khiển desktop Linux trên điện thoại Android từ máy Mac, qua cáp USB.

Đang phát triển: app mới hiện được video từ máy chủ giả lập, chưa nối điện thoại và chưa điều khiển được.
Xem `docs/PLAN.md` và `docs/REVIEW.md`.

```sh
swift build            # cần Xcode Command Line Tools
swift test             # cần Xcode đầy đủ
scripts/make-app.sh    # tạo dist/LinuxCast.app
```

## Thử với máy chủ giả lập

Tạo `sample.h265` bằng lệnh ffmpeg ở mục 9 của `docs/PLAN.md`, rồi chạy ở hai cửa sổ Terminal:

```sh
python3 tools/mock_server.py sample.h265
swift run -c release LinuxCast --connect 127.0.0.1:9999
```
