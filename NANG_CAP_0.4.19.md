# SORAE MANAGER v0.4.19 Beta
Nền: v0.4.17 đã khôi phục, không áp dụng SORAE SAFE v0.4.18.
- Danh sách giải đấu/sự kiện: thẻ hàng ngang trên PC; logo nhà hồ nếu có (nếu không, biểu tượng cúp), tên hồ, tên giải, tình trạng, giờ bắt đầu và kết thúc (thực tế nếu có, dự kiến nếu chưa có).
- Tiến độ số ô đã đặt; tìm kiếm, trạng thái và sắp xếp; giữ sao chép link, thu chi, điều hành, phân trang. Nút xuống hàng ở thiết bị nhỏ.
- Giữ quản lý ô, dịch vụ, lịch sử lên cá, báo cáo, quyền, thanh toán và lưu trữ như nền. Không có migration; presenter chỉ thêm URL logo không bảo mật và thời điểm đã có trong bảng giải đấu.
- Kiểm tra offline: check_static.py (644 kiểm tra), check_0417.mjs đạt. Chưa thử trên máy chủ Discourse/Rails/Ember; Ruby và Chromium không có trong môi trường.
- Patch chỉ cho nền v0.4.17.
