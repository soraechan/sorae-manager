# 0.4.25 Beta — ứng viên kiểm thử giải 2027

Đồng bộ Sorae Live 0.1.45: lọc ô khóa trong giải, nhận ô từ suất đã kiểm phiếu, giữ liên kết lượt câu thực tế. Không thay đổi sơ đồ gốc, giá, chứng từ, công thức thu chi hay tạo giao dịch từ ghi chú cọc. Không có ví ca câu miễn phí hoặc cơ chế quy đổi tiền.

Cần kiểm thử hai plugin cùng nhau trên bản sao Discourse/PostgreSQL, sao lưu dữ liệu trước khi phát hành. Kiểm thử nhận/trả/nối ca, lịch sử cùng ô, thu chi, quà, bảo lưu xếp hạng, hiển thị điện thoại. Nhánh thử nghiệm chưa dùng cho rebuild production.

## Rà soát tiếp ngày 31/12/2026
- Chặn ô khóa trong điều hành nhúng (kể cả khi dùng thông tin dự phòng từ Live); nhận ô độc lập không liên kết giải vẫn được giữ nguyên.
- `node script/check_release_0425.mjs`: đạt cho sơ đồ 130 ô, khóa 19 ô; chọn chương trình, điều hành nhúng và nhận ô độc lập. Các bài test cũ không đạt cũng không đạt trên main trước sửa.
- Chưa chạy Ruby/Rails/PostgreSQL và trình duyệt thực tế trong môi trường hiện tại; giữ nhánh beta, không merge hoặc rebuild production trước khi thử trên bản sao.
