# SORAE MANAGER v0.4.8 Beta — bản cập nhật và kiểm thử

Ngày 28/12/2026. Nền chính xác: v0.4.7 Beta Full. Chỉ sửa plugin Manager, không sửa mã nguồn SORAE TRỰC TIẾP. Không xóa file cũ. Bản Beta chưa chạy trên Discourse thực tế.

## Phạm vi bản cập nhật

| # | Yêu cầu | Nội dung và giới hạn |
|---|---|---|
| 1 | Diễn biến cá hôm nay | Tổng hợp theo loại, dòng gọn có màu và icon, số ô, tên khách nếu có, giờ 24h, loại/số lượng/kg, nút sửa. 5 dòng ban đầu, tối đa 100 dòng chi tiết mới nhất, tổng hợp cả ngày. Đính chính có lý do, nhật ký giữ bản gốc. Chặn sửa dữ liệu đã xử lý tồn/thưởng hoặc thuộc Live để tránh lệch báo cáo; có thể sửa ghi chú phù hợp. |
| 2 | Tổng quan | Mặc định 4 ô: đã thu hôm nay, đang câu, chưa thu, sắp/đã hết ca. Các nhóm mở rộng ẩn mặc định. Người đã chọn rõ chế độ luôn mở trước đây không bị tự đổi thiết lập. Hai cột trên điện thoại. |
| 3 | Rung vượt tiền câu | Cấn tối đa số tiền cần thu. Phần dư ghi “Hồ phải trả khách”. Khi đã thanh toán, toàn bộ tiền rung có thể ghi phải trả hoặc trao ngay. Dòng thưởng xuất hiện dưới dịch vụ và trong chi tiết hóa đơn; còn phải trả theo dõi cả sau trả ô. Thực chi chỉ khi trả thật; không ghi nhận hai lần. Giữ luồng trả ngay cũ với lượt có liên kết giải. |
| 4 | Giao diện quản lý cá | Màu, icon, bố cục thẻ và nút theo từng chức năng. Giữ nghiệp vụ mua/bán, lịch sử và công nợ cũ. |
| 5 | Nhật ký thao tác | Tên thao tác tiếng Việt, người thực hiện, giờ, đối tượng, số tiền và các thay đổi đã biết; nhóm theo ngày; lọc loại thao tác, người dùng, từ khóa; phân trang máy chủ. Dữ liệu cũ thiếu thông tin vẫn hiển thị thiếu, không tự suy ra. |
| 6 | Danh mục/nhóm | STT, icon, màu, số lượng, trạng thái; thu/mở nhóm và nút thêm ngay theo nhóm. Không đổi đơn vị sản phẩm hay giá đã lưu. |
| 7 | Cân cá | Bỏ nút Cân cá riêng trong điều hành Manager; Báo cá vẫn nhập số con, kg tùy chọn, chỉnh giờ. Không xóa nghiệp vụ cân/ghi nhận trọng lượng hoặc nút riêng của Live. |
| 8 | Lật vợt và khuyên | Bảng giá tách theo loại cá, chỉ hiển thị lựa chọn phù hợp loại cá và thời điểm, kể cả ngày bồi; một giá phù hợp thì chọn tự động, nhiều giá thì chọn; giữ quy tắc khuyên chung đã thiết lập. Cấn trừ, hiện vật, phải trả và quyền sửa giá vẫn dùng kiểm tra máy chủ. |
| 9 | Bồi và đối soát tồn | Phân biệt bồi từ ngoài và chuyển kho, trạng thái tồn trước/sau, cá trong hồ/tráng, lịch sử, thẻ thống kê. Trắm đen theo số con; loại khác theo kg theo thiết lập hiện có. Không tự chuyển đổi hồi tố dữ liệu tồn. |
| 10 | Tài chính | Tiền dấu phẩy phân cách hàng nghìn, không phần lẻ. Thu/chi và giao dịch có người thực hiện; lọc/số liệu người thực hiện trong đối soát, CSV. Dữ liệu cũ chỉ điền người khi có nhật ký đối chiếu duy nhất; không gán bừa nhân viên. Ảnh tùy chọn cho thanh toán, chụp/chọn ảnh; gắn vào giao dịch mới, kiểm tra quyền xem. |
| 11 | Thanh toán nhiều ô | Nút thanh toán đặt phía trên danh sách, thanh công cụ bám khi cuộn trong vùng hỗ trợ, số ô đã chọn. Giữ xác nhận và bảo vệ chống thanh toán trùng cũ. |

### Lưu ý chứng từ, tài chính và quyền

