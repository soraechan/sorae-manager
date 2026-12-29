# SORAE HỒ CÂU 0.4.14 Beta

- Nhận ô từ điều hành giải lấy thông tin đúng ID giải, không phụ thuộc danh sách 100 chương trình; đối chiếu trạng thái đang mở/thi đấu và giờ kết thúc.
- Với giải cũ lệch số ô, cho phép nhận/đặt đúng ô có trong cả hai sơ đồ, không tự đổi số ô. Máy chủ vẫn kiểm tra hồ, chủ sở hữu, trạng thái giải và xung đột; không ghi đè ô đã có khách.
- Nếu không thể nhận ô, báo lý do rõ ràng (ngoài sơ đồ, hết giờ, giải khác, mất kết nối). Không tự chuyển ô ngoài phạm vi về ô 1.
- Giữ nguyên luồng hóa đơn, báo cá, cấn trừ và quyền dữ liệu. Không có migration mới.
- Cập nhật cùng Sorae Trực Tiếp 0.1.32. Kiểm tra offline: script/check_0411.mjs và script/check_static.py.
