# SORAE MANAGER v0.4.9.1 Beta – Hotfix mobile

- Sửa riêng Thiết lập → Thông tin & giá ca → danh sách ca câu và nhóm ca.
- Nguyên nhân: tên ca, giá, Sửa, Xóa, ↑, ↓ cùng nằm trong flex row không có chỗ xuống dòng.
- Desktop: các nút được gom thành nhóm, cho phép xuống dòng khi vùng chứa hẹp.
- Mobile: tên ca và trạng thái ở phần thông tin, giá riêng; nút thao tác xuống hàng dưới. Dưới 380px giá cũng có hàng riêng.
- Không đổi bất kỳ handler, quyền, nghiệp vụ, dữ liệu hay migration nào. CSS cũ giữ nguyên; chỉ bổ sung CSS giới hạn đúng nhóm ca. Version API/UI cập nhật để nhận diện hotfix.
- Kiểm tra: 12 script Node, 16 kiểm tra quy tắc và 579 kiểm tra cấu trúc đạt; đối chiếu handler và disabled, thẻ HTML phần sửa đạt. Chưa chạy trên Safari/iPhone thật hay Discourse production.

## Cập nhật
Dùng Patch-only nếu GitHub đang ở 0.4.9. Chép đè theo đường dẫn, commit/push rồi SSH:
```bash
cd /var/discourse
./launcher rebuild app
```
Tải lại website, kiểm tra phiên bản 0.4.9.1 ở Thiết lập. Không có migration mới.
