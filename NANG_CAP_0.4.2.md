# SORAE MANAGER v0.4.2 Beta — cập nhật có giới hạn phạm vi

Bản nền: mã nguồn đầy đủ SORAE MANAGER v0.4.1 (thư mục update-041). Không chỉnh sửa SORAE TRỰC TIẾP, schema DB, cấu hình nhóm/quyền, giá ca, tồn cá, nghiệp vụ đặt ô, báo/cân cá, đổi/nối ca, tính giải, hoàn cọc, điều chỉnh khách/nợ, công thức thu chi hoặc snapshot chốt sổ. Không có migration mới.

## 54 hạng mục theo nhóm đã chốt

| Hạng mục | Nội dung |
|---|---|
| 1–4 | Màu nút thao tác điều hành theo nghiệp vụ, hai theme sáng/tối, đồng bộ kích cỡ và hiển thị trực tiếp các nút kết thúc lượt (không ẩn trong chi tiết). |
| 5 | Nút Trả ô chưa thanh toán riêng. Xác nhận khách ra về, giữ đúng số dư hóa đơn và giải phóng ô, không ghi thực thu. Dùng cùng nghiệp vụ trả ô hiện có. |
| 6–12 | Popup trả ô hàng loạt: lưới toàn bộ ô thực tế; chọn ô thường đang câu/sắp hết/hết ca; loại ô trống/đặt trước/ô được giữ bởi chương trình; chọn nhanh hết ca đã thu đủ, toàn bộ hết ca, mọi ô có khách đủ điều kiện; bỏ chọn; số ô đã chọn, đã thu đủ, nợ; xác nhận khách thực sự ra về và xác nhận giữ công nợ khi cần. |
| 13–18 | Màu thẻ thống kê và giá trị, bộ lọc Hôm nay/7 ngày/30 ngày/Tháng này, Xem báo cáo/Chốt sổ/Lọc, tiêu đề và lịch sử; tương thích sáng/tối. |
| 19–24 | Màu thẻ đối soát tài chính, ghi thu/chi, xem đối soát/CSV, thu tiền/thưởng-cấn, hàng hóa đơn dễ đọc; sáng/tối. |
| 25–30 | Màu tổng công nợ, nhóm khách hiện có, thêm/sửa/thu nợ/lịch sử, số lượt và số đã thu, responsive; không bổ sung hạng thành viên mới. |
| 31–36 | Màu báo cáo, thanh biểu đồ dịch vụ bán nhiều và ô sử dụng nhiều; số và thứ tự gốc giữ nguyên; biểu đồ chuẩn hóa theo giá trị lớn nhất của mỗi nhóm, nếu toàn bộ bằng 0 thì thanh = 0; lịch sử cá, dòng tiền, lịch sử; sáng/tối. |
| 37–42 | Chốt sổ: tiêu đề xanh lá, thẻ số liệu theo ý nghĩa, nút xem trước xanh dương, cảnh báo ô mở/nợ vàng cam, xác nhận xanh lá và vô hiệu khi chưa xem trước/xác nhận; sáng/tối. |
| 43–54 | Danh sách hóa đơn dưới điều hành, tổng còn thu, lọc/tìm, thu nhanh giữ ô, chọn nhiều hóa đơn, người trả hộ tùy chọn mặc định không ghi tên, thu đủ/từng phần, thu nợ đã trả ô, thu ca hiện tại và nợ cũ cùng lúc, chi tiết/lịch sử thực thu, cùng sổ dữ liệu đối soát/thu chi/thống kê/chốt sổ, màu sáng/tối. |

## Sử dụng

- **Điều hành → Thanh toán & công nợ**: mặc định Tất cả, ưu tiên còn phải thu. Tìm tên/điện thoại/số ô hoặc #mã hóa đơn; bấm Tìm. Bộ lọc và tổng số hóa đơn hiển thị độc lập. Các thẻ tổng tiền luôn tính toàn hồ, không chỉ trang đang xem.
- Mỗi trang tối đa 50 hóa đơn. Có thể chọn tất cả khoản chưa thu trên trang, hoặc chọn từng dòng. Chuyển trang/bộ lọc sẽ bỏ chọn để tránh nhầm hóa đơn. Giao dịch tối đa 50 hóa đơn; không tự chọn nợ ngoài trang.
- Thu tiền / Thu nợ mở cùng cửa sổ. Mặc định thu đủ từng hóa đơn và người khác / không ghi tên; sửa số tiền riêng cho từng hóa đơn nếu thu một phần. Có thể chọn tên một cần thủ đang câu hoặc một hóa đơn đã chọn làm người thanh toán hộ. Người trả hộ không trở thành chủ hóa đơn. Chỉ xác nhận sau khi thực nhận tiền.
- Các lượt đang câu giữ nguyên trạng thái sau thu; các lượt đã trả ô chỉ tất toán khi hết dư nợ. Nợ theo mã lượt chứ không theo số ô. Nợ bổ sung thủ công ngoài hóa đơn vẫn được ghi riêng, có nút mở tab Khách quen để thu theo nghiệp vụ gốc; không cộng lặp vào tổng nợ lượt câu. 
- Mỗi khoản thu tạo bản ghi Payment cho hóa đơn tương ứng, trong một transaction và một Event kiểm toán chung chứa số thực thu/phân bổ/người thực hiện. Không tạo Income song song. Báo cáo hiện tại đọc cùng các bản ghi nên không cần đổi công thức. Chốt sổ đã lưu là snapshot cũ, không bị viết lại; thu nợ sau đó tính ở ngày thực thu.
- **Trả ô hàng loạt**: ô trong giải/đang liên kết chương trình không được chọn. Xác nhận khách đã ra về, xác nhận giữ nợ nếu có. Không tự thu tiền. Giữ toàn bộ hoá đơn và lịch sử. Nút trả ô cũ/khách thanh toán giữ ô cũ vẫn có.
- Khi dữ liệu thay đổi ở thiết bị khác, tải lại và đối chiếu trước khi thu. Nếu kết nối không rõ kết quả, nút Gửi lại cùng yêu cầu dùng cùng request key; không bấm thu mới khi chưa kiểm tra. 

