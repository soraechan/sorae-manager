# SORAE MANAGER v0.4.5 Beta — 28/12/2026
Nền: v0.4.4.1 Beta Full ZIP. Chỉ cập nhật plugin sorae-manager; không chép đè SORAE TRỰC TIẾP. Không triển khai production từ phiên làm việc này.

## Các hạng mục của đợt cập nhật
| Hạng mục | Nội dung trong mã nguồn |
|---|---|
| H1 | Tạo hồ với số ô (1–500), nhắc trước (mặc định 30 phút), xem thông tin trước khi xác nhận. Tạo hồ và profile trong cùng một giao dịch; retry không ghi đè profile đã có. Sửa thông tin và số ô tại Thiết lập. |
| H2/H4/H5/H8/H13 | Danh mục cá tập trung tại Thiết lập, nhóm chép/trắm cỏ/trắm đen/khác, trạng thái sử dụng, đơn vị con/kg. Báo cá tùy chọn loại, ghi tên khác hoặc không ghi loại; loại đã thêm dùng lại cho phiếu cá, quản lý tồn, bảng thưởng của Manager. Giá vẫn nằm trong Quản lý cá. Bổ sung nhập kg trong báo cá, bồi cá, đối soát và xử lý cá. Không hiển thị tồn 0 giả khi chưa đối soát. |
| H3 | Diễn biến hôm nay cộng cả báo cá đơn giản và báo cá có nhật ký tồn; loại trừ catch đã liên kết movement, bỏ lượt hủy. Giữ nguyên công thức tồn và sổ tiền. Tổng theo loại; số con với trắm đen, kg đã cân với loại khác, ghi rõ chưa cân. |
| H6 | 5 mục thiết lập: thông tin & giá ca, danh mục cá, bật/tắt, sắp xếp/hiển thị, chia sẻ. 20 chức năng chia 4 nhóm có tìm kiếm; hiển thị xem trước nút. |
| H7 | Dùng thứ tự và cấu hình hiện/ẩn chung cho bảng điều hành Manager được nhúng trong Giải đấu. Thêm Rung/quà ngoài giải theo nghiệp vụ Manager; báo/cân cá tính giải vẫn đi luồng Live, không ghi trùng. |
| H9 | Ẩn/hiện riêng từng nút thao tác, áp dụng chung hồ và tài khoản đồng quản lý. Thanh toán, trả ô, lịch sử không thể ẩn ở cấu hình nút (vẫn chịu quyền và điều kiện nghiệp vụ). |
| H10 | 5 mẫu quyền cấp theo tên, xem chi tiết, sửa tùy chỉnh, tối đa 10. Level 1 báo cá; 2 điều hành ô; 3 thu ngân ô đang mở; 4 quản lý và xem toàn bộ báo cáo; 5 toàn bộ nghiệp vụ được chia sẻ. Level 2/3 không có báo cáo tài chính tổng hợp; Level 3 chỉ nhận dữ liệu hóa đơn đang mở. Level 4/5 được xem toàn bộ tài chính/khách hàng, cần chủ hồ cân nhắc. Quyền tài khoản đã cấp trước đây không tự chuyển level. Chỉ chủ hồ quản lý quyền, bảng giá, cấu hình và quyền xóa hồ; không chuyển quyền Live. |
| H11 | Nhóm ca riêng, màu nhóm, thêm/sửa, sắp xếp nhóm và ca, lọc đang bán/ngừng bán, ghép sửa tên/địa chỉ/số ô. Giá đã ghi vào hóa đơn không đổi. |
| H12 | Danh sách giải trong Manager có tìm kiếm, lọc trạng thái, mới/cũ, 10 giải/trang, số ô nhận, sao chép link, điều hành, thu chi. |
| H14 | Không làm — người dùng bỏ yêu cầu đổi sơ đồ ô câu. |
| H15 | Tab Manager có biểu tượng, màu nhẹ theo chức năng, tab đang chọn nổi bật; CSS dạng bổ sung riêng. |
 
