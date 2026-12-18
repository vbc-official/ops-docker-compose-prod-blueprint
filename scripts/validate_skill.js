#!/usr/bin/env node
"use strict";

const fs = require("fs");
const path = require("path");

const SKILL_SPEC = {
  "id": "429",
  "slug": "ops-docker-compose-prod-blueprint",
  "title": "Thiết kế Docker Compose chuẩn Production (Healthcheck, Non-root, Log rotate)",
  "description": "Xây dựng tệp docker-compose.yml và Dockerfile chuẩn Production: đa tầng (Multi-stage build) giảm kích thước image, chạy tiến trình bằng user không phải root, thiết lập healthcheck, giới hạn CPU/RAM, tách mạng nội bộ và xoay vòng log tránh tràn ổ cứng.",
  "category": "Hạ tầng Cloud, VPS, DevOps & SecOps",
  "language": "vi",
  "nd30Compliant": false,
  "inputsRequired": [
    {
      "field": "Ngôn ngữ và Stack ứng dụng",
      "detail": "Node.js, Python, Go hoặc PHP kèm các dịch vụ phụ thuộc (PostgreSQL, Redis, Worker)."
    },
    {
      "field": "Tài nguyên VPS khả dụng",
      "detail": "Tổng số vCPU, dung lượng RAM và dung lượng ổ đĩa để chia hạn mức (deploy.resources.limits)."
    },
    {
      "field": "Chính sách lưu trữ dữ liệu",
      "detail": "Đường dẫn bind mount hoặc named volume cho dữ liệu bền vững (DB, uploads)."
    },
    {
      "field": "Endpoint kiểm tra sức khỏe",
      "detail": "Đường dẫn HTTP (ví dụ /healthz) hoặc lệnh CLI để khai báo healthcheck."
    }
  ],
  "workflowSteps": [
    {
      "stepTitle": "Tối ưu Dockerfile với Multi-stage build và Non-root user",
      "actions": [
        "Tách giai đoạn builder (cài devDependencies, biên dịch code) và giai đoạn runner (chỉ giữ runtime tối thiểu như alpine/slim và artifact đã build).",
        "Tạo user/group riêng (addgroup -S app && adduser -S app -G app), chuyển quyền sở hữu thư mục làm việc và khai báo USER app trước CMD."
      ]
    },
    {
      "stepTitle": "Thiết kế mạng tách biệt và ẩn cổng cơ sở dữ liệu",
      "actions": [
        "Tạo mạng nội bộ backend (internal: true nếu không cần ra Internet) cho app nói chuyện với DB/Redis, và mạng proxy cho Reverse Proxy giao tiếp với app.",
        "Loại bỏ mục ports trên container PostgreSQL/Redis hoặc chỉ bind 127.0.0.1:5432:5432 để không bị lộ ra ngoài qua iptables của Docker."
      ]
    },
    {
      "stepTitle": "Cấu hình Healthcheck và thứ tự khởi động phụ thuộc",
      "actions": [
        "Thêm khối healthcheck cho mọi service (ví dụ pg_isready cho Postgres, redis-cli ping cho Redis, curl/wget hoặc node script cho App).",
        "Sử dụng depends_on với condition: service_healthy để ứng dụng chỉ khởi động khi database đã sẵn sàng nhận kết nối."
      ]
    },
    {
      "stepTitle": "Giới hạn tài nguyên và xoay vòng nhật ký (Log Rotation)",
      "actions": [
        "Cấu hình logging: driver: json-file với options: max-size: '20m', max-file: '5' cho từng service (hoặc cấu hình toàn cục tại /etc/docker/daemon.json).",
        "Đặt mem_limit / cpus (hoặc deploy.resources.limits) và restart: unless-stopped cùng security_opt: [no-new-privileges:true]."
      ]
    },
    {
      "stepTitle": "Kiểm thử triển khai và xác minh vận hành",
      "actions": [
        "Chạy docker compose config để xác thực cú pháp và biến môi trường trước khi khởi chạy.",
        "Kiểm tra docker ps (cột STATUS phải là healthy), kiểm tra user chạy trong container bằng docker exec <container> id và xác nhận log không vượt ngưỡng."
      ]
    }
  ],
  "rules": [
    "Công thức giới hạn log tối đa: Dung lượng log tối đa toàn hệ thống = Số service x max-size x max-file (ví dụ 5 service x 20MB x 5 file = 500MB).",
    "Quy tắc Bảo mật cổng Docker: Mọi service nội bộ không bao giờ dùng ports: ['5432:5432']; chỉ dùng expose hoặc bind 127.0.0.1.",
    "Không dùng tag :latest trong Production; luôn ghim phiên bản cụ thể (ví dụ postgres:16.4-alpine)."
  ],
  "pitfalls": [
    "Không cấu hình log rotation khiến file *-json.log trong /var/lib/docker/containers/ ăn hết 100% ổ cứng sau vài tuần.",
    "Dùng alpine image nhưng quên cài curl/wget khiến lệnh healthcheck thất bại liên tục và container bị đánh dấu unhealthy.",
    "Chép tệp .env hoặc .git vào image do thiếu tệp .dockerignore chuẩn."
  ],
  "checklist": [
    "Dockerfile Multi-stage đã loại bỏ devDependencies và chạy dưới user non-root.",
    "Tệp .dockerignore loại trừ node_modules, .git, .env, logs.",
    "Tệp docker-compose.yml có đủ healthcheck, depends_on service_healthy, logging max-size/max-file và giới hạn tài nguyên.",
    "Toàn bộ container đạt trạng thái Up (healthy) và không phơi bày cổng DB ra 0.0.0.0."
  ]
};

