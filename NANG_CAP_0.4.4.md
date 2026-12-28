# SORAE MANAGER v0.4.4 Beta — bản triển khai cần kiểm thử staging

Nền: v0.4.3 Beta. Không sửa SORAE TRỰC TIẾP, không sửa tệp SCSS cũ. Giữ lại tất cả tệp mã nguồn cũ, chỉ bổ sung hoặc nối các điểm tích hợp. Không xóa dữ liệu. Migration 20261228000008 tạo các bảng thành viên, nhật ký cá, bảng thưởng và khoản thưởng; thêm cột vào hồ, loại cá, phiếu cá. Không rollback migration bằng down; sao lưu trước.

## Đã triển khai trong mã nguồn

- Thiết lập theo từng hồ: các phân hệ cũ giữ trạng thái bật mặc định, các phần mới Tồn cá, Lật vợt, Khuyên, Tổng quan mặc định tắt. Có sắp xếp vị trí các tab/nút ô qua mũi tên và khôi phục thứ tự. Nhận ô, thanh toán, trả ô, lịch sử và thiết lập là lõi. Có kiểm tra chặn thao tác mới khi chức năng tương ứng tắt; vẫn cho xử lý khoản đã phát sinh.
- Tồn theo từng loại cá: chọn nhóm Trắm đen theo con, loại khác gram (hiển thị kg); tồn hồ và tráng, đối soát đầu kỳ, ngưỡng cảnh báo, cá chờ xử lý, thả lại, mang về, lật vợt/thả hồ. Không tự suy ra tồn từ lịch sử cũ. Không trộn số con với kg. Tồn hiển thị là ước tính theo dữ liệu nhập; cá chờ chưa bị trừ, thống kê riêng. 
- Bồi cá ngoài, chuyển từ tráng, hao hụt; ngày giờ thực tế (giờ Việt Nam), người thao tác, nguồn, chi phí, phiếu cá, chưa chi nếu chọn thanh toán sau. Thống kê/lọc lịch sử tối đa 366 ngày, phân trang 100 dòng. Bồi từ tráng không ghi chi lần hai. Ngày bồi không được trước mốc tồn đầu kỳ.
- Phiếu thu mua/bán cũ vẫn dùng sổ kg và tiền hiện có. Khi loại cá đã đối soát và bật theo dõi, phiếu cũng cập nhật nhật ký tồn. Phiếu thu mua gắn lượt cần mã bản ghi báo cá pending/keep tương ứng để không trừ hai lần. Trắm đen cần số con trên phiếu.
- Bảng giá lật vợt/khuyên theo hồ và loại cá, khung ngày giờ, ngày trong tuần, khung giờ trong ngày, chỉ ngày bồi, mức ưu tiên; tiền và hiện vật của khuyên, mã riêng dùng một lần, số lượng giới hạn, nhiều loại khuyên. Chụp mức giá/quy tắc tại thời điểm báo cá hoặc xử lý lật vợt. Không ghi tiền mặt khi mới xác nhận khoản thưởng, chỉ ghi sổ khi xác nhận trao/cấn trừ.
- Cấn trừ vào số dư thực tế, tiền dư ghi khoản phải trả, thu/chi không bị ghi hai lần, có xác nhận thực trao tiền hoặc quà. Khoản đã trả/cấn không cho hủy trực tiếp. Ghi lịch sử hóa đơn, chi phí và ảnh chụp chốt sổ. Quà hiện vật không bắt buộc quy đổi ra tiền.
- Chia sẻ đúng username Discourse, tối đa 10 người/hồ ngoài chủ hồ, thu hồi dưới khóa hồ, kiểm tra quyền tại API và cả thao tác lại, cách ly hồ, không cấp quyền xóa/đổi tên hồ, chia sẻ người khác, cấu hình hoặc liên kết giải. Chế độ mặc định của người nhận quyền không trả về thông tin khách/tiền. Có lựa chọn rõ ràng quyền xem toàn bộ dữ liệu + quyền theo lệnh nghiệp vụ. Quyền ít nhất có màn riêng báo cá; người được cấp xem toàn bộ dùng trang điều hành có kiểm tra lệnh phía máy chủ. Cần tải lại để menu tài khoản mới hiện.

## Trình tự thử trên hồ thử nghiệm

1. Sao lưu Discourse database và mã nguồn v0.4.3. Không cập nhật đồng thời plugin giải đấu.
2. Cài bản đầy đủ hoặc áp patch lên đúng v0.4.3, rebuild trên staging. Không dùng bản này trực tiếp cho hồ đang vận hành trước khi test Rails/Ember.
3. Kiểm tra tất cả luồng cũ: nhận ô, nối ca, đổi ô, trả hàng loạt, dịch vụ, hóa đơn, thu nợ, Rung/Quà, thống kê, báo cáo, giải liên kết. Kiểm tra giao diện sáng/tối và mobile.
4. Bật Tồn cá, chọn loại cá từ danh mục phiếu cá, chọn đơn vị, đối soát hồ và tráng. Với loại kg, tồn tráng phải bằng sổ kg đang có; chỉnh sổ trước khi đối soát. Bật Tổng quan nếu cần. Bật Lật vợt và Khuyên độc lập sau khi bật Tồn và Báo cá, tạo bảng thưởng trước khi báo cá. 
5. Test lật vợt 350k khi hóa đơn còn 300k: cấn 300k, còn phải trả 50k; xác nhận trả 50k mới ghi chi tiền. Kiểm tra đổi giá không thay đổi khoản đã chụp giá. Thử mã khuyên trùng, hiện vật không định giá, số lượng giới hạn và thu hồi quyền.
6. Test tài khoản khác, URL API trực tiếp, nhiều thiết bị cùng lúc, tắt tính năng sau khi đã phát sinh dữ liệu. Tắt Tồn cá chỉ khi hết cá chờ; bật lại đối soát lại.

## Phạm vi còn thiếu / cần hoàn thiện

Đây chưa phải bản hoàn thành toàn bộ 205 đầu việc đã chốt. Những phần chưa làm đầy đủ: cấu hình gói preset ("hồ đơn giản/hỗn hợp/chuyên đen..."), drag-drop/cấu hình riêng từng widget, bật/tắt từng thao tác nhỏ và hiển thị đồng bộ toàn bộ nút ở mọi màn hình; phân quyền đọc theo từng nhóm dữ liệu tài chính/khách hàng và giao diện nhân viên riêng cho mọi nghiệp vụ (hiện cấp xem toàn bộ rõ ràng hoặc chỉ báo cá); thống kê đồ thị chi tiết theo giờ, phân nhóm loại cá riêng ngoài đơn vị, tích hợp tự động nhật ký Live vào kho cá; ảnh bằng upload trực tiếp (hiện trường tham chiếu minh chứng), kho khuyên vật lý/điều kiện trao theo mọi trường hợp, sao chép bảng giá, chỉnh sửa/hoàn tiền sau khi khoản thưởng đã chi, sửa phiếu bồi lịch sử có quy trình đảo bút toán. Các giao dịch có tiền đã ghi được khóa hủy để không làm sai sổ. Chưa tích hợp nút thu hồi quyền dữ liệu Live (chủ ý giữ riêng hai plugin).

Kiểm thử ngoại tuyến: script/check_static.py, script/check_044.py và các 6 script Node v0.4.3 chạy đạt. Đã thêm 3 ca RSpec request, chưa chạy vì môi trường không có Ruby, Rails, Discourse, PostgreSQL staging, Ember compiler; không tuyên bố đã kiểm thử runtime. Kiểm tra staging là điều kiện trước khi sử dụng thật.
