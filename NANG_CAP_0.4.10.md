# SORAE MANAGER v0.4.10 Beta — tối ưu thao tác mobile

Bản vá từ v0.4.9.1 (bao gồm hotfix danh sách ca câu).

1. Báo cá: loại cá, số cá có nút +/−, trọng lượng cùng hàng với số cá; thời gian hiện tại 24 giờ mặc định, mở sửa khi cần; ghi chú/ảnh tùy chọn thu gọn.
2. Thêm dịch vụ: danh mục màu nhẹ, dòng sản phẩm ngắn, nút +/−, giỏ thu gọn, tổng tiền trên nút lưu.
3. Sửa giờ ca: ngày/giờ nhận và ngày/giờ hết ca thành hai nhóm; giờ HH:mm, hỗ trợ qua ngày, tính thời lượng, giữ lý do và chỉnh nhanh.
4. Tặng Rung/quà: chọn tiền hoặc hiện vật, nút mệnh giá bên cạnh khoản tiền, giữ xác nhận thực tế, ảnh tùy chọn, cấn trừ và tiền hồ phải trả.
5. Thưởng khuyên: loại cá và khuyên cùng hàng, lọc bảng thưởng theo nhóm/loại cá, số khuyên, tình trạng khuyên theo dõi tồn, cách trả; giữ ảnh mẫu nếu có và mục bổ sung.
6. Lật vợt: loại cá–giá, số cá–trọng lượng, liên kết báo cá–cách trả cùng hàng; giữ xác nhận hóa đơn và thưởng, thời gian có thể chỉnh.
7. Thanh toán/công nợ: mặc định hôm nay, hôm qua (thu gọn), mọi lượt còn đang câu kể cả ngày cũ. Phân trang trên máy chủ sau khi lọc ngày theo Việt Nam. Công nợ cũ vẫn tính tổng và truy cập qua bộ lọc Công nợ/tìm kiếm. Chọn nhiều chỉ lấy hóa đơn đang hiển thị; thu gọn nhóm bỏ chọn các dòng bị ẩn. Không tự trả ô khi thanh toán nhóm.
8. Hóa đơn ô: tóm tắt ngắn, thao tác 2×2 khi đủ bốn nút trên mobile; phân biệt thu giữ ô, thanh toán trả ô, trả ô ghi nợ và hủy lượt chưa thu. Xác nhận thao tác vẫn giữ nguyên.

Giữ nguyên bảng giá, phép tính thu/chi, quyền, các lệnh nghiệp vụ và cơ chế chống gửi trùng. Không có migration mới. Bộ lọc billing mới là tùy chọn, mặc định API cũ vẫn là all; giao diện Manager dùng recent khi không tìm kiếm hoặc lọc Công nợ.

## Kiểm tra
- 13 script Node mock/static và 16 quy tắc + 597 kiểm tra cấu trúc/syntax offline đạt (xem script).
- Có thêm request spec về lọc ngày và quyền; chưa chạy RSpec, Ruby/Rails/Ember thực tế.
- Browser fixture cũ chưa chạy vì môi trường thiếu Chromium của Playwright; chưa kiểm chứng trên iPhone/Safari thật.
- Sau rebuild cần thử báo cá, thêm dịch vụ, sửa giờ qua nửa đêm, lật vợt/khuyên, thưởng lớn hơn hóa đơn, chọn/bỏ chọn nhóm hôm qua, tìm nợ cũ và kiểm tra giữ ô.

## Cập nhật
Sao lưu Discourse trước. Nếu GitHub đang đúng bản 0.4.9.1 thì dùng patch-only, nếu không dùng full và ghi đè toàn bộ tệp tương ứng. Không tải ZIP lên repo thay nguồn; chép nội dung thư mục sorae-manager vào gốc repository.
Sau khi commit/push cả hai plugin nếu cập nhật cùng lúc:
```bash
cd /var/discourse
./launcher rebuild app
```
Kiểm tra phiên bản tại Thiết lập và thử trên thiết bị thật. Nếu cần quay lại, revert commit của cả hai repo tương ứng rồi rebuild.
