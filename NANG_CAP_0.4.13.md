# SORAE QUẢN LÝ HỒ CÂU 0.4.13 Beta

Cập nhật cùng SORAE TRỰC TIẾP 0.1.31 Beta.
- Dùng chung bảng điều hành ô, hóa đơn, lịch sử, dịch vụ, thao tác nhận/trả/nối/đổi ô và các nghiệp vụ hiện có cho lượt đã liên kết giải, theo quyền và trạng thái của lượt.
- Thông tin diễn biến cá của giải hiển thị theo lượt; thưởng lật vợt hoặc khuyên của cá đã báo trong giải chọn cá đã ghi nhận, không tạo thêm lượt báo cá. Bản ghi nghiệp vụ thưởng liên kết qua live_weighing_id; migration thêm cột/index. Quà ngoài giải giữ riêng.
- Điều chỉnh bố cục bảng ô, nút, hóa đơn và thông tin liên kết cho nhiều kích thước màn hình. Không tự chuyển đổi lượt giải cũ chưa liên kết.
- Để sửa/hủy cá đã có thưởng liên kết, xử lý bản ghi thưởng trước. Chủ hồ cần báo cá trong giải trước khi chọn cá để ghi thưởng.

## Cập nhật
Sao lưu dữ liệu và mã nguồn trước. Patch dành cho nền 0.4.12. Đưa cả hai phiên bản plugin lên GitHub rồi rebuild Discourse để chạy migration. Các tệp không có trong patch được giữ nguyên.

## Kiểm tra
Chạy script/check_static.py, script/check_0411.mjs, script/check_csv_0412.mjs. Trên Discourse thử nghiệm, chạy một lượt có liên kết giải: nhận ô, báo/cân cá, đặt thưởng, dịch vụ, thu một phần, lịch sử, trả ô, đối soát; mở từ cả hai cửa sổ kiểm tra cùng lượt và cùng hóa đơn. Thử phân quyền, giao diện sáng/tối và các độ rộng màn hình. Các kiểm tra offline không thay thế kiểm thử Rails/Ember thực tế.
