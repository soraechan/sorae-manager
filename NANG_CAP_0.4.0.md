# SORAE MANAGER 0.4.0 Beta — 24/12/2026

Nền nâng cấp: Manager 0.3.0 Beta và Sorae Trực tiếp 0.1.28 Beta. Cập nhật cùng lúc với Trực tiếp 0.1.29 Beta.

## Nội dung đã chốt

- Dùng chung component chi tiết ô trong Điều hành hồ và Điều hành giải đấu. Ô được quản lý qua Manager, gồm nhận, nối, đổi, trả, thêm dịch vụ, sửa tên khách, báo cá và thanh toán. Quyền sửa vẫn giới hạn ở chủ hồ/người có quyền quản lý theo kiểm tra phía máy chủ.
- Nhận ô: tìm khách quen không phân biệt dấu, chọn nhanh gợi ý theo tên/SĐT; khách lẻ không bắt buộc tên; tên và SĐT cùng hàng khi đủ rộng. Hiển thị ca và giá đã thiết lập. Giờ 24h, có ngày và giờ nhận/kết thúc, tự tính qua ngày theo thời lượng ca, có thể sửa giờ kết thúc.
- Chi tiết hóa đơn cùng cửa sổ chi tiết ô, có dòng tổng, đã thu, còn phải thu; liệt kê dịch vụ phát sinh. Không tự thu thêm phí giải khi nhận ô từ giao diện mới. Các khoản phí giải đã ghi trước nâng cấp vẫn được lưu và thể hiện để không lệch sổ.
- Chọn nhiều dịch vụ theo danh mục bằng nút +/−, không có ô tìm kiếm sản phẩm, xem tổng trước khi xác nhận; gửi một giao dịch có kiểm tra sản phẩm và chống gửi lặp.
- Khi sửa tên cần thủ, đồng bộ tên hiển thị của lượt câu liên kết đến giải; chỉ tên hiển thị được công khai, không công khai SĐT, danh sách khách hoặc hóa đơn.
- Báo/cân cá trong giải dùng lại chức năng ghi cá của Trực tiếp, không xây thêm một cơ chế xếp hạng. Ô/lượt không liên kết giải vẫn theo điều hành ngày thường.

## Cài đặt

1. Sao lưu database và mã nguồn, kiểm tra hai phiên bản nền.
2. Bản patch-only: chép đè nội dung từng thư mục plugin vào đúng repository GitHub tương ứng, không xóa các file cũ. Hoặc dùng hai bản full thay thế nội dung hai plugin. Commit/push cả hai.
3. Trên SSH: `cd /var/discourse && ./launcher rebuild app`. Nếu hai plugin đã được cài bằng cấu hình clone hiện tại, không cần đổi app.yml.
4. Có đúng một migration bổ sung cột guest_phone tùy chọn; không sửa/xóa migration cũ. Không xóa dữ liệu khách, lượt câu hay tài chính.

## Kiểm tra trên máy chủ thử nghiệm

- Chủ hồ và admin mở được Manager, tài khoản không có quyền bị từ chối. Tạo/nhận ô ở một trang, mở trang còn lại kiểm tra đúng ô, tên, trạng thái, giá, thời gian; sửa tên, nối ca, thêm 2 dịch vụ ở 2 nhóm, thu trước và thu phần phát sinh, trả ô.
- Kiểm tra khách lẻ không tên, khách quen có dấu/không dấu, nhập liên tục bằng bàn phím và IME, các giờ 00:00/23:00, ca qua ngày, chênh lệch ngày.
- Kiểm tra báo cá, cân/tổng cân, xếp hạng và rung/quà theo tiêu chí cũ; xem công khai/TV ở cửa sổ chưa đăng nhập. Không xuất hiện SĐT hoặc tài chính.
- Kiểm tra lượt cũ, thanh toán cũ, các tính năng quản lý hồ khác. Ô giải đời trước chưa liên kết Manager không tự sinh hóa đơn; không tự gán thành tích cũ cho người mới ngồi ô.
- Kiểm tra desktop, iPad, điện thoại và hai trình duyệt mở cùng lúc. Giữ dự thảo khi nhập.

Đã chạy kiểm tra ngoại tuyến `python script/check_static.py`, `node script/check_client.mjs`, `node script/check_input_focus.mjs`, `node script/check_040.mjs`. Chưa chạy Rails/Ember/Discourse trên máy chủ thật, chưa chạy RSpec; cần nghiệm thu trước khi sử dụng dữ liệu thật. Giữ bản sao lưu và mã nguồn bản cũ để có thể phục hồi đồng bộ hai plugin.
