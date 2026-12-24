# SORAE MANAGER 0.2.0 Beta + SORAE TRỰC TIẾP 0.1.27 Beta

**Bản thử nghiệm tích hợp. Không triển khai trực tiếp vào production khi chưa có bản sao lưu và kiểm thử staging.** Hai thư mục plugin độc lập, không ghép repository hay database.

## Nâng cấp
- Cập nhật cả hai repo, ghi đè file trùng tên. Không thay đổi hoặc xóa migration đã phát hành.
- Sao lưu database và media (Discourse backup + kiểm tra bản sao ngoài máy chủ); đảm bảo GitHub chứa đúng phiên bản. 
- Sau khi hai repo được cập nhật, chạy từ thư mục Discourse Docker (thường là `/var/discourse`):
  ```bash
  cd /var/discourse
  ./launcher rebuild app
  ```
- Giữ các thiết lập đã bật: sorae_manager_enabled, sorae_giai_dau_bat. Đặt cả hai tên nhóm chủ hồ = chu-ho-cau.
- Thiết lập mới `sorae_giai_dau_manager_only` mặc định false. Kiểm thử đường dẫn /quan-ly-ho-cau/giai-dau?pond_id=ID, quyền và tính tiền trước; khi đạt mới bật true để trang công khai chỉ xem. Khi false, giữ giao diện Live cũ cho giải độc lập. Các chương trình mới tạo trong Manager vẫn dùng cơ chế ô liên kết.
- Không chạy migrate down để quay lại sau phát sinh tiền; migration ledger có chủ ý không rollback việc chuyển dữ liệu. Nếu cần ngừng chế độ chỉ xem, tắt manager_only. Nếu rollback code/schema thật sự, cần sao lưu dữ liệu hiện tại và lập kế hoạch restore có kiểm soát.

## Sử dụng
1. Chọn hồ, kích hoạt hồ, thiết lập 45 ô (hoặc số ô thật), ca câu và danh mục giá.
2. Vào Giải đấu → Tạo / điều hành giải đấu. Form Live sử dụng đúng pond_id và số ô của hồ; bảo toàn toàn bộ đường dẫn công khai, QR, TV, thể thức, giải thưởng, rung/quà của Live.
3. Vào Điều hành, chọn ô → Nhận ô → chọn ca, giải (nếu có), hình thức phí (chỉ giá ca/đã gồm hoặc thêm số tiền phí cụ thể). Khi nhận đánh dấu đã thanh toán nếu đúng thực tế; không mặc định đã trả.
4. Một lượt chỉ liên kết một giải. Với ô đang câu chưa liên kết bấm Liên kết giải. Chỉ nhận chương trình mở/đang chạy chưa hết giờ, cùng số ô, có thời gian giao với ca, và ô giải không đang được giữ bởi dữ liệu cũ. Không tự ghi đè ô cũ.
5. Nối ca, thêm dịch vụ, đổi ô (không cho đổi giữa lượt liên kết giải thi đấu), trả ô đều dùng Manager. Với lượt liên kết, nút Báo/cân cá mở bảng Live nội bộ đúng giải/ô để dùng luồng ảnh, cân, số lượng và xét giải sẵn có. Một lượt cá lưu ở Live và được Manager đọc qua visit_id; không tạo hai bản.
6. Khách thanh toán giữ ô, có thể thu từng phần; nối ca/thêm dịch vụ tiếp làm phát sinh số dư. Trả ô chưa thu phải xác nhận, ghi nợ; thu nợ trong Thu chi hoặc hóa đơn đóng. Thao tác thanh toán & trả ô thu phần còn lại. Không hỗ trợ số âm/hoàn tiền tự động. 
7. Thu chi tính thu theo ngày giao dịch (múi giờ VN), tiền ca/dịch vụ ở lượt đóng là chỉ tiêu khác; CSV phân riêng giao dịch thu và lượt đóng. Số tiền khách trả trước không bị cộng lại khi trả ô.
8. Khi bật chế độ chỉ xem: chủ hồ và Admin điều hành trong Manager; khách chỉ xem theo tùy chọn riêng tư. Quyền operator cũ không mở quyền quản lý tài chính; chỉ dùng giao diện/ quyền điều hành cũ khi tắt chế độ chỉ xem. Admin được quản lý tất cả hồ, chủ hồ chỉ hồ của mình.

