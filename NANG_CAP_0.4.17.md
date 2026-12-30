# SORAE MANAGER 0.4.17 Beta
Nền cập nhật: 0.4.16. Phối hợp SORAE TRỰC TIẾP 0.1.34.

- Khôi phục và mở rộng **Diễn biến cá hôm nay** ngay dưới sơ đồ ô; hiển thị ngay cả ngày không có cá và không phụ thuộc bật quản lý kho cá. Quyền chỉ nhập liệu không được xem nhật ký hồ.
- Chọn ngày (giờ Việt Nam), ô, loại cá, đã/chưa cân. Hiển thị số cá, khối lượng đã ghi, số ô, số cá chưa cân, giờ, tên khách nếu có, ghi chú và ảnh đã lưu. Phân trang 50 bản ghi, mặc định chỉ hiện 5. Lấy cá đã ghi của cả hồ và giải, tránh đếm trùng bản ghi thưởng liên kết Live; bỏ lượt hủy và cá đã hủy. Cá trong giải chỉnh tại giải, không tạo thêm cá.
- Thêm dịch vụ: tab Chọn nhanh (10 sản phẩm, ưu tiên lượng bán 30 ngày), tìm kiếm không dấu xuyên nhóm, Tất cả thu gọn theo nhóm, giỏ giữ số lượng khi chuyển nhóm, tổng tiền và nút lưu. Dùng chung form ở hồ, giải liên kết, hóa đơn còn mở; bỏ đính ảnh trong thêm dịch vụ, giữ ảnh trong các nghiệp vụ khác.
- Bỏ nút CSV khỏi Thu chi, Đối soát, báo cáo kinh doanh. Không xóa endpoint CSV, dữ liệu tài chính hoặc phương thức kế toán.
- Thanh chọn hồ cố định gọn hơn, đồng bộ thời điểm cập nhật, thích ứng kích thước và theme. Không thay đổi nghiệp vụ phân quyền/xóa hồ/giá giải/nhận ô.
- Không có migration mới. Bản vá chỉ ghi đè file thay đổi.

Kiểm thử: check_0417.mjs, check_input_focus.mjs, check_static.py, check_0411.mjs và kiểm thử hồi quy Node/Python. Có 5 bài kiểm thử cũ không đạt cả trên bản nền. Đã thêm RSpec cho cá theo ngày và tránh đếm trùng, chưa chạy trên Discourse/Ruby/PostgreSQL thực tế. Không xác nhận đã triển khai trên máy chủ hoặc đã kiểm tra giao diện iOS thật.
