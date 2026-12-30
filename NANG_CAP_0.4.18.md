# SORAE MANAGER v0.4.18 Beta — SORAE SAFE
Ngày 30/12/2026. Nâng từ v0.4.17; cài đồng thời với SORAE TRỰC TIẾP v0.1.36.

- Hiển thị trạng thái kiểm duyệt giải; chưa duyệt/tạm dừng/đình chỉ không mở thao tác nhận ô hoặc liên kết vào giải. Điều hành hồ thông thường vẫn thực hiện được.
- Kiểm tra phía máy chủ với các thao tác liên kết giải, đặt ô, nhận ô, nối ca, đổi ô, sửa giờ, báo cá và phần thưởng liên kết; không dựa vào nút bị ẩn. Nếu chưa cài Live mới, từ chối liên kết giải thay vì bỏ qua.
- Cập nhật phí, ngân sách giải hoặc thông tin hồ ảnh hưởng hồ sơ phải duyệt lại.
- Giữ quy trình thanh toán, dịch vụ, trả ô, sổ thu chi, nhật ký cá của hồ không liên kết. Không thay đổi giao diện báo cá hoặc bỏ lịch sử cá theo ngày.
- Hồ có giải đang lưu giữ chứng cứ không được xóa thủ công/tự động sau 15 ngày cho tới khi admin giải phóng giữ dữ liệu theo quy trình.
- Nhãn màu trạng thái có chữ và icon, hỗ trợ sáng/tối và ngắt dòng trên màn hẹp.

## Nâng cấp và kiểm tra
Sao lưu và nâng hai plugin cùng lần. Bản patch dành cho Manager v0.4.17; dùng bản full nếu phiên bản gốc khác. Chạy `cd /var/discourse && ./launcher rebuild app` sau khi đưa cả hai repo lên máy chủ. Xem hướng dẫn Live v0.1.36 về giải cũ và tài khoản admin độc lập. 
Kiểm tra cấu trúc offline 644 điều kiện và script check_0417.mjs PASS. Chưa chạy Discourse/Rails/Ember hoặc thử trên iPhone thật. Kiểm tra trên staging: hồ thông thường, giải chưa duyệt, giải đã duyệt, tạm dừng, báo cá từ hai màn hình, dịch vụ, thanh toán, lịch sử ngày, lưu trữ và giữ dữ liệu. Không tự động triển khai hoặc đẩy GitHub.
