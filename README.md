# SORAE MANAGER v0.4.10 Beta

**Bản cập nhật mobile:** [NANG_CAP_0.4.10.md](NANG_CAP_0.4.10.md). Bản vá từ 0.4.9.1.

---

# SORAE MANAGER v0.4.9.1 Beta

**Hotfix mobile:** [NANG_CAP_0.4.9.1.md](NANG_CAP_0.4.9.1.md).

---

# SORAE MANAGER v0.4.9 Beta

**Hướng dẫn hiện hành:** [NANG_CAP_0.4.9.md](NANG_CAP_0.4.9.md). Bản vá từ 0.4.8; các mục dưới là lịch sử.

---

# SORAE MANAGER v0.4.8 Beta

**Hướng dẫn hiện hành:** [NANG_CAP_0.4.8.md](NANG_CAP_0.4.8.md). Bản vá trên v0.4.7; các mục dưới là lịch sử.

---

# SORAE MANAGER v0.4.7 Beta

**Hướng dẫn hiện hành:** [NANG_CAP_0.4.7.md](NANG_CAP_0.4.7.md). Bản vá trên v0.4.6; các mục dưới là lịch sử.

---

# SORAE MANAGER v0.4.5 Beta

**Hướng dẫn hiện hành:** [NANG_CAP_0.4.5.md](NANG_CAP_0.4.5.md). Bản vá trên v0.4.4.1. Các phần dưới là lịch sử.

---

# SORAE MANAGER v0.4.3 Beta

**Hướng dẫn hiện hành:** [NANG_CAP_0.4.3.md](NANG_CAP_0.4.3.md). Bản vá trên 0.4.2; các mục bên dưới là lịch sử phiên bản.

---

# sorae-manager v0.4.0 Beta

**Hướng dẫn hiện hành:** [NANG_CAP_0.4.0.md](NANG_CAP_0.4.0.md). Các phần dưới thuộc phiên bản cũ.

---

# sorae-manager v0.3.0 Beta — điều hành tập trung và tài chính

**Hướng dẫn hiện hành:** [NANG_CAP_0.3.0.md](NANG_CAP_0.3.0.md). Các phần bên dưới thuộc các bản trước, chỉ dùng tham khảo lịch sử.

---

# sorae-manager v0.2.0 Beta — tích hợp hai plugin

**Hướng dẫn hiện hành:** [NANG_CAP_0.2.0.md](NANG_CAP_0.2.0.md). Nội dung phần dưới là tài liệu của bản trước, chỉ dùng tham khảo lịch sử; quyền quản trị, thao tác trả ô/thu tiền và liên kết giải đã đổi.

---

# SORAE MANAGER — Quản lý hồ câu v0.1.1 Beta

Plugin Discourse riêng cho Sorae.VN, được phát triển ngày 24/12/2026 dựa trên mã nguồn **SORAE TRỰC TIẾP v0.1.26 Beta** (sorae-giai-dau). Không chép đè hay sửa plugin giải đấu. Đây là bản Beta nghiệp vụ quản lý hằng ngày, chưa được kiểm chứng end-to-end trên máy chủ Discourse thật.

## Hotfix 0.1.1 — sửa mất focus khi nhập

Khắc phục lỗi báo cáo ngày 24/12/2026: nhập một ký tự trong form thì mất con trỏ, chỉ nhập tiếp khi click lại hoặc dán chuỗi. Dùng khóa ổn định theo phiên bản form + tên trường; select option theo giá trị; các vòng lặp dữ liệu theo ID. Giữ nguyên dữ liệu nháp khi gõ, không đổi API, DB hoặc quyền. Xem `HOTFIX_0.1.1.md` và kiểm tra `node script/check_input_focus.mjs`.

## 1. Chức năng

