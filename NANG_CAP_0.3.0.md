# SORAE MANAGER 0.3.0 Beta + SORAE TRỰC TIẾP 0.1.28 Beta

## Kiến trúc và cài đặt
Hai plugin độc lập, dùng chung ID hồ, chương trình, ô và lượt câu liên kết. Manager là nơi thao tác; Trực tiếp giữ URL công khai, QR, TV và dữ liệu kết quả. Bộ xử lý chương trình, ảnh, thể thức, cân cá, báo số lượng, trao giải, Rung và WinWin được tái sử dụng trong giao diện Manager; không tạo bộ chấm giải thứ hai.
- Cập nhật đồng thời hai repository GitHub theo hai thư mục trong bản ZIP đầy đủ (bản patch chỉ dành cho cặp 0.2.0 / 0.1.27). Không xóa migration cũ.
- Sao lưu dữ liệu, media, cấu hình app.yml và mã nguồn trước khi thử. Thử trên staging cùng phiên bản Discourse production. Sau khi đạt mới cập nhật production.
- Kiểm tra site settings sorae_manager_enabled và sorae_giai_dau_bat đã bật, tên nhóm chủ hồ là chu-ho-cau. Khi Manager đã hoạt động ổn định, đặt sorae_giai_dau_manager_only = true (phiên bản này mặc định true nhưng cấu hình đã lưu có thể giữ giá trị cũ).
- Cập nhật hai repository trước, sau đó trên SSH chạy:
  ```bash
  cd /var/discourse
  ./launcher rebuild app
  ```
- Không hạ migration hoặc xóa dữ liệu khi rollback; tắt manager_only nếu cần phục hồi giao diện điều hành Live, sao lưu trạng thái hiện tại trước khi phục hồi mã/database.

## Quy trình nghiệp vụ
1. Chủ hồ chọn/tạo hồ, cấu hình số ô, ca theo giờ, bảng giá và nhóm khách quen.
2. Trong Giải đấu, tạo/chỉnh sửa/sao chép chương trình; thiết lập điều lệ, giải thưởng, quyền công khai, Rung/WinWin, nhận đăng ký, sơ đồ ô và kết quả như giao diện Live dùng chung. Điều hành, chia sẻ QR/link/TV từ Manager. Khi manager_only bật, khách chỉ theo dõi; chủ hồ hoặc Admin mới thao tác. Đăng ký/thu hồi đăng ký được chủ hồ xử lý trong Manager (không có đăng ký tự phục vụ công khai ở chế độ này).
3. Trong Đối soát, chọn chương trình, lưu chính sách phí: đã gồm trong giá ca, không có phí bổ sung, hoặc có phụ phí giải và số tiền. Có thể đặt ngân sách theo chương trình. Giá ca và dịch vụ vẫn theo bảng giá hồ, đơn giá ghi vào hóa đơn không đổi theo sửa bảng giá sau này.
4. Nhận ô/đặt trước gắn chương trình, đổi vị trí đặt trước, nối ca, sửa giờ, thêm dịch vụ, báo/cân cá, trả ô. Giải đấu có thể hạn chế đổi ô giữa lượt; đặt trước được đồng bộ cho chương trình hỗ trợ giao thức 2. Một lượt chỉ gắn một chương trình. Chương trình thi đấu có đăng ký/bốc thăm sử dụng chức năng đăng ký/bốc thăm cũ; liên kết tài chính theo ô sau khi xếp ô.
5. Có thể thu tiền trước, từng phần hoặc cuối ca. Trả ô không đồng nghĩa đã thu tiền. Công nợ được theo dõi cả khi khách đã ra về. Các báo cá không có lượt liên kết được rà soát; liên kết lượt đã đóng theo đúng ô và khoảng thời gian thực, không tự sinh hóa đơn hay thêm phí.
6. Đối soát theo toàn hồ hoặc từng chương trình; ngày từ/đến theo múi giờ Việt Nam. Ghi nhận tài trợ/thu khác khi nhận tiền; chi cá, nhập hàng, công, điện nước, tổ chức, thưởng, Rung và quà khi phát sinh thực tế. Có thể sử dụng tham chiếu trao giải/giao quà của Live để tránh hạch toán trùng. Chi thưởng bằng tiền hoặc cấn trừ hóa đơn; không ghi thêm phiếu thu giả. Không tự chuyển tiền khi bấm trao giải.
7. Báo cáo/CSV: chỉ tiêu hóa đơn là tổng giá trị hiện tại; giao dịch tiền mặt/chuyển khoản và thu/chi được lọc theo ngày thực thu/chi. Báo cáo riêng giải là lát cắt cùng sổ, không cộng lần hai vào tổng hồ. Thu khách + thu khác - chi tiền thực = dòng tiền thuần, không phải lợi nhuận kế toán. Giá trị chi thưởng gồm cả cấn trừ. Ví dụ hóa đơn 370.000, khách thu 200.000, thưởng cấn 50.000 còn nợ 120.000; thưởng 80.000 gồm cấn 50.000 và chi tiền 30.000, không ghi nhận 80.000 chi tiền.
8. Thông tin khách hàng, giá, thu chi chỉ có trong Manager. Admin quản lý mọi hồ; chủ hồ chỉ hồ mình. Quyền cộng tác viên cũ không mặc nhiên được xem tài chính hoặc vận hành Manager. Không có thanh toán điện tử, hoàn tiền tự động, phân quyền thu ngân riêng, quản lý giá vốn tồn kho hay sổ kế toán thuế.
9. Các giải/lượt/ô Live cũ không tự gộp vào lịch sử kinh doanh. Kiểm tra các giải đang chạy và ô đã đặt trước. Không tự sửa lịch sử tiền. Dữ liệu quá khứ chỉ đối soát qua liên kết xác minh hoặc bút toán thực tế.

## Kiểm thử trước production
Các kiểm tra cấu trúc và client ngoại tuyến đi kèm đã chạy; không có runtime Discourse/Rails/Ember tại môi trường tạo mã. Các request specs mới cần chạy trong staging, không được xem như đã pass.
- Build, migration, kiểm tra tổng thu chi trước/sau nâng cấp; kiểm thử migration lần đầu và bản có dữ liệu cũ.
- Quyền: Admin ngoài nhóm, chủ hồ A và B, khách thường, khách chưa đăng nhập; kiểm tra truy cập trực tiếp API, private program/token, QR/TV không lộ thông tin khách, tài chính.
- Tạo/copy giải, đăng ký và bốc thăm, đặt và đổi ô, nhận/nối/trả ô, báo/cân cá/ảnh, cân muộn, hủy/sửa, trao giải, Rung và WinWin. Test điện thoại, bộ gõ tiếng Việt, tìm kiếm, nhập nhiều ký tự, reload và thao tác hai thiết bị.
- Giá ca 300.000 + phụ phí 50.000 + dịch vụ 20.000; thu trước 200.000, thưởng 80.000 (cấn 50.000, chi tiền 30.000), tài trợ 150.000. Công nợ 120.000, tiền thực thu gồm tài trợ 350.000, dòng tiền thuần 320.000. Gửi lại request và tham chiếu thưởng không được nhân đôi. Thử hủy bút toán thưởng và thu nợ ở ngày khác.
- Đối chiếu CSV toàn hồ với từng giải, kiểm tra bộ lọc ngày và số trang. Kiểm tra số lượt câu và cá không liên kết. Kiểm soát tất cả dữ liệu mẫu trước khi cho người dùng thật truy cập.
