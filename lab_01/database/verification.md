# Kết quả kiểm chứng Lab 1

Đã chạy `sql/student/01_create_oltp.sql` trên PostgreSQL bằng DBeaver.

## Kết quả

- Số bảng trong schema `core`: **6**.
- Số quan hệ khóa ngoại: **5** — sản phẩm → danh mục; đơn hàng → khách hàng; dòng hàng → đơn hàng; dòng hàng → sản phẩm; thanh toán → đơn hàng.
- Bản ghi thử có mã danh mục sai định dạng bị constraint `CHECK` từ chối; Output của DBeaver báo kiểm chứng thành công.
- Script không nạp dữ liệu mẫu.

Lưu ảnh chụp ba kết quả từ DBeaver vào thư mục này hoặc `database/evidence/` để nộp kèm bài.
