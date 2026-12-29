# SORAE MANAGER v0.4.9 Beta — 29/12/2026

Nền: v0.4.8 Beta. Chỉ cập nhật plugin Manager; không thay plugin SORAE TRỰC TIẾP.
Bản này thêm migration `20261229000012_manager_049.rb`. Sao lưu Discourse (database + uploads) trước khi triển khai.

## 8 nhóm cập nhật

1. **Thiết lập → Danh mục cá & giá lật vợt:** thêm/đổi tên/xóa/sắp xếp nhóm tự tạo, màu nhóm; thêm/sửa/chuyển nhóm/xóa loại cá. Loại cá có lịch sử, bảng giá hoặc tồn → ngừng dùng thay vì xóa. Nhóm còn tham chiếu cần chuyển cá/khuyên trước khi xóa. Các bảng giá lật vợt nằm ngay dưới loại cá; giữ giá theo con/kg, lịch hiệu lực, ưu tiên và ngày bồi. Không tự chuyển nhóm đã khai báo trước đó.
2. **Điều hành → Lật vợt:** gọn hơn, màu và icon, ô/khách/số tiền còn thu; chọn cá đã báo hoặc ghi mới, lựa chọn bảng giá theo API tại thời điểm thực tế, tùy chỉnh giá có lý do (chủ hồ), cách trả/cấn/chờ, chứng từ tùy chọn. Các phần không cần thiết có thể thu gọn.
3. **Thông tin & giá ca:** nút có icon/màu; thêm ca trong nhóm, đổi/xóa nhóm đưa ca về chưa phân nhóm; xóa ca chưa dùng, ca đã dùng ngừng bán, ca có lịch đặt chưa xử lý không cho xóa.
4. **Thống kê:** chia nhóm chỉ số, biểu đồ thu–chi hằng ngày, so sánh kỳ liền trước cùng số ngày, khung giờ nhận ô, dịch vụ/ô được sử dụng nhiều, người ghi giao dịch, diễn biến cá, khuyên/lật vợt; xuất CSV tài chính theo kỳ, giữ nhật ký & sổ chốt.
5. **Khuyên:** chuyển cấu hình về Thiết lập → Danh mục cá ngay dưới bảng giá. Khuyên áp dụng một loại cá, nhiều nhóm cá hoặc dùng chung; ảnh mẫu JPEG tùy chọn sử dụng kho ảnh riêng sẵn có. Mỗi loại khuyên có thể bật theo dõi tồn. Sổ ghi số khuyên trong hồ/kho, nhập, chuyển, hao hụt; trả cá kèm khuyên/gắn lại ngay không giảm tồn, thu về kho giảm hồ tăng kho, mất/mang đi giảm hồ. Số phần thưởng độc lập với tồn vật lý. Khoản thưởng và nợ trả khách chuyển sang Đối soát; tất cả dữ liệu cũ giữ nguyên. Mã riêng một lần vẫn giữ nguyên cơ chế legacy; nếu tái sử dụng khuyên vật lý, dùng loại khuyên không bật mã riêng một lần, theo dõi bằng số lượng. Không tự suy diễn tồn từ lần trao cũ. Hủy khoản thưởng không tự đảo giao dịch vật lý; chủ hồ điều chỉnh sổ khuyên nếu đã nhập sai.
6. **Thu chi:** nhóm thực thu/thực chi/ròng, nguồn thu, giá trị hóa đơn, cấn trừ và phương thức thanh toán. Bộ lọc nhóm & tìm kiếm trong trang đang tải (không thay đổi tổng kỳ). Form thu/chi gọn, ẩn trường cấn trừ khi không phải thưởng; giữ xác nhận, chứng từ, chi tiết hóa đơn, người ghi, nhật ký và các điều kiện đối soát cũ. Giao dịch đã ghi vẫn hủy có lý do rồi lập bản ghi đúng; không sửa trực tiếp dòng tiền đã ghi.
7. **Đặt ô theo lịch / giữ ô nhanh:** hộp nhập riêng, ngày và giờ 24h HH:mm, không có mốc giờ nhanh. Ca đặt lịch tự tính giờ hết, có thể nhập riêng ngày/giờ hết, cọc và ảnh tùy chọn; giữ nhanh không thu cọc, giữ kiểm tra trùng lịch/khách.
8. **Ô còn trống:** Nhận ô ưu tiên, hai nút đặt lịch/giữ nhanh màu khác nhau, nút lịch sử phía cuối; màn nhỏ tự xếp xuống dòng. Luồng nhúng Live giữ cách thao tác và điều kiện hiện có.

## Bật thử nghiệm
- Thiết lập → Bật/tắt chức năng: bật Báo cá, Tồn cá & bồi cá, sau đó bật Lật vợt hoặc Khuyên nếu cần.
- Thiết lập → Danh mục cá: tạo nhóm/loại, nhập giá lật vợt và loại khuyên. Nếu bật tồn khuyên, nhập số lượng hiện có vào hồ/kho trước khi ghi thưởng.
- Điều hành: thử một lượt mới, lật vợt, ghi khuyên trả lại hồ, thanh toán cấn trừ, giữ nhanh/đặt lịch. Đối soát các khoản nợ.
- So sánh báo cáo với số liệu cũ trước khi dùng trong ca thật.

Các kiểm thử client chạy mock, không thay thế build Ember/Rails. Không có Ruby/Rails/Discourse và Chromium hoàn chỉnh trong môi trường hiện tại. Cần chạy migration, RSpec và thử trên bản test Discourse (sáng/tối + di động) trước khi vận hành chính thức.
