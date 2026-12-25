# Đề xuất cho giao thức

Cần phía điện thoại đồng ý trước. Mục nào đã chốt thì ghi rõ ở mục đó.
Mục 1, 2, 5, 6 và 7 chỉ làm rõ hành vi, không đổi định dạng gói.

1. **Khung đầu sau khi kết nối.** Plan không nói điện thoại gửi gì ngay sau HELLO_ACK. Cần chốt: luôn gửi
   VIDEO_CONFIG rồi một khung khóa. Nếu không, nối lại lúc màn hình đứng yên sẽ không có hình.
2. **REQUEST_KEYFRAME khi màn hình đứng yên.** Điện thoại phải nén lại hình hiện tại thành khung khóa
   và gửi ngay, không chờ màn hình thay đổi.
3. **Ai được kết nối.** Giao thức không xác thực: ứng dụng khác trên điện thoại có thể mở socket `linux-cast`,
   và tiến trình khác trên Mac có thể vào cổng `forward`, rồi gõ phím vào Linux. Tối thiểu, điện thoại nên kiểm tra
   UID của bên kết nối (`SO_PEERCRED`) và chỉ nhận kết nối từ adb; việc này chưa chặn được tiến trình trên Mac.
4. **Đo độ trễ đầu cuối (phiên bản 2).** PONG chỉ trả token nên không so được `pts_us` với đồng hồ Mac.
   Thêm giờ điện thoại (u64 µs) vào PONG là đủ để ước lượng.
5. **Mất kết nối khi đang giữ phím.** (Đã chốt 2026-12-24: điện thoại tự nhả hết.) RELEASE_ALL không tới được nếu rút cáp, nên điện thoại phải tự nhả mọi phím
   và nút chuột khi kết nối đóng. App cũng gửi RELEASE_ALL ngay sau mỗi lần kết nối, nhưng lúc đó có thể đã muộn.
6. **Cuộn lẻ nấc.** Bàn di chuột gửi nhiều gói SCROLL nhỏ hơn 120. Điện thoại phải cộng dồn phần lẻ
   (hoặc cuộn mịn), không làm tròn từng gói.
7. **Clipboard.** Chỉ dùng khi HELLO_ACK bật caps bit 1. Nhận 0x89 thì đặt vào CLIPBOARD của X (không phải PRIMARY).
   Chỉ gửi 0x05 khi một ứng dụng Linux sao chép văn bản mới, không gửi lại nội dung vừa nhận từ Mac.
   Cả hai chiều bỏ qua chuỗi rỗng và chuỗi dài hơn 1 MiB. App gửi 0x89 khi cửa sổ nhận tiêu điểm, luôn trước các
   phím bấm sau đó, nên điện thoại phải xử lý đúng thứ tự để Ctrl+V dán đúng nội dung mới.
