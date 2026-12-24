# Kiểm thử và checklist nghiệm thu — 0.1.0 Beta

## Kết quả có thật trong workspace

- `node script/check_client.mjs`: 11 assertion client về trạng thái 45 ô, cảnh báo, giờ Việt Nam, nhóm/mặt hàng tắt, tiền VNĐ và serialization request.
- `python3 script/check_static.py`: kiểm tra parse JS sau khi tách template/decorator, cân bằng block template, cấu hình YAML, mapping model/table, action UI/server, giới hạn nhóm và cấu trúc idempotency. Không phải biên dịch Ember hoặc thực thi Ruby.
- Đã đối chiếu với plugin gốc v0.1.26: namespace/model Pond, Tournament, owner_id, group chu-ho-cau, migration 7.2 và kiến trúc Rails Engine / route-map / GJS; bản gốc giữ nguyên.
- Workspace không có Ruby/Rails/PostgreSQL/Discourse, không thể chạy RSpec hay build tài nguyên Ember trong môi trường này. Không tuyên bố đã chạy các kiểm thử máy chủ; không tuyên bố đã cài lên Sorae.VN.

## Chạy trên máy chủ thử nghiệm

Vào container Discourse thử nghiệm (không chạy test dùng DB production):

```bash
cd /var/discourse
./launcher enter app
cd /var/www/discourse
# Kiểm tra cú pháp Ruby
find plugins/sorae-manager -name '*.rb' -print0 | xargs -0 -n1 ruby -c
# Chỉ chạy ở môi trường test đã được cấu hình và có DB test riêng
RAILS_ENV=test bundle exec rspec plugins/sorae-manager/spec/requests/sorae_manager_spec.rb
```

Nếu Docker production không có dev/test dependencies, chạy RSpec trong môi trường phát triển Discourse tương ứng phiên bản đang dùng, có đủ 2 plugin và DB test riêng. Các request specs kiểm tra nhóm/admin, cô lập hồ, category/plan/customer/product ID chéo, bảng giá giữ lịch sử, retry trùng, revision stale, thanh toán một lần, báo cáo/ngày/CSV, giữ ô, chuyển đổi đặt chỗ, hủy dòng và cá, chi phí.

### Checklist thủ công bắt buộc
- [ ] Backup và restore đã diễn tập; Live 0.1.26 chạy nguyên vẹn trước/sau build, tuyến /giai-dau, TV, cân cá, ảnh, giải thưởng, Rung, dữ liệu cũ.
- [ ] Migration Manager tạo đủ 11 bảng, không thay đổi bảng Live; tắt/bật setting đúng, nhóm sai không hiển thị menu.
- [ ] Khách chưa đăng nhập, thành viên thường, admin không trong nhóm không thể vào trang hoặc JSON/CSV endpoint. Owner A/B trong cùng nhóm vẫn không đọc hồ của nhau. Xóa khỏi nhóm và thử gửi lại command.
- [ ] Chọn 2 hồ của cùng 1 chủ, tạo bảng giá khác nhau, thêm khách khác nhau; đổi qua lại không lẫn dữ liệu. Hồ mới xuất hiện trong dữ liệu Pond dùng chung.
- [ ] 45 ô desktop và iPhone/Android; chọn ô trống, nhận ca, thêm dịch vụ, nối ca, đổi ô, cân cá, trả ô; giá VNĐ và thời gian Việt Nam đúng. Không bắt buộc nhập tên.
- [ ] Đặt ô → giữ chỗ → khách đến; ô đã có khách/đặt trước không được nhận nhầm; thử giảm số ô khi vẫn có khách ở ô cuối.
- [ ] Hai điện thoại mở cùng hồ, bấm thao tác đồng thời; revision cũ trả 409, không ghi đè; gửi lại cùng request key sau một phản hồi mất mạng; không tạo hóa đơn/thu tiền hai lần.
- [ ] Sau thay đổi giá, dòng món cũ giữ giá cũ, món mới áp giá mới; ngừng nhóm/sản phẩm không gọi thêm, hóa đơn cũ còn đủ.
- [ ] Thanh toán có giảm tiền, chọn tiền mặt/chuyển khoản, không dùng số âm; khách quen có tổng tiền/lượt đúng; hóa đơn không sửa sau thanh toán; hủy món/lượt/chi phí giữ nhật ký.
- [ ] Thu chi ngày sát 00:00 VN, CSV Excel có chữ Việt đúng; xuất CSV chỉ phạm vi hồ được phép, tên bắt đầu = + - @ không chạy công thức.
- [ ] Test Chrome desktop, Safari iOS, Android, giao diện tối/sáng, nhập số điện thoại, chọn datetime, bàn phím di động, cuộn form không mất dữ liệu.
- [ ] Xác nhận các nghiệp vụ chưa hỗ trợ phù hợp trước khi dùng thật: không đồng bộ ô Live, không kho/công nợ/nhân viên/hoàn tiền.

Nếu một mục không đạt, khóa setting và sửa trong staging trước khi bật production.
