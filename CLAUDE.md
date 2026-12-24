# linux-cast

App macOS hiện desktop Linux từ điện thoại Android qua USB. Ưu tiên số 1: độ trễ thấp.

Đọc trước khi viết code: `docs/PLAN.md` (yêu cầu, giao thức, thứ tự làm), rồi `docs/REVIEW.md` (các chỗ sửa so với plan).

## Lệnh
- Build: `swift build`
- Test (cần Xcode): `swift test`
- Đóng gói: `scripts/make-app.sh` → `dist/LinuxCast.app`

## Cấu trúc
- `Sources/CastCore`: logic thuần (gói tin, tách Annex B, bảng phím và trạng thái phím, đổi tọa độ).
  Ngoài thư viện chuẩn chỉ dùng CoreGraphics (kiểu hình học); không AppKit, Metal, VideoToolbox, Network. Mọi thứ ở đây có unit test.
- `Sources/LinuxCast`: phần chạm hệ thống (cửa sổ, `adb`, socket, giải mã, vẽ). Phụ thuộc vào CastCore, không ngược lại.
- `tools/mock_server.py`: điện thoại giả lập, có các chế độ thử lỗi (`--help`).

## Quy tắc
- Không thêm thư viện ngoài. ffmpeg chỉ dùng để tạo file thử.
- Không tự đổi giao thức; ghi đề xuất vào `PROTOCOL-NOTES.md`.
- Không chép mã từ Termux:X11 (GPLv3).
- Báo cáo nói rõ phần nào chỉ thử với giả lập, phần nào đã thử với điện thoại thật.
