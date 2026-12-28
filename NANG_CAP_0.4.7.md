# SORAE MANAGER v0.4.7 Beta — bản kiểm thử trước vận hành

Ngày 28/12/2026 · Bản nền v0.4.6 Beta Full. Chỉ plugin Manager; không thay đổi plugin SORAE TRỰC TIẾP, không sửa schema của Live. Không xóa file cũ. CSS trước cập nhật giữ nguyên từng byte, chỉ thêm các lớp `sm047-*` phía cuối. Đây là bản Beta chưa chạy tích hợp trên Discourse thật; không được coi là đã sẵn sàng đưa vào vận hành tài chính.

## Các nhóm yêu cầu đã triển khai và giới hạn

| # | Hạng mục | Nội dung đã đưa vào mã nguồn và giới hạn |
|---|---|---|
| 1 | Tiền tệ | Tiền hiển thị dấu phẩy mỗi 3 số, không phần lẻ (250,000đ); các trường tiền chính và giá/kg nhập có phân cách, payload số nguyên. Một số ô nhập phụ/hàng loạt vẫn là số thuần; số kg không đổi định dạng. |
| 2 | Sửa giờ | Dùng ngày và giờ/phút 24h, hiển thị thời lượng; nút -30/+15/+30/+60 phút; sử dụng kiểm tra giờ cũ, không tự đổi tiền ca. |
| 3 | Diễn biến cá | Thu/mở, có icon và màu, tối đa 100 lượt mới nhất ngày VN, lọc loại cá, số ô, khách, giờ, loại, số con, kg và trạng thái. Liên kết ID lượt cũ; dữ liệu lịch sử không có thời gian ban đầu dùng giờ đã lưu. Chỉ gồm báo cá của Manager; không nhập trùng dữ liệu Live. |
| 4 | Báo cá | Ngày/HH:mm 24h mặc định giờ VN; sửa giờ, hiện tại, -5/-10/-15/-30 phút; danh mục hoặc ghi tên khác, số con, kg tùy chọn; không bỏ dữ liệu cũ. |
| 5 | Thu mua / bán cá | Chuyển nút vào Quản lý cá; mua/bán lẻ chọn lượt hoặc khách ngoài, bán thị trường riêng; bảng nhiều dòng, giá, công nợ và cấn trừ dùng nghiệp vụ cũ; lịch sử lọc toàn kỳ ở máy chủ, phân trang 50. Không triển khai bán trực tiếp tồn cá trong hồ (hệ thống cũ bán từ tráng); chưa có CSV riêng phiếu cá. |
| 6 | Ảnh chứng từ | Tùy chọn ở các form tài chính chính, không bắt buộc, tối đa 3 ảnh (ảnh gốc tối đa 5 MB/ảnh, nén JPEG ~165 KB/ảnh; có thể từ chối ảnh quá lớn/không hỗ trợ). Lưu riêng theo hồ; kiểm tra quyền full_read, không public URL; đính trong nhật ký thao tác và lịch sử lượt liên quan. Không chuyển sang R2: ảnh lưu DB riêng, cần kiểm tra dung lượng và backup. Chưa gắn nút xem ảnh trực tiếp từng dòng sổ thu/chi không có lượt; mở nhật ký thao tác. |
| 7 | Hồ mặc định | Lưu theo tài khoản trên máy chủ, không dùng chung cho mọi nhân viên; ưu tiên hồ trên URL có quyền truy cập, hồ mặc định còn quyền, hồ gần nhất theo thiết bị, hoặc hồ duy nhất. |
| 8 | Lối tắt | Menu tạo/chia sẻ đường dẫn trực tiếp của hồ; gửi tên hồ cho native share, nếu không thì sao chép link. Thiết bị/trình duyệt phải tự xác nhận thêm màn hình chính và có thể phải đổi tên thủ công; chưa triển khai PWA/manifest riêng cho mỗi hồ. |
| 9 | Khách quen | Ảnh đại diện tùy chọn, icon người khi thiếu ảnh; chủ hồ xóa khách chưa có dữ liệu nghiệp vụ, hoặc lưu trữ nếu có lịch sử; chặn khách còn nợ, đang câu hoặc đặt trước, khôi phục qua sửa / đang hoạt động. |
| 10 | Đối soát | Sửa lỗi biến trạng thái của dòng hóa đơn; kỳ nhanh, phân phương thức thu/chi, dư nợ theo nhóm, phải trả cá/thưởng, giá trị phát sinh, kiểm tiền mặt đầu/cuối và chênh lệch khi chốt sổ, mở rộng CSV. Dòng tiền và dư nợ hiện tại có kỳ tính khác nhau, không coi chênh thu-chi là lãi. Chưa có báo cáo đối soát ngân hàng tự động. |
| 11 | Khuyên | Nút ngay ô câu, chọn cá đã báo hoặc báo mới, loại khuyên tiền/hiện vật từ bảng thưởng đã khai báo, mã, giá tùy chỉnh có lý do (chủ hồ), cấn trừ/trao/ghi phải trả, ảnh tùy chọn. Không tạo quy tắc thưởng đột xuất ngay trong popup: tạo trong bảng thưởng trước. |
| 12 | Lật vợt | Nút ngay ô câu, chọn cá đã báo hoặc cá mới, bảng giá theo con/kg, lịch áp dụng, giá sửa có lý do; thả lại không giảm tồn; cấn tối đa số phải thu, phần dư phải trả; ghi thực chi khi thực trao. Chặn thao tác trùng thưởng cùng cá, không báo trùng giải. |
| 13 | Lịch sử ô | Mở cả ô trống; lịch sử nhiều lượt, lọc ngày bắt đầu lượt, phân trang 20, xem timeline của từng ID, kể cả lượt đã chuyển ô; các nhóm có màu/icon; ảnh chứng từ, cá và thưởng. Với dữ liệu trước bản này, thông tin không từng lưu (ví dụ giờ lên cá hoặc người tạo) không tự suy ra. |
| 14 | Tổng quan | Nhóm ô câu, tài chính, cá và cảnh báo; 4 chỉ số cũ vẫn ở phần tổng quan; nhóm mở/thu, chủ hồ đặt thứ tự & ẩn/hiện chung cho hồ. Không cấp thêm quyền tài chính cho tài khoản hạn chế. Cảnh báo hiện số liệu tổng hợp, chưa có danh sách chi tiết riêng cho từng chỉ số. |

