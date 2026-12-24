# Đề xuất cho giao thức

Chưa có gì ở đây được áp dụng. Cần phía điện thoại đồng ý trước.
Mục 1 và 2 chỉ làm rõ hành vi, không đổi định dạng gói.

1. **Khung đầu sau khi kết nối.** Plan không nói điện thoại gửi gì ngay sau HELLO_ACK. Cần chốt: luôn gửi
   VIDEO_CONFIG rồi một khung khóa. Nếu không, nối lại lúc màn hình đứng yên sẽ không có hình.
2. **REQUEST_KEYFRAME khi màn hình đứng yên.** Điện thoại phải nén lại hình hiện tại thành khung khóa
   và gửi ngay, không chờ màn hình thay đổi.
3. **Ai được kết nối.** Giao thức không xác thực: ứng dụng khác trên điện thoại có thể mở socket `linux-cast`,
   và tiến trình khác trên Mac có thể vào cổng `forward`, rồi gõ phím vào Linux. Tối thiểu, điện thoại nên kiểm tra
   UID của bên kết nối (`SO_PEERCRED`) và chỉ nhận kết nối từ adb; việc này chưa chặn được tiến trình trên Mac.
4. **Đo độ trễ đầu cuối (phiên bản 2).** PONG chỉ trả token nên không so được `pts_us` với đồng hồ Mac.
   Thêm giờ điện thoại (u64 µs) vào PONG là đủ để ước lượng.
