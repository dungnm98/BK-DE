# Kiểm chứng Lab 1

Các truy vấn kiểm chứng nằm cuối `sql/student/01_create_oltp.sql`:

1. Đếm bảng nền trong schema `core` (kết quả mong đợi: `6`).
2. Liệt kê các cột và bảng đích của toàn bộ foreign key.
3. Chèn category có ID sai định dạng trong một khối `DO`; constraint `CHECK` phải từ chối và in thông báo `verification passed`.

## Trạng thái chạy

Chưa có bằng chứng chạy PostgreSQL trong môi trường hiện tại: `docker`, `psql`, `pg_ctl` và `initdb` không khả dụng trong PATH. Hãy chạy `docker compose up -d postgres`, sau đó thực thi `sql/student/01_create_oltp.sql` bằng DBeaver hoặc `psql`; lưu output của ba kiểm chứng ở đây trước khi nộp. Script không thêm seed data.
