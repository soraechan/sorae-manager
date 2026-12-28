# SORAE MANAGER v0.4.6 Beta — 28/12/2026

Nâng cấp từ **v0.4.5 Beta**. Giữ nguyên mã plugin SORAE TRỰC TIẾP và các nghiệp vụ điều hành, hóa đơn, công nợ, quản lý cá, lịch sử, tài chính và phân quyền ngoài phạm vi đã chốt.

## Nội dung thay đổi

| Hạng mục | Cập nhật |
|---|---|
| Sắp xếp & hiển thị | Hai nhóm Phân hệ / Nút điều hành; STT, icon, nền nhẹ, trạng thái hiện/ẩn, nút lên xuống, kéo thả bằng chuột, xem trước, hiện tất cả và mặc định theo nhóm. Lưu ngay sau phản hồi thành công của máy chủ. |
| Ẩn phân hệ | Lưu theo hồ, áp dụng chung cả tài khoản cùng quản lý; tách biệt công tắc nghiệp vụ. Điều hành và Thiết lập luôn giữ cho người có quyền; Thanh toán, Trả ô và Lịch sử không được ẩn qua cấu hình. Người không có quyền vẫn không thể sử dụng các chức năng này. |
| Khách quen | Thông tin trên, nút ở dưới với điện thoại; desktop thông tin trái, nút phải; nhóm nút 2 cột nếu có nợ, 3 nếu không nợ (màn hình ≤360px dùng 2 cột); màu nhóm khách, công nợ, icon. |
| Tab phân hệ | Một danh sách theo đúng thứ tự, tự xuống dòng khi thiếu chỗ; không kéo giãn hàng cuối, không có tab phụ. |
| Điều hành | Icon và màu chỉ tại tiêu đề, nhóm thao tác, thông tin giờ/cá, diễn biến cá, lịch đặt, hóa đơn và cấn trừ; không đổi lưới ô hoặc trạng thái màu ô. |
| Dịch vụ | Icon nhóm hàng (nước, đồ ăn, mồi, khác) và sản phẩm theo tên/nhóm, số dịch vụ trong nhóm, icon sửa; giữ nguyên dữ liệu, thao tác và màu nhóm hiện có. |
| Header / tổng quan | Chọn hồ trong header, menu Hồ mới/Tải lại; lưu hồ gần nhất theo ID tài khoản trên thiết bị, chỉ mở nếu còn trong danh sách được phép. Tổng quan mặc định mở ở Điều hành, thu gọn ở phân hệ khác. Chủ hồ có thể đặt Theo phân hệ / Luôn mở / Luôn thu gọn. Người có quyền xem đầy đủ có thể mở/thu gọn tạm thời. |
| Điều hành giải | Component Manager nhúng dùng cùng icon, màu nút và cấu hình ẩn/hiện; giữ callback báo/cân cá của Live. Không thay đổi quyền Live, và không đưa lật vợt/khuyên vào luồng cá liên kết giải để tránh ghi trùng. |

## API và dữ liệu

Không có migration mới. Thêm `hidden_nav` và `overview_mode` vào JSON module_settings hiện có. API cũ vẫn hoạt động; bổ sung `save_layout`, `save_overview_mode` chỉ dành cho chủ hồ/admin, qua command dùng revision và audit hiện hữu. Máy chủ kiểm tra danh sách đầy đủ, ID hợp lệ, không trùng, không ẩn mục lõi. API đọc giới hạn không mở thêm dữ liệu tài chính/khách hàng. API list thêm ID của chính tài khoản đăng nhập để tách lựa chọn hồ cục bộ. Không đổi bảng nghiệp vụ hay dữ liệu lịch sử.

## Kiểm thử

- PASS: 9 script Node (040, 041, 042, 043, 0441, 045, 046, client, input_focus).
- PASS: 454 kiểm tra cấu trúc/cú pháp JS, YAML, template block và kết nối source; 16 bất biến 044.
- RSpec request cho quyền, cấu hình chung, tách hồ, dữ liệu read giới hạn và mục bắt buộc đã bổ sung; **chưa chạy** vì không có Ruby/Rails/Discourse.
- Browser fixture kiểm tra bố cục 320/390/768/1280 px sáng/tối có trong script/check_layout_046.cjs; **chưa chạy thành công** vì không có Chromium executable. Đây cũng không thay thế kiểm thử giao diện Ember thực tế.
- Chưa xác minh 205 hạng mục lịch sử toàn bộ end-to-end. Chưa rebuild, chưa đẩy GitHub, chưa triển khai production.

## Cập nhật

1. Sao lưu dữ liệu, giữ nguyên repo cũ v0.4.5 và plugin Live. Patch-only chỉ chép đè đúng v0.4.5; Full ZIP dùng khi cập nhật cả repo.
2. Commit + push vào đúng nhánh GitHub mà app.yml đang clone. Không thay đổi repo Live.
3. SSH: `cd /var/discourse && ./launcher rebuild app`.
4. SSH: `./launcher enter app`, rồi `grep '^# version:' /var/www/discourse/plugins/sorae-manager/plugin.rb` phải thấy 0.4.6; `exit`.
5. Hard refresh trình duyệt. Kiểm tra Thiết lập → Sắp xếp & hiển thị, chủ hồ và một tài khoản chia sẻ quyền, ẩn/hiện và reset theo nhóm, chuyển hồ/tab, giao diện điện thoại sáng/tối, luồng báo/cân/thu tiền và điều hành giải trên hồ thử nghiệm.

## Phạm vi chưa thay đổi

Không sửa giao diện công khai Live, form cân cá gốc Live, hoặc logic tính giải/lật vợt/khuyên của cá liên kết giải. Không cấp quyền mới cho tài khoản được chia sẻ. Bản này chỉ đồng bộ giao diện của phần điều hành Manager được nhúng vào giải. Chạy kiểm thử staging trước khi sử dụng với dữ liệu thật.
