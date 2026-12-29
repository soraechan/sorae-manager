# SORAE MANAGER v0.4.11 Beta

Bản vá từ v0.4.10. Ưu tiên trên điện thoại; không thay đổi plugin SORAE TRỰC TIẾP, Sorae Home, cơ sở dữ liệu hoặc công thức thu chi.

- Danh mục cá: mặc định thu gọn nhóm, màu nền nhẹ, gom sửa/xóa/sắp xếp vào menu ⋯; giá lật vợt theo từng loại cá, khuyên theo nhóm (có số lượng và ảnh trong quản lý khuyên). Vẫn có thể thêm, sửa và ngừng sử dụng theo quy tắc bảo vệ lịch sử hiện hành.
- Thiết lập giá lật vợt và khuyên theo ngữ cảnh mở form. Nếu để trống tên, tạo tên theo giá/loại cá. Lịch áp dụng, ngày lặp, độ ưu tiên, giới hạn... nằm trong tùy chọn nâng cao. Ngày lặp chọn bằng nút T2–CN. Tồn khuyên đã có được hiển thị; nhập/chuyển/giảm khuyên vẫn dùng nghiệp vụ tồn riêng.
- Thanh toán nhiều hóa đơn: mỗi hóa đơn một hàng gọn, mặc định thu đủ, sửa từng khoản, tổng thực thu và dư nợ cập nhật, ảnh và ghi chú mở khi cần, nút xác nhận cố định dưới.
- Thanh toán một hóa đơn: nhận diện ô/tên khách, số phải thu, số thực thu và dư nợ; chọn hình thức trả nhanh. Không tự trả ô.
- Nhận ô: thời gian 24h HH:mm, ngày riêng, tính hết ca theo gói, cho sửa hết ca, tùy chọn giải/ghi chú và ảnh thu gọn. Không tự đánh dấu đã thanh toán.
- Định dạng tiền dấu phẩy, bàn phím số, giữ dữ liệu số nguyên không có dấu phân cách khi gửi máy chủ. Không áp dụng cho khối lượng/số lượng/mã.
- Bỏ dòng nợ bổ sung ngoài hóa đơn ở dashboard Thanh toán & công nợ; giữ lịch sử, dữ liệu và màn hình khách quen.

## Cập nhật
Giải nén patch-only và ghi đè đúng các tệp vào thư mục plugin sorae-manager v0.4.10; commit/push lên GitHub. Sao lưu trước khi cập nhật, sau đó tại /var/discourse chạy sudo ./launcher rebuild app. Không chạy migration thủ công.

Kiểm thử offline: script/check_0411.mjs, các script hồi quy trước, check_static.py và check_044.py. script/check_layout_0411.cjs là fixture kiểm tra bố cục (cần Playwright và Chrome/Chromium). Cần thử nghiệm thực tế trên Discourse staging hoặc iPhone trước khi triển khai production.
