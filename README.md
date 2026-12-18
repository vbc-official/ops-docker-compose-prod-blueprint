# Thiết kế Docker Compose chuẩn Production (Healthcheck, Non-root, Log rotate)

> **Nhóm chuyên môn:** Hạ tầng Cloud, VPS, DevOps & SecOps | **Kho độc lập:** `vbc-official/ops-docker-compose-prod-blueprint` | **Giấy phép:** MIT

Xây dựng tệp docker-compose.yml và Dockerfile chuẩn Production: đa tầng (Multi-stage build) giảm kích thước image, chạy tiến trình bằng user không phải root, thiết lập healthcheck, giới hạn CPU/RAM, tách mạng nội bộ và xoay vòng log tránh tràn ổ cứng.

---

## 1. Chức năng cốt lõi của Skill

Skill này giúp AI Agent và người dùng thực hiện trọn vẹn nghiệp vụ **Thiết kế Docker Compose chuẩn Production (Healthcheck, Non-root, Log rotate)** theo quy trình chuẩn hóa:
1. **Kiểm tra & thu thập đủ đầu vào bắt buộc:** Tự động rà soát 4 trường dữ liệu đầu vào trước khi xử lý.
2. **Thực thi theo quy trình 5 bước chuẩn:** Dẫn dắt từng bước từ phân tích điều kiện, áp dụng căn cứ pháp lý đến hoàn thiện hồ sơ/kết quả đầu ra.
3. **Kiểm soát rủi ro & nghiệm thu:** Áp dụng các quy tắc kiểm soát bắt buộc, cảnh báo lỗi thường gặp và xuất checklist nghiệm thu 4 điểm.

## 2. Khi nào kích hoạt & Câu lệnh gọi mẫu

- Đưa ứng dụng đang chạy docker-compose bản dev lên môi trường Production trên VPS hoặc VM.
- Gặp sự cố ổ cứng VPS đầy 100% do log container Docker phình to không kiểm soát.
- Cần chuẩn hóa cấu trúc container để vượt qua đánh giá bảo mật (không chạy root, không phơi bày cổng DB).

**Ví dụ câu lệnh gọi AI Agent (Prompt mẫu):**
- *"Áp dụng skill `ops-docker-compose-prod-blueprint` để thực hiện: Thiết kế Docker Compose chuẩn Production (Healthcheck, Non-root, Log rotate)."*
- *"Kiểm tra dữ liệu đầu vào và lập checklist nghiệm thu cho nghiệp vụ Thiết kế Docker Compose chuẩn Production (Healthcheck, Non-root, Log rotate)."*
- *"Hướng dẫn chi tiết từng bước và cảnh báo lỗi thường gặp khi làm Thiết kế Docker Compose chuẩn Production (Healthcheck, Non-root, Log rotate)."*

## 3. Căn cứ pháp lý & Chuẩn nghiệp vụ

- CIS Docker Benchmark về cấu hình runtime container an toàn (non-root user, read-only rootfs, no-new-privileges).
- Docker Official Best Practices cho Dockerfile Multi-stage build và Compose Production.
- Nguyên tắc 12-Factor App về tách biệt cấu hình môi trường và quản lý log dạng stdout/stderr.

## 4. Dữ liệu đầu vào cần chuẩn bị

| Trường dữ liệu | Mô tả & Yêu cầu cụ thể |
| :--- | :--- |
| **Ngôn ngữ và Stack ứng dụng** | Node.js, Python, Go hoặc PHP kèm các dịch vụ phụ thuộc (PostgreSQL, Redis, Worker). |
| **Tài nguyên VPS khả dụng** | Tổng số vCPU, dung lượng RAM và dung lượng ổ đĩa để chia hạn mức (deploy.resources.limits). |
| **Chính sách lưu trữ dữ liệu** | Đường dẫn bind mount hoặc named volume cho dữ liệu bền vững (DB, uploads). |
| **Endpoint kiểm tra sức khỏe** | Đường dẫn HTTP (ví dụ /healthz) hoặc lệnh CLI để khai báo healthcheck. |

**Mẫu JSON đầu vào (`input.json`):**
```json
{
  "Ngôn ngữ và Stack ứng dụng": "<Node.js, Python, Go hoặc PHP kèm các dịch vụ phụ>",
  "Tài nguyên VPS khả dụng": "<Tổng số vCPU, dung lượng RAM và dung lượng ổ đĩa>",
  "Chính sách lưu trữ dữ liệu": "<Đường dẫn bind mount hoặc named volume cho dữ li>",
  "Endpoint kiểm tra sức khỏe": "<Đường dẫn HTTP (ví dụ /healthz) hoặc lệnh CLI để>"
}
```

## 5. Quy trình thực hiện chi tiết từng bước