function buildTemplate() {
  const tpl = {};
  for (const item of SKILL_SPEC.inputsRequired) {
    tpl[item.field] = "";
  }
  return tpl;
}

function validateInput(payload) {
  const present = [];
  const missing = [];
  for (const item of SKILL_SPEC.inputsRequired) {
    const val = payload[item.field];
    if (val === undefined || val === null || String(val).trim() === "") missing.push(item.field);
    else present.push(item.field);
  }
  const total = SKILL_SPEC.inputsRequired.length;
  const score = total > 0 ? Math.round((present.length / total) * 1000) / 10 : 100;
  return { slug: SKILL_SPEC.slug, ready: missing.length === 0, readinessPercent: score, presentFields: present, missingFields: missing };
}

function main() {
  const args = process.argv.slice(2);
  const tplIdx = args.indexOf("--template");
  if (tplIdx !== -1 && args[tplIdx + 1]) {
    const target = path.resolve(args[tplIdx + 1]);
    fs.writeFileSync(target, JSON.stringify(buildTemplate(), null, 2) + "\n", "utf8");
    console.log("Created template:", target);
    return;
  }
  const valIdx = args.indexOf("--validate");
  if (valIdx !== -1 && args[valIdx + 1]) {
    const result = validateInput(JSON.parse(fs.readFileSync(path.resolve(args[valIdx + 1]), "utf8")));
    console.log(JSON.stringify(result, null, 2));
    if (!result.ready) process.exitCode = 2;
    return;
  }
  if (args.includes("--checklist")) {
    SKILL_SPEC.checklist.forEach((item, i) => console.log(`${i + 1}. [ ] ${item}`));
    return;
  }
  console.log(JSON.stringify({
    id: SKILL_SPEC.id,
    slug: SKILL_SPEC.slug,
    title: SKILL_SPEC.title,
    category: SKILL_SPEC.category,
    requiredFields: SKILL_SPEC.inputsRequired.map((x) => x.field),
  }, null, 2));
}

if (require.main === module) {
  main();
}

module.exports = { SKILL_SPEC, buildTemplate, validateInput };
