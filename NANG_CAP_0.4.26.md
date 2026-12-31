# SORAE Manager 0.4.26 Beta

Bổ sung riêng lệnh nhận ô hàng loạt từ Live 0.1.46: chủ hồ/admin, tối đa 25 suất đã có mặt và có ô, giữ khóa hồ rồi khóa giải, dùng nghiệp vụ receive hiện tại, gói ca do chủ hồ chọn, không tự thu tiền. Nếu một ô lỗi, giao dịch của lô phải rollback. Không có migration mới cho Manager; không đổi chức năng Home, tài chính, bảng giá hay quy tắc tính thưởng hiện tại.

Cần chạy request spec tích hợp với Live 0.1.46, kiểm thử giao dịch rollback và nhận đúng tên, tránh tạo trùng. Chưa có Ruby/Discourse trong môi trường hiện tại.