## Giới hạn cần xác nhận
- Không sửa plugin Live nên chưa thay đổi danh mục loại cá trong form cân giải gốc của Live, hoặc đưa lật vợt/khuyên thành thao tác trực tiếp tính giải. Các mục này cần hợp đồng tích hợp riêng để không tính cá/thưởng hai lần. Không mở thêm quyền Live cho thành viên Manager.
- Danh sách giải lọc/phân trang trên tối đa 100 chương trình API đang trả về. Chưa bổ sung QR, sao chép giải, lịch sử server pagination mới hay kéo-thả. Sắp xếp sử dụng nút lên/xuống.
- Level 5 không được chỉnh bảng giá/cấu hình hoặc cấp quyền; đây là ranh giới chủ hồ được bảo toàn. Level 2/3 thao tác giới hạn vào ô đang hoạt động của Manager. Danh mục giá, khách hàng và công nợ toàn hồ không cấp tự động cho Level 2/3.
- Nhật ký tồn cá vẫn là nhật ký movement như trước; báo cá thường được đưa vào tổng hợp diễn biến nhưng không biến thành movement tồn tự động. Các số liệu tồn chưa đối soát không được suy đoán. Các bản ghi lịch sử không có ID loại cá được đối chiếu theo tên giống nhau nếu có, không backfill đoán.
- Chưa thực hiện kiểm thử UI trên trình duyệt thật, Rails/RSpec hoặc rebuild vì workspace chỉ có Node/Python, không có Ruby, PostgreSQL, Discourse/runtime Ember. Không khẳng định đã kiểm chứng 205 mục lịch sử end-to-end. Cần kiểm thử staging trước production.

## Cấu trúc
Migration mới 20261228000009: thêm trạng thái, nhóm cá, ID loại cá tùy chọn vào báo cá. Không đổi schema Live. Các thiết lập nhóm ca và ẩn nút lưu trong JSON cấu hình profile sẵn có. Không sửa file Live. CSS cũ giữ nguyên từng byte; phần thêm cuối tệp chỉ áp vào nav/settings/events/fish. Các thay đổi Permission/API mới được kiểm tra ở máy chủ, không chỉ UI.

## Kiểm thử offline
- PASS script/check_static.py: 447 kiểm tra cấu trúc, phân tích cú pháp JavaScript, YAML, nối operation với API, biểu mẫu và migration; không phải kiểm tra Ruby hay Ember compile.
- PASS script/check_044.py: 16 bất biến source.
- PASS toàn bộ 8 script *.mjs: 040, 041, 042, 043, 0441, 045, client, input_focus. Test 045 kiểm tra 5 mục thiết lập, 20 toggle, icon, ẩn nút lõi không được, mẫu quyền & tùy chỉnh, danh mục, kg, nhóm giá, lọc và phân trang. 
- Đã thêm 4 RSpec request (tạo hồ, quyền ẩn nút, danh mục/diễn biến, scope level 2/3); CHƯA CHẠY. 
- Kiểm tra Full ZIP, Patch-only và so khớp nội dung khi áp patch trên đúng full 0.4.4.1.

## Cập nhật qua SSH
1. Sao lưu dữ liệu Discourse và giữ bản v0.4.4.1.
2. Giải nén Full hoặc chép đè các file Patch-only vào **đúng repo sorae-manager v0.4.4.1**, giữ nguyên cấu trúc thư mục sorae-manager; không thay plugin Live. Commit/push repo mà app.yml đang clone. Patch chỉ áp lên đúng 0.4.4.1; không áp lên 0.4.4 hoặc cũ hơn.
3. SSH: `cd /var/discourse && ./launcher rebuild app`.
4. Kiểm tra plugin: `./launcher enter app`, sau đó `grep '^# version:' /var/www/discourse/plugins/sorae-manager/plugin.rb` (phải là 0.4.5). Thoát bằng exit. 
5. Tải lại trình duyệt, mở Thiết lập. Cần thấy 5 mục và dòng v0.4.5 Beta. Thử trên hồ kiểm thử, chủ hồ + tài khoản level 1/2/3; kiểm tra cá chưa cân, nhóm cá, đổi đơn vị, số ô, giao dịch thu/chi/công nợ, và giao diện sáng/tối trước khi dùng dữ liệu thật.
