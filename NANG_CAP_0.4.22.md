# SORAE MANAGER 0.4.22 Beta
Cặp tương thích: SORAE TRỰC TIẾP 0.1.41 Beta (protocol 4).

- Nhận ô: tạo khách quen nhanh nếu có quyền; giữ ngày, giờ nhận, giờ hết ca; lưu checkbox không gạch chân; dùng lại khách trùng số điện thoại duy nhất thay vì tạo trùng. 
- Hóa đơn mặc định tab Đang câu.
- Ô đã trả trong giải trực tiếp có thể nhận khách mới; tách lượt, cá, quà, kết quả và hóa đơn. Kiểm tra thời gian không chồng lượt. Nếu phiên bản Live cũ, vẫn khóa nhận lại ô để tránh trộn kết quả.
- Quà trong quản lý và trực tiếp dùng cùng giao diện; các nghiệp vụ cũ ngoài phạm vi không thay đổi.
- Không migration mới, không xóa dữ liệu.

Kiểm tra offline: check_static.py, check_input_focus.mjs, check_0417.mjs đạt. Request spec bổ sung ca tái sử dụng ô, khách quen, bảo lưu giải và 2 lượt cá nhưng chưa chạy vì không có môi trường Rails/Discourse. Chưa kiểm thử trên thiết bị thật. Sao lưu, thử staging, rồi cập nhật hai plugin cùng lúc.