## Bảo toàn dữ liệu & phạm vi Beta
- Migration mới backfill thanh toán cũ đã đóng thành giao dịch thu đúng ngày gốc, không xóa hóa đơn. Không sao chép khách/giá/tiền vào payload công khai.
- Chương trình cũ, lịch sử báo cá cũ, ô đã nhận trước nâng cấp vẫn nguyên trạng, KHÔNG tự gộp vào lượt câu Manager. Chương trình cũ có thể liên kết theo ô trống/lượt mới; đặt trước hiện lưu riêng trong Manager và chỉ chiếu ô Live khi check-in, chưa đồng bộ đặt ô hai chiều.
- Chưa tự gán một lượt cho nhiều giải cùng lúc, chưa có thanh toán điện tử, hoàn tiền, giải thưởng trả tiền/cấn trừ tự động, đối soát tiền giải riêng, phân quyền nhân viên trong Manager, hoặc chuyển toàn bộ ô cũ đang có người sang lượt mới. Surcharge theo số tiền nhập xác nhận, không tự đọc giá từ văn bản quảng bá.
- Báo cá muộn cho lượt đã liên kết cần giờ lên cá chính xác khi không thể xác định duy nhất lượt từ khoảng xác nhận. Với chương trình mới chưa liên kết ô, không tự tạo lượt hoặc bổ sung ô giả sau giờ kết thúc; các chương trình Live cũ tiếp tục chức năng bổ sung khi chế độ cũ.
- Tối đa 100 công nợ gần nhất hiển thị nhanh, có thể truy cập các khoản cũ theo báo cáo ngày đóng; giao dịch thu tiền 100 dòng gần nhất trong ngày, CSV xuất toàn bộ trong giới hạn 10.000.
- Không có kết nối SSH / GitHub production từ môi trường tạo bản này.

## Checklist bắt buộc trên staging
- Discourse build + migration 2 plugin; chạy request specs của từng plugin. Kiểm tra lần đầu chạy migration và số tiền thu cũ theo từng ngày; kiểm tra dữ liệu với snapshot trước.
- Admin ngoài nhóm được xem hồ; khách và chủ hồ khác không truy cập trực tiếp URL/API hồ; public JSON/TV không có khách/phiếu thu/visit_id. Kiểm tra private/link token.
- Tạo chương trình từ Manager, đúng ID hồ, trạng thái, sao chép, ảnh, QR/TV, privacy, rung, WinWin; test quyền owner/admin; kiểm tra giải cũ.
- Nhận ô 300.000, thu trước 300.000, thêm đồ 20.000, trả ô còn nợ, khách khác nhận ô, thu nợ 20.000; kiểm tra sổ thu theo hai ngày, gửi lặp request key không thu trùng; ngoại lệ/rollback.
- Nhận ô kèm giải, kiểm tra ô Live đã nhận; nối ca/ trả ô cập nhật Live, đổi ô bị chặn đối với giải thi đấu. Cân/báo cá 2 lần cùng key chỉ lưu 1; thử ảnh, cân chung và cá muộn; sửa/hủy bản ghi giữ đúng lượt. Thử đồng thời hai thiết bị.
- Test nhập tiếng Việt, giữ focus, IME, gõ liên tục, tuổi thọ timer trên desktop và iPhone; thử ô 45, 500; tab Giải đấu, back-navigation.
- Kiểm thử tĩnh có sẵn: `python script/check_static.py`, `node script/check_client.mjs`, `node script/check_input_focus.mjs` (Node hỗ trợ module .js hoặc chạy với package.json type module tạm). Kiểm tra tĩnh không thay thế Rails, PostgreSQL hoặc Ember rendering.
