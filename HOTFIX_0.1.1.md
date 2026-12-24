# SORAE MANAGER 0.1.1 Beta — Hotfix mất focus khi nhập liệu

Nền chính xác: SORAE MANAGER v0.1.0 Beta (SHA-256 aacf27047b360a825849b7a7a2df7166ded8e092abdfe6dd20f2b8a23372dad3).

## Nguyên nhân
Getter fields dựng mới từng object mỗi khi draft thay đổi. Glimmer each mặc định dùng identity của object nếu không truyền key. Do đó sau khi nhập mỗi ký tự, nhóm DOM chứa input/textarea/select có thể bị hủy và dựng lại; trình duyệt mất focus và con trỏ/IME. Getter options cũng tạo object mới. Lỗi nằm ở giao diện chung nên ảnh hưởng nhiều form.

## Thay đổi
- Mỗi lần người dùng chủ động mở form tạo một mã thứ tự mới. Mỗi trường có khóa kết hợp mã form với tên trường. Khóa giữ nguyên trong tất cả lần cập nhật draft và đồng hồ; đổi form có khóa mới.
- Các option dùng khóa value; các danh sách khác dùng ID (ô dùng số ô, tab dùng value, chỉ số báo cáo dùng nhãn duy nhất), tránh dựng lại phần tử trong các lần update không cần thiết.
- Xử lý input không thay tracked draft nếu giá trị chưa thay đổi; không chặn nhập liệu và không dùng thủ thuật ép focus liên tục, không reload trang, không tự lưu theo phím.
- data-sm-field phục vụ kiểm thử UI.
- Tăng version plugin lên 0.1.1.
- Không thay đổi migration, schema, model, backend, route, bảng giá, nghiệp vụ tài chính hay quyền truy cập. Không thêm Admin bypass. Plugin SORAE TRỰC TIẾP giữ nguyên.

## Kết quả thử offline
- Trên 0.1.0, regression check thất bại đúng tại vòng lặp fields không có key.
- Trên 0.1.1: `node script/check_input_focus.mjs` đạt 19 form, 47 trường: khóa ổn định trong từng lần gõ, chữ tiếng Việt và chuỗi trung gian, backspace, số, ngày giờ, checkbox, dropdown, tìm sản phẩm, tick đồng hồ và đổi form.
- `node script/check_client.mjs`: 11 assertions đạt.
- `python3 script/check_static.py`: 123 checks đạt.
- Chưa biên dịch/runs Ember/Discourse thực tế trong workspace; các kiểm thử trên chạy logic component sau khi tách template/decorator và kiểm tra cấu trúc template, không phải test DOM thật.

## Cách cài
- Full ZIP: giải nén, đưa nội dung bên trong sorae-manager vào root repo SORAE MANAGER đã dùng. Giữ nguyên repo và cấu hình app.yml.
- Patch-only ZIP: chép đè các file trong thư mục sorae-manager vào cùng đường dẫn ở repo hiện tại (có thể ghi đè README và plugin.rb). KHÔNG xóa các file không có trong bản patch. Patch này dựa trên bản 0.1.0 đã gửi, nếu repo có chỉnh sửa riêng cần sao lưu và merge thay vì ghi đè mù.
- Commit lên GitHub. Sao lưu Discourse, thử trên staging; trên SSH nếu dùng Docker chuẩn:

```bash
cd /var/discourse
./launcher rebuild app
```

- Mở /quan-ly-ho-cau, Ctrl+F5 (máy tính) hoặc đóng/mở lại trang (điện thoại). Version 0.1.1 kiểm tra trong Admin → Plugins. Không phải đổi setting hay chạy migration thủ công. Không xóa dữ liệu.

## Nghiệm thu browser thực tế sau rebuild (không cần lưu dữ liệu thử)
1. + Hồ mới: gõ liền "Hồ câu Hoàng Tương" và địa chỉ; chèn ký tự vào giữa, xóa bằng Backspace; Tab qua hai trường. Giữ nguyên focus, không cần click lại. Đóng khi xong.
2. + Nhóm dịch vụ rồi + Dịch vụ: gõ/đổi nhiều ký tự tiếng Việt, giá, đơn vị; thử checkbox, dropdown. Kiểm tra trường đã nhập không mất khi chuyển trường.
3. + Khách quen: tên, điện thoại, hạng thành viên, ghi chú nhiều dòng, tiếng Việt bằng Telex/VNI, gõ giữa chuỗi, paste.
4. Thiết lập số ô, ca câu, nhận ô, nối ca, dịch vụ, báo cá, thanh toán, chi phí; thử trường số, ghi chú, chọn ngày giờ; thử tìm sản phẩm/khách và chọn dropdown.
5. Giữ con trỏ ở form ít nhất 20 giây (qua tick 15 giây) rồi gõ tiếp. Kiểm tra focus và nháp.
6. Lưu bản ghi thử có kiểm soát để xác nhận dữ liệu đúng; kiểm tra các dữ liệu hiện có giữ nguyên và Live 0.1.26 hoạt động.
7. Kiểm tra Chrome/Edge và Safari iOS/Android, gõ IME tiếng Việt thật. Nếu vẫn lỗi, ghi video và Console error, cho biết version plugin đã cập nhật. Nếu lỗi nghiêm trọng, tắt setting SORAE MANAGER trong lúc kiểm tra.

Không deploy tự động lên Sorae.VN từ workspace.
