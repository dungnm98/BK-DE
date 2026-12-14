# Lab Buổi 2

Hoàn thiện các bước trong `labs/session_02.md` sau giờ học. Giữ và cập nhật cùng repo đã dùng trên lớp; nộp mã nguồn, kết quả kiểm chứng và các artifact mà lab yêu cầu. Đáp án được phát trước buổi kế tiếp.

## Chuẩn bị và nạp seed

1. Đảm bảo Docker Desktop đang chạy. Lab 2 dùng PostgreSQL của Lab 1 để tránh tạo container thứ hai trên cổng `5432`.
2. Mở Git Bash hoặc WSL tại thư mục repo, chạy `cd lab_02` rồi `bash scripts/bootstrap.sh`.
3. Lần đầu chạy, script tạo `.env` từ `.env.example`. Không commit `.env`.
4. Script khởi động PostgreSQL bằng `lab_01/docker-compose.yml`, tạo schema từ `lab_01/sql/student/01_create_oltp.sql`, nạp sáu CSV và in số dòng đã nạp.

**Lưu ý:** bootstrap xóa schema `core` và `mart` trước khi dựng lại. Chạy lại sẽ xóa dữ liệu hiện có trong hai schema này.

Số dòng seed hiện tại cần thấy sau khi nạp: categories **20**, customers **1.000**, products **500**, orders **5.000**, order_items **12.717**, payments **4.517**. Trong DBeaver, làm mới kết nối `ecommerce` để truy vấn các bảng trong schema `core`.

Sau khi nạp thành công, hoàn thiện `sql/student/02_exercises_basic.sql`, lưu kết quả truy vấn/bằng chứng trong repo và làm các bước còn lại ở `labs/session_02.md`.
