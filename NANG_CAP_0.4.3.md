# SORAE MANAGER v0.4.3 Beta — 25/12/2026

Bản vá trên mã nguồn v0.4.2 Beta. Chỉ cập nhật 5 khu vực được chủ hồ chốt. Không sửa SORAE TRỰC TIẾP, quyền, luồng đặt/nhận/trả ô, trả hàng loạt, thu tiền/nhóm thu tiền, công nợ, quản lý cá, chốt sổ và công thức báo cáo hiện có. Không thay đổi số hóa đơn mỗi trang (50).

## Các phần cập nhật

1. **Tặng Rung / Quà đột xuất** tại ô đang câu (trang Manager độc lập), kể cả chưa báo cá và không có chương trình. Rung tiền nhập tự do hoặc 20/50/100/200/500 nghìn/1 triệu; chọn trả tiền mặt, chuyển khoản hay cấn trừ (mặc định cấn trừ). Tiền còn phải thu được tính lại trước khi lưu, phần chênh lệch được trả cho khách, xác nhận trước khi lưu. Không tự trả ô. Rung đã trao ghi một khoản chi trong ledger, gồm cấn trừ và thực chi. Quà hiện vật chỉ nhập tên, ghi nhận qua nhật ký, không ghi giá hay xuất tồn.
2. **Lịch sử lượt câu**: cửa sổ riêng có bộ lọc và phân trang, theo ID lượt (không lẫn khách cũ cùng ô), gồm ca, báo/cân cá, dịch vụ, thanh toán, công nợ, phiếu cá và Rung/quà. Dữ liệu cũ không lưu được người thực hiện sẽ hiển thị không lưu người thực hiện. Giữ thao tác hủy báo cá. Nhật ký cá giải chỉ hiện bản ghi thực sự gắn với lượt, không suy diễn theo số ô. Giao diện nhúng giải tiếp tục gọi callback lịch sử của plugin giải như cũ.
3. **Danh mục dịch vụ**: màu theo nhóm, nút thêm nhóm, thêm dịch vụ, sửa tên nhóm; thêm dịch vụ trực tiếp vào nhóm đã chọn. Giữ nguyên các trường và chức năng bật/tắt nhóm/sản phẩm.
4. **Thêm dịch vụ tại điều hành**: cửa sổ riêng, nhóm màu, tìm kiếm không dấu, cộng/trừ, giỏ hàng qua nhiều nhóm, tổng tiền và số lượng. Giữ nguyên nghiệp vụ thêm dịch vụ, giá bán snapshot, sản phẩm 0đ được phép thêm. Giao diện nhúng giải vẫn dùng bộ chọn cũ.
5. **Chi tiết hóa đơn**: mở ngay dưới hóa đơn, một hóa đơn mỗi lần, Thu gọn, tải/thử lại rõ ràng. Nhóm tiền ca, phí chương trình, dịch vụ, cá bán lẻ, dòng hủy, Rung/quà, lịch sử thực thu và tổng kết. Không thay đổi logic thu tiền.

## Nâng cấp

- Sao lưu DB và mã nguồn đang chạy. Nếu đang v0.4.2, giải nén ZIP patch-only, chép đè đúng các file trong thư mục sorae-manager lên repository hiện tại; không xóa các file khác. Full ZIP là toàn bộ plugin Manager.
- Đẩy vào GitHub repository đang được Discourse sử dụng; chạy từ thư mục Discourse: `./launcher rebuild app`.
- Có migration mới 20261225000007, chỉ mở rộng điều kiện ràng buộc cấn trừ chi thưởng cho bản ghi Rung nội bộ gắn lượt câu không có giải. Không xóa hay sửa dữ liệu cũ. Không tự rollback migration bằng cách chép mã cũ. Khi cần rollback toàn bộ, sử dụng backup phù hợp.
- Rung đột xuất gắn với chương trình đang liên kết (nếu có) trong sổ Manager, không tự sinh thưởng/quà ở plugin Live để tránh tạo hai giao dịch. Quà hiện vật không có giá trị tiền tệ, lưu trong nhật ký và chi tiết hóa đơn, không tính vào thực chi.

## Kiểm thử trước khi áp dụng chính thức

- Chạy script/check_static.py và 6 script Node trong script/; bổ sung request specs tại spec/requests/sorae_manager_spec.rb.
- Trên Discourse staging, chạy request specs, thử các luồng thanh toán cũ (tiền mặt, chuyển khoản, nhiều ô, công nợ, trả ô hàng loạt, đối soát và chốt sổ). Kiểm tra thử khoản Rung 500.000đ với 340.000đ còn phải thu: cấn 340.000đ, thực chi 160.000đ, ô vẫn đang câu. Khách đã thu đủ: trả toàn bộ. Quà hiện vật: không thêm chi phí hay tiền thu.
- Thử trên sáng/tối, desktop/mobile: thêm dịch vụ qua nhóm, tìm kiếm, Lịch sử lọc và phân trang, Chi tiết hóa đơn mở dưới đúng dòng, đổi ô/sau trả ô không lẫn lịch sử.
- Môi trường tạo bản vá không có Ruby/Rails/Ember/Discourse runtime. Kiểm thử offline không thay thế được rebuild thực tế và request specs trên server.