- Một tài khoản có thể quản lý nhiều hồ. Chọn hồ sẵn có (bảng hồ sơ `sorae_fishing_ponds` của SORAE TRỰC TIẾP) hoặc tạo hồ mới vào chính bảng ấy. Mỗi hồ có ID cố định, bảng giá, danh mục, khách quen, lượt câu và báo cáo độc lập. Không tự đổi tên/địa chỉ hồ cũ hoặc chuyển quyền sở hữu.
- Sơ đồ 1–500 ô, mặc định 45; ô trống, đang câu, sắp hết ca, hết ca, đặt trước. Đồng hồ được hiệu chỉnh theo giờ từ server; thời lượng và cảnh báo do chủ hồ đặt. Sơ đồ responsive, chạm ô mở thao tác, không bắt buộc tên khách lẻ.
- Cấu hình các ca câu/gói nối ca theo phút và số tiền VNĐ; tự bật/tắt từng ca, không áp giá giả định. Nhận ô, đặt trước, hủy đặt chỗ, khách đến nhận ô, nối ca, đổi ô trống, báo số cá hoặc cân từng con, hủy báo cá, hủy lượt chưa thu.
- Danh mục sản phẩm tự tạo: đồ ăn, nước uống, mồi, cám, dụng cụ, phí phát sinh… với tên, đơn vị, giá, trạng thái đang bán/ngừng bán. Có thể thêm và sửa bất kỳ lúc nào. Nhóm ngừng bán làm các mặt hàng trong nhóm không gọi được. Bảng giá giữ riêng ở mỗi hồ.
- Khách quen: lưu tên, điện thoại (tùy chọn), nhóm/hạng (do hồ tự đặt), ghi chú, trạng thái. Tìm khách, chọn khách khi đặt/nhận ô; khách lẻ có thể chỉ dùng số ô. Thống kê số lượt đã thanh toán, tổng tiền đã thu, lần cuối và lịch sử phân trang. Khách thân thiết không cần tài khoản Discourse.
- Từng lượt câu có hóa đơn tiền ca + dịch vụ. Mỗi dòng lưu giá và tên tại thời điểm thêm; đổi bảng giá không sửa hóa đơn cũ. Đổi ô/nối ca vẫn giữ nguyên lượt, dịch vụ, khách và cá. Hủy dòng dịch vụ trước khi thanh toán cần lý do.
- Thanh toán toàn bộ một lần bằng tiền mặt/chuyển khoản/khác; hỗ trợ giảm giá và ghi chú. Khi xác nhận đã thu tiền, hóa đơn đóng và giải phóng ô; không tự thu tiền điện tử. Hóa đơn đã đóng không được sửa từ API nghiệp vụ. Hủy lượt trước thanh toán có lý do, vẫn lưu lịch sử.
- Thu chi theo ngày Việt Nam: doanh thu đã thu, tiền câu và dịch vụ trước giảm, giảm giá, thu theo phương thức, chi phí đã ghi; thu trừ chi đã ghi **không đồng nghĩa với lợi nhuận kế toán**. Lịch sử hóa đơn/chi phí/nhật ký phân trang; xuất CSV UTF-8 BOM mở bằng Excel. Hủy chi phí có lý do, không xóa vết.
- Liệt kê 20 chương trình gần nhất thuộc hồ và tài khoản sở hữu, liên kết sang SORAE TRỰC TIẾP. Cảnh báo khi có giải đang chạy. **Không tự đồng bộ ô, lượt câu, cá, tiền và giải thưởng của hai hệ thống.**

## 2. Quyền truy cập

- URL: `https://sorae.vn/quan-ly-ho-cau`
- Chỉ người dùng đang đăng nhập, active, không suspended/staged, **thuộc chính xác nhóm Discourse có name `chu-ho-cau`** (cấu hình được) mới được truy cập web/API. Admin/mod không có ngoại lệ; muốn dùng cũng cần vào nhóm.
- Chỉ hồ có `owner_id = current_user.id` mới được liệt kê, đọc, sửa, xuất báo cáo. Chủ hồ A không được truy cập ID hồ của B kể cả cùng nhóm. Tất cả ID sản phẩm, nhóm, khách, lượt, hóa đơn, đặt ô được lấy từ scope đúng hồ.
- Đồng điều hành giải đấu không tự có quyền quản lý kinh doanh. Chưa có phân quyền nhân viên theo từng vai trò.
- Menu Quản lý hồ câu chỉ hiển thị nếu thiết lập bật và serializer người dùng xác nhận thành viên nhóm; server kiểm tra lại mọi lần gọi. Khi vừa được thêm/xóa khỏi nhóm, tải lại trình duyệt để menu cập nhật.
- Dữ liệu riêng không xuất hiện ở API công khai của giải đấu. HTTP private/no-store cho controller; không lưu khách/hóa đơn vào localStorage. Server/DB administrator vẫn có quyền quản trị DB theo đặc quyền hệ thống.
- Người quản lý chỉ lưu thông tin khách cần dùng, có sự đồng ý phù hợp. Tránh dữ liệu nhạy cảm trong ghi chú. Phiên bản này cho ngừng khách, không có quy trình xóa/anonymize thông tin khách hàng hoàn chỉnh.