## Phạm vi kỹ thuật

- Mã sản xuất thay đổi 8 tệp:
  - plugin.rb (chỉ tăng version)
  - config/routes.rb, app/controllers/sorae_manager/manager_controller.rb (2 GET mới, cùng bảo vệ quyền/hồ)
  - lib/sorae_manager/presenter.rb (2 phương thức đọc hóa đơn, không đổi state/report cũ)
  - lib/sorae_manager/operations.rb (hai lệnh mới batch_pay/release_unpaid; không đổi pay, collect!, release, checkout)
  - lib/sorae_manager/business_operations.rb (chỉ batch_release)
  - assets/javascripts/discourse/components/sorae-manager.gjs (UI và logic mới, màu ở vùng yêu cầu)
  - assets/stylesheets/sorae-manager.scss (append CSS được giới hạn trong Manager)
- Lệnh batch_pay xác thực tất cả các dòng trước khi thu, không cho trùng mã, không thu vượt số dư, bắt buộc số dư khớp snapshot. Dùng quyền, profile lock, revision, request key, Event và transaction đã có. Lệnh trả hàng loạt giữ guard liên kết chương trình và ô được giữ trong giải. Các chức năng cũ ngoài phạm vi không được đổi chủ động.
- Phần danh sách thu tiền chỉ hiển thị Manager độc lập, không chèn vào trang SORAE TRỰC TIẾP. CSS dùng nền/chữ theme Discourse, không thay đổi theme toàn diễn đàn.

## Kiểm tra

Đã chạy trên bản nền 0.4.1 trước khi sửa, sau đó chạy lại trên bản 0.4.2:
- python3 script/check_static.py (298 kiểm tra cấu trúc/cú pháp JS đã bóc template, lớp quyền, khóa, migration; không phải compiler Ember/Rails)
- node script/check_040.mjs
- node script/check_041.mjs (chỉ điều chỉnh kỳ vọng bulk vì cho phép ô đang câu thường; vẫn kiểm tra loại ô giải)
- node script/check_042.mjs (trả hàng loạt, công nợ và chọn dòng, tính tiền nhóm/một phần, người trả mặc định, payload, revision, biểu đồ, vị trí bảng)
- node script/check_client.mjs
- node script/check_input_focus.mjs (28 form, 88 trường cũ; khóa ổn định, nháp, timer; không thay thế test IME trên DOM)
- Đã bổ sung request specs Rails cho thu nhóm/thu nợ, trả ô còn nợ, kiểm tra quyền, tình trạng stale, chống lặp request, dữ liệu đối soát và bảo vệ ô giải. **Chưa chạy request specs vì không có Ruby/Rails/Discourse trong môi trường này. Chưa biên dịch/kiểm tra giao diện Ember thật hay thử trên Sorae.vn.**

## Cài đặt an toàn

- Nếu đang chạy chính xác v0.4.1, dùng patch-only: ZIP có thư mục gốc sorae-manager; chép đè đúng tệp vào repository sorae-manager. Không xóa các tệp khác. Nếu cần bộ nguồn đầy đủ, dùng Full ZIP. Không dùng patch thay cho full nếu bản nền thiếu tệp.
- Backup cơ sở dữ liệu và giữ bản plugin đang chạy. Kiểm tra diff trước khi commit/rebuild. Dùng môi trường staging Discourse cùng phiên bản SORAE TRỰC TIẾP hiện tại, chạy request specs, thử iPhone/desktop/theme sáng/tối, thử ô thường, ô liên kết giải, thanh toán một phần/multiple, khách mới ở ô cũ và kiểm tra thu chi/chốt sổ. Chỉ đưa lên production khi đạt.
- Hoàn tác code bằng bản nền v0.4.1 nếu cần, lưu ý không xóa giao dịch đã thu thật (cùng schema và sổ Payment hiện có); đối chiếu nhật ký.
