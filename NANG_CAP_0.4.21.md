# SORAE MANAGER v0.4.21 Beta

Nền GitHub: 70eebe2d0336ea1ae16a58ed3b5ce41e30a5bd65 (v0.4.20).
Cập nhật cùng SORAE TRỰC TIẾP v0.1.40.

- Hiện tên, trạng thái, giờ bắt đầu/kết thúc từng chương trình đang hoạt động/chờ tổng kết, nút mở quản lý quà và điều hành.
- Dùng chung cửa sổ quà giải đấu và cùng dữ liệu; lọc theo lượt câu. Cảnh báo còn quà chưa duyệt/trao khi trả một ô hoặc hàng loạt; giữ quà sau trả ô, mở lại từ hóa đơn chi tiết. Quà ngoài giải vẫn độc lập.
- Bộ lọc hóa đơn icon và màu, tách trạng thái câu với thanh toán; hiện giờ nhận, hết ca dự kiến và trả ô thực tế.
- Không thay đổi công thức tính tiền, công nợ, doanh thu, dữ liệu dịch vụ hay lịch sử lên cá.
- Bản patch-only chép đè tệp thay đổi/thêm; bản full giữ toàn bộ tệp nền.
- Sao lưu DB, cập nhật cả hai plugin cùng lúc. Xem lưu ý migration ở v0.1.40; test staging bằng `cd /var/discourse && ./launcher rebuild app` trước khi đưa vào sử dụng.
- Kiểm tra 663 assertion offline, input focus và lịch sử lên cá/dịch vụ 0417. Chưa chạy Rails/Ember thực tế hoặc trình duyệt PC/tablet/iPhone. Không cam kết không có lỗi runtime.