## 3. Cài đặt an toàn

### Điều kiện

- Discourse Docker đang chạy với nền tương thích plugin SORAE TRỰC TIẾP 0.1.26 (migration 7.2, frontend .gjs).
- Plugin `sorae-giai-dau` 0.1.26 đã được cài, bao gồm migration tạo `sorae_fishing_ponds`. Không gỡ plugin Live. Manager dùng model Pond và Tournament của Live, không chỉnh sửa bảng/migration Live. 
- Sao lưu DB, mã plugin và `app.yml`; dựng site staging trước. Không bật Manager lần đầu trên website chính trước khi các kiểm thử staging đã đạt.

### Git repository riêng

1. Giải nén ZIP; toàn bộ nội dung thư mục `sorae-manager/` (bao gồm `plugin.rb` đặt ngay tại root) là repository riêng. Không upload thư mục lồng `sorae-manager/sorae-manager`.
2. Tạo repository Git mới có quyền phù hợp, ví dụ `sorae-manager`, đẩy các tệp lên. Chưa có repository từ gói này; đường dẫn dưới đây chỉ là mẫu, thay bằng địa chỉ thật của bạn.
3. Giữ nguyên lệnh clone SORAE TRỰC TIẾP hiện có trong `/var/discourse/containers/app.yml`, thêm lệnh clone Manager vào cùng hook. Ví dụ minh họa (không thay toàn bộ file):

```yaml
hooks:
  after_code:
    - exec:
        cd: $home/plugins
        cmd:
          # Giữ nguyên các dòng clone hiện có.
          - git clone https://github.com/TAI_KHOAN_CUA_BAN/sorae-manager.git
```

Nếu Git riêng tư, cần cấu hình cơ chế xác thực repo theo quy trình hiện tại; không ghi token vào URL công khai.

4. Rebuild khi đã sao lưu:

```bash
cd /var/discourse
./launcher rebuild app
```

5. Plugin mặc định **tắt**. Vào Admin → Settings → tìm `sorae_manager_enabled` và bật sau khi test staging. Kiểm tra `sorae_manager_owner_group` = `chu-ho-cau` (tên nội bộ, không phải tên hiển thị). Nhóm phải tồn tại và có các chủ hồ cần dùng. Nếu không thấy trang, thử tải lại sau khi kiểm tra quyền.

6. Khi gặp lỗi, tắt setting trước để khóa truy cập nghiệp vụ; xem log Discourse. Không xóa migration hay bảng dữ liệu. Không chạy rollback migration trên site đã có hóa đơn. Nếu phải gỡ plugin, sao lưu và bỏ dòng clone riêng rồi rebuild; bảng quản lý được giữ. Không chỉnh sửa hoặc xóa bảng Sorae Live.

## 4. Sử dụng lần đầu

1. Đăng nhập bằng tài khoản trong nhóm chủ hồ, mở Quản lý hồ câu. Chọn hồ cũ từ SORAE TRỰC TIẾP hoặc + Hồ mới.
2. Kích hoạt quản lý → Thiết lập → đổi số ô/cảnh báo → tạo ít nhất một ca câu (ví dụ 360 phút, giá do hồ quyết định). Không cần thiết lập lại mỗi ngày.
3. Dịch vụ → + Nhóm (Nước uống/Đồ ăn/Cám/Khác...) → + Dịch vụ. Đơn vị lon/chai/suất/gói/cái, giá VNĐ nguyên. Nếu ngừng bán thì bỏ tích đang hoạt động, không phải xóa.
4. Khách quen → + Khách → nhập tên, số điện thoại, nhóm và ghi chú tùy chọn. Tại Nhận ô hoặc Đặt trước, có thể tìm và chọn khách; nếu không cần thì bỏ trống.
5. Điều hành → chọn ô → Nhận ô → chọn ca. Khi khách gọi món, chọn + Dịch vụ, tìm mặt hàng, nhập số lượng. Chọn nối ca, đổi ô, báo/cân cá theo nhu cầu.
6. Trả ô → Thanh toán & trả ô → kiểm tra số phải thu, giảm giá (nếu có), phương thức → xác nhận **đã thực thu tiền**.
7. Thu chi → ngày cần xem; ghi chi phí hôm nay; xuất CSV và đối soát hóa đơn. Hủy khoản ghi nhầm yêu cầu lý do.
8. Để tiếp tục chương trình giải đấu vào tab Giải đấu.