## Cài thử an toàn (SSH)

1. Sao lưu Discourse (gồm database và uploads) và giữ nguyên repo/ZIP v0.4.6. Tốt nhất thử bản này trên bản sao staging.
2. Full ZIP: dùng toàn bộ thư mục `sorae-manager/` để cập nhật **đúng repository Manager** đang được clone trong `containers/app.yml`. Patch-only: chép đè đúng các path trong ZIP vào đúng bản **v0.4.6 Beta**, không cài riêng như một plugin. Không đổi thư mục plugin hoặc URL repo Live.
3. Commit/push mã Manager lên nhánh đang cấu hình trong app.yml, sau đó trên SSH:
   ```bash
   cd /var/discourse
   ./launcher rebuild app
   ```
4. Xác minh version bên trong container:
   ```bash
   ./launcher enter app
   grep '^# version:' /var/www/discourse/plugins/sorae-manager/plugin.rb
   exit
   ```
   Kỳ vọng `# version: 0.4.7`. Tải lại trình duyệt sau khi rebuild thành công. Mở Thiết lập kiểm tra mốc v0.4.7 Beta; kiểm tra cả API. Migration thêm bảng/cột mới, phải chạy thành công trong rebuild. Không xóa các bản ghi cũ.
5. Kiểm thử với dữ liệu giả trước khi dùng thật: nhận ô → báo cá → thưởng → thanh toán → trả ô → nhận khách mới → lịch sử; đối soát với sổ và so sánh số dư trước/sau; kiểm tra ảnh với tài khoản khác. Xem báo cáo kiểm thử riêng.
6. Nếu gặp lỗi, dừng nhập giao dịch tài chính mới; lưu log, phục hồi theo quy trình backup phù hợp. Không chỉ rollback mã nếu dữ liệu đã nhập ở schema mới mà chưa đánh giá tương thích.

## Phạm vi kiểm thử

Kiểm tra offline bằng Node/Python và so sánh ZIP; không có Rails/PostgreSQL/Ember đang chạy ở workspace. Browser fixture không chạy được do thiếu Chromium thực thi. Ba ca RSpec mới được viết nhưng chưa chạy. Phải xác minh API/permissions, migration và giao diện sáng/tối, iOS/Android trên staging. Không có thao tác SSH, push repo hoặc deploy nào được thực hiện từ workspace này.