### Bước 1: Tối ưu Dockerfile với Multi-stage build và Non-root user
  - Tách giai đoạn builder (cài devDependencies, biên dịch code) và giai đoạn runner (chỉ giữ runtime tối thiểu như alpine/slim và artifact đã build).
  - Tạo user/group riêng (addgroup -S app && adduser -S app -G app), chuyển quyền sở hữu thư mục làm việc và khai báo USER app trước CMD.

### Bước 2: Thiết kế mạng tách biệt và ẩn cổng cơ sở dữ liệu
  - Tạo mạng nội bộ backend (internal: true nếu không cần ra Internet) cho app nói chuyện với DB/Redis, và mạng proxy cho Reverse Proxy giao tiếp với app.
  - Loại bỏ mục ports trên container PostgreSQL/Redis hoặc chỉ bind 127.0.0.1:5432:5432 để không bị lộ ra ngoài qua iptables của Docker.

### Bước 3: Cấu hình Healthcheck và thứ tự khởi động phụ thuộc
  - Thêm khối healthcheck cho mọi service (ví dụ pg_isready cho Postgres, redis-cli ping cho Redis, curl/wget hoặc node script cho App).
  - Sử dụng depends_on với condition: service_healthy để ứng dụng chỉ khởi động khi database đã sẵn sàng nhận kết nối.

### Bước 4: Giới hạn tài nguyên và xoay vòng nhật ký (Log Rotation)
  - Cấu hình logging: driver: json-file với options: max-size: '20m', max-file: '5' cho từng service (hoặc cấu hình toàn cục tại /etc/docker/daemon.json).
  - Đặt mem_limit / cpus (hoặc deploy.resources.limits) và restart: unless-stopped cùng security_opt: [no-new-privileges:true].

### Bước 5: Kiểm thử triển khai và xác minh vận hành
  - Chạy docker compose config để xác thực cú pháp và biến môi trường trước khi khởi chạy.
  - Kiểm tra docker ps (cột STATUS phải là healthy), kiểm tra user chạy trong container bằng docker exec <container> id và xác nhận log không vượt ngưỡng.

## 6. Công thức, Định mức & Quy tắc kiểm soát

- Công thức giới hạn log tối đa: Dung lượng log tối đa toàn hệ thống = Số service x max-size x max-file (ví dụ 5 service x 20MB x 5 file = 500MB).
- Quy tắc Bảo mật cổng Docker: Mọi service nội bộ không bao giờ dùng ports: ['5432:5432']; chỉ dùng expose hoặc bind 127.0.0.1.
- Không dùng tag :latest trong Production; luôn ghim phiên bản cụ thể (ví dụ postgres:16.4-alpine).

## 7. Lỗi thường gặp & Checklist nghiệm thu

### Lỗi thực tế cần tránh
- [!] Không cấu hình log rotation khiến file *-json.log trong /var/lib/docker/containers/ ăn hết 100% ổ cứng sau vài tuần.
- [!] Dùng alpine image nhưng quên cài curl/wget khiến lệnh healthcheck thất bại liên tục và container bị đánh dấu unhealthy.
- [!] Chép tệp .env hoặc .git vào image do thiếu tệp .dockerignore chuẩn.

### Checklist đầu ra bắt buộc
- [ ] Dockerfile Multi-stage đã loại bỏ devDependencies và chạy dưới user non-root.
- [ ] Tệp .dockerignore loại trừ node_modules, .git, .env, logs.
- [ ] Tệp docker-compose.yml có đủ healthcheck, depends_on service_healthy, logging max-size/max-file và giới hạn tài nguyên.
- [ ] Toàn bộ container đạt trạng thái Up (healthy) và không phơi bày cổng DB ra 0.0.0.0.

## 8. Hướng dẫn Cài đặt & Cấu trúc Kho

### Cài đặt trực tiếp vào dự án / công cụ AI
```bash
git clone https://github.com/vbc-official/ops-docker-compose-prod-blueprint.git
```

- **Antigravity Plugin:** chép thư mục này vào `%USERPROFILE%\.gemini\config\plugins\ops-docker-compose-prod-blueprint` (Windows) hoặc `~/.gemini/config/plugins/ops-docker-compose-prod-blueprint` (macOS/Linux).
- **Standalone Skill (Antigravity / Claude Code / Codex / Cursor / Gemini CLI):** chép `skills/ops-docker-compose-prod-blueprint/` vào `.agents/skills/ops-docker-compose-prod-blueprint` hoặc `.claude/skills/ops-docker-compose-prod-blueprint`.

### Cấu trúc tệp trong Repository
```text
ops-docker-compose-prod-blueprint/
├── SKILL.md                              # Hướng dẫn chuẩn cho AI Agent (YAML + 6 mục)
├── skills/ops-docker-compose-prod-blueprint/SKILL.md         # Bản tương thích Plugin/Agents
├── plugin.json                           # Metadata Antigravity Plugin
├── README.md                             # Tài liệu hướng dẫn đầy đủ
└── assets/icon.svg
```

## Giấy phép

MIT License - Copyright (c) 2026 Vietnam Enterprise Community Development Co., Ltd. (VBC).
