# Kiểm chứng Lab 1

Schema đã được cập nhật để khớp cấu trúc seed CSV của Lab 2. Kết quả kiểm chứng trước đó không còn đại diện cho phiên bản schema mới; cần chạy lại `sql/student/01_create_oltp.sql` trên PostgreSQL và lưu bằng chứng mới.

## Kết quả mong đợi

- Số bảng trong schema `core`: **6**.
- Số quan hệ khóa ngoại: **6** — danh mục cha → danh mục; sản phẩm → danh mục; đơn hàng → khách hàng; dòng hàng → đơn hàng; dòng hàng → sản phẩm; thanh toán → đơn hàng.
- Bản ghi thử có mã danh mục sai định dạng bị constraint `CHECK` từ chối.
- Script chỉ tạo schema và kiểm chứng constraint, không nạp seed CSV.

Lưu ảnh chụp kết quả mới từ DBeaver vào thư mục này hoặc `database/evidence/` để nộp kèm bài.
