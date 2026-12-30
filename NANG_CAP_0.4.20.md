# SORAE MANAGER v0.4.20 Beta
Ngày 30/12/2026. Bản vá trên nền v0.4.19, dùng cùng SORAE TRỰC TIẾP v0.1.39 Beta.

- Chủ hồ có thể chọn ô đang liên kết với đúng giải trong thao tác trả ô hàng loạt. Vẫn xác nhận công nợ theo cơ chế cũ, giữ lịch sử lượt, cá và hóa đơn. Không mở khóa ô của chương trình khác.
- Giữ thành tích theo ô của giải đã có lượt trả. Trong giải thi đấu đang chạy/tổng kết, không cho lượt mới ghi thành tích vào ô đã dùng của giải đó; ô vật lý vẫn có thể nhận lượt ngoài giải. Không thay đổi cách tính xếp hạng. Chương trình không thi đấu giữ cách tái sử dụng cũ.
- Nhật ký lên cá của hồ: thêm tên và liên kết đúng giải của lượt báo cá nếu có, hiển thị ảnh thu nhỏ thật ở bên phải; bố cục tận dụng chiều ngang, thích ứng màn hình hẹp. Giữ chức năng lọc/phân trang/thao tác.
- Không có migration mới. Bản patch-only chỉ chứa tệp mới/thay đổi; chép nội dung thư mục sorae-manager vào đúng repo. Sao lưu và kiểm thử trước khi rebuild.
- Kiểm tra offline: check_static.py, check_client.mjs, check_041.mjs, check_042.mjs, check_0417.mjs; đã bổ sung kịch bản RSpec nhưng chưa chạy được máy chủ Rails/Ember hoặc trình duyệt thật. Trên hồ thử, kiểm tra trả một ô và trả hàng loạt có/không có công nợ; đối chiếu nhật ký cá, bảng giải, hóa đơn, nhận lượt ngoài giải, quyền người dùng, ảnh thật/không ảnh và sáng/tối trên thiết bị.