### Quy tắc nghiệp vụ bản đầu

- Đặt trước giữ cứng một ô cho một khách, kể cả giờ dự kiến đến trong tương lai; hủy thủ công nếu khách không tới. Chưa có lịch đặt nhiều khung giờ/chống trùng nhiều ngày, đặt cọc hoặc thanh toán từng phần.
- Nối ca tính từ giờ kết thúc ca hiện tại, không từ thời điểm bấm; nếu gói nối vẫn dẫn tới thời gian đã hết thì hệ thống yêu cầu chọn gói phù hợp hoặc trả ô. Ca hết giờ không tự tính phí, không tự trả ô.
- Cá cân nhập gram; mỗi lượt cân chính xác một con, báo nhiều con được nếu chưa cân. Báo cá hằng ngày lưu riêng; không ảnh báo cá trong bản này.
- Ghi nhận thu theo ngày thanh toán thực tế, chi theo ngày ghi chi. Khoản chưa thu không vào doanh thu. Khi sửa giá, mọi lần thêm mới lấy giá mới.
- Bảng giá và khách có chế độ ngừng hoạt động thay vì xóa; hóa đơn đã thu giữ nguyên. Người dùng không có chức năng điều chỉnh/hoàn tiền sau thanh toán trong Beta.
- Màn hình không tự tải lại toàn bộ trong khi đang nhập; bấm Tải lại để lấy trạng thái thiết bị khác. Đồng hồ ô cập nhật riêng. Khi mất mạng và chưa rõ đã lưu hay chưa, dùng "Gửi lại cùng yêu cầu"; nếu chuyển thiết bị/tải lại hãy kiểm tra hóa đơn và nhật ký trước khi nhập lại. Không có chế độ offline.

## 5. Kỹ thuật

- Tables `sorae_manager_*`: profiles, categories, products, plans, customers, bookings, visits, lines, catches, expenses, events. Các bảng mới tách biệt hoàn toàn; profile gắn ID hồ Live. Migration không đòi FK trực tiếp vào bảng Live để thứ tự migrations của 2 plugin không làm hỏng quá trình; backend bắt buộc tìm hồ Live trước mọi nghiệp vụ.
- PostgreSQL partial unique indexes bảo đảm tối đa một lượt mở/ô và một đặt trước giữ chỗ/ô; check constraints cho thời lượng, giá, số lượng. Một profile row lock tuần tự hóa mọi thay đổi cùng hồ; `revision` bắt các form cũ từ thiết bị khác; request UUID và fingerprint lưu trong audit bảo đảm retry cùng yêu cầu không thu hai lần. Lỗi xung đột 409 yêu cầu tải lại.
- API JSON tương thích mẫu route/plugin của Live, không có public business endpoint; uses Discourse login/CSRF normal. Không tạo/xóa user hay group tự động. URL report.csv cũng qua quyền và scope.
- Dữ liệu VNĐ dùng integer/bigint, không float; cân cá dùng gram. Nghiệp vụ thanh toán được kiểm tra lại server trước khi đóng lượt. CSV chống chuỗi mở đầu bằng dấu công thức Excel.
- Dữ liệu danh mục và khách toàn bộ hồ trả về trong state (giới hạn 100 nhóm, 2.000 mặt hàng, 100 loại ca, 10.000 khách; tối đa 500 ô), báo cáo/lịch sử phân trang. Cần đo hiệu năng thực tế trước khi mở cho nhiều hồ/nhân viên cùng lúc.

## 6. Giới hạn và lộ trình

Đây là **v0.1.0 Beta**, không phải phần mềm kế toán/ERP hoàn chỉnh. Chưa có:
- Quản lý kho, giá vốn, nhập/thả/hao hụt cá, lợi nhuận kế toán.
- Công nợ, tách hóa đơn, đặt cọc, hoàn tiền, tích điểm tự động, mức giá cá nhân hóa theo hạng, thanh toán qua cổng ngân hàng, in hóa đơn điện tử.
- Nhân viên và phân quyền theo hồ, hiển thị ô công khai, đặt ô trực tuyến cho cần thủ, đồng bộ ô/giải/ảnh với Live, tự động đồng bộ thời gian thực nhiều máy.
- Công cụ xóa/anonymize dữ liệu cá nhân; cần quy trình riêng khi triển khai vận hành thật.

Không có dữ liệu minh họa tự chèn vào DB, giá do hồ chọn. Không thay đổi bất kỳ tệp nào của plugin v0.1.26.