- Ảnh tiếp tục dùng kho riêng của Manager trong DB, không chuyển sang R2. Tối đa 3 ảnh, giới hạn ảnh gốc 5 MB/ảnh và nén JPEG khoảng 165 KB/ảnh như bản trước. Cần theo dõi dung lượng DB/backup. Ảnh cũ còn trong nhật ký; không tự gắn lại vào các dòng thu chi nếu không có liên kết chắc chắn.
- Migration 20261228000011 bổ sung cột ảnh, người giao dịch và hỗ trợ thưởng rung trả sau; không xóa dữ liệu cũ. Đối soát theo người không làm đổi tổng tài chính toàn hồ. Giữ phân quyền và công tắc chức năng theo hồ.
- Không tự chuyển cá đã báo sang nghiệp vụ tồn đã xử lý. Không mở rộng công khai dữ liệu quản lý hồ. Không thay đổi thiết lập khác của chủ hồ.
- Bản này không sửa SORAE TRỰC TIẾP. Thiết lập, các ca, công nợ, dữ liệu lịch sử cũ vẫn dùng luồng cũ ngoài các chỗ đã mô tả.

## Cài đặt bằng SSH

1. Sao lưu database + uploads, giữ bản v0.4.7 và thử trên môi trường staging. Không dùng dữ liệu tài chính thật trước khi kiểm thử.
2. Full ZIP: cập nhật đúng repository Manager từ thư mục sorae-manager/. Patch-only: chép đè theo đường dẫn vào đúng bản v0.4.7; không cài như plugin độc lập. Không đụng repository Live. Commit/push lên nhánh được cấu hình trong containers/app.yml.
3. Kết nối SSH:
   ```bash
   cd /var/discourse
   ./launcher rebuild app
   ```
4. Sau rebuild thành công:
   ```bash
   ./launcher enter app
   grep '^# version:' /var/www/discourse/plugins/sorae-manager/plugin.rb
   exit
   ```
   Kỳ vọng: # version: 0.4.8. Tải lại trình duyệt, kiểm tra version trong Thiết lập. Kiểm tra log migration nếu thất bại.
5. Không chỉ hạ mã nguồn sau khi đã ghi giao dịch mới với schema mới. Khi lỗi, dừng nhập giao dịch, giữ log và sao lưu; đánh giá dữ liệu trước khi phục hồi.

## Kiểm thử bắt buộc trên staging

- Nhận ô có/không tên, báo cá không cân/đã cân, sửa cá ở lượt hiện tại và lượt cũ, đối chiếu tổng ngày và giờ 24h. Thử sửa cá đã lật vợt/nhận thưởng để xác minh bảo vệ.
- Ví dụ ca 250,000đ, rung 350,000đ: cấn 250,000đ, còn phải trả 100,000đ; khi trả 100,000đ chỉ ghi một khoản thực chi 100,000đ. Ca đã trả đủ: toàn bộ rung là phải trả khách hoặc chi ngay. Thử sau trả ô, trả nhiều lần, chống gửi lặp và đối chiếu công nợ.
- Chọn chép/trắm đen, loại khuyên tiền/hiện vật, thử giá theo ngày bồi và giờ; thả lại không giảm tồn, không có giá thì không áp giá sai.
- Bồi từ ngoài/chuyển tráng, kiểm tra cả số con và kg, tồn trước/sau, lịch sử, báo cáo.
- Ảnh thanh toán có/không ảnh, chọn ảnh và camera trên iOS/Android; thử truy cập ảnh bằng hồ/tài khoản không có quyền. Kiểm tra avatar, ảnh cũ, giới hạn ảnh; thử đầy đủ tài khoản chia sẻ và toggle chung.
- Thanh toán hàng loạt 1/nhiều ô, đổi số chọn khi cuộn, xác nhận thu, hóa đơn, chốt sổ và CSV; so tổng theo nhân viên với toàn hồ. Thử các thao tác cũ: dịch vụ, đổi ô, nối ca, trả ô, đặt ô, công nợ, mua/bán cá, giải đấu.
- Sáng/tối, 320/390/768/1280px, trình duyệt desktop và điện thoại. Kiểm tra thanh sticky và nội dung không che hàng dữ liệu.
- Nếu có staging Discourse test database: chạy RSpec của plugin và kiểm tra toàn bộ các endpoint. Không chạy chế độ test hoặc reset DB trên production.

## Trạng thái kiểm thử offline

11 nhóm kiểm tra Node chạy qua; 16 bất biến tĩnh check_044.py và 539 kiểm tra cấu trúc check_static.py chạy qua. Các kiểm tra mô phỏng frontend/API, không phải Ember/Rails thật. 3 ca RSpec mới đã viết nhưng chưa chạy vì thiếu runtime Ruby/Rails/PostgreSQL. Kiểm tra giao diện trình duyệt chưa thực thi được vì Chromium thiếu binary. Không có thao tác SSH/deploy/push đến sorae.vn.
