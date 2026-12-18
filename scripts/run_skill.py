#!/usr/bin/env python3
"""Python runner and input validator for ops-docker-compose-prod-blueprint."""

import argparse
import json
import sys
from pathlib import Path
from typing import Any, Dict, List

SKILL_SPEC: Dict[str, Any] = json.loads(r"""{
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
}""")


def build_template() -> Dict[str, str]:
    """Create starter JSON keyed by every required field."""
    return {item["field"]: "" for item in SKILL_SPEC["inputsRequired"]}


def validate_payload(payload: Dict[str, Any]) -> Dict[str, Any]:
    """Validate input JSON against required fields."""
    missing: List[str] = []
    present: List[str] = []
    for item in SKILL_SPEC["inputsRequired"]:
        field = item["field"]
        val = payload.get(field)
        if val is None or (isinstance(val, str) and not val.strip()):
            missing.append(field)
        else:
            present.append(field)
    total = len(SKILL_SPEC["inputsRequired"])
    score = round((len(present) / total) * 100, 1) if total else 100.0
    return {
        "skill": SKILL_SPEC["slug"],
        "ready": len(missing) == 0,
        "readinessPercent": score,
        "presentFields": present,
        "missingFields": missing,
    }


def render_runbook(payload: Dict[str, Any]) -> str:
    """Render structured Markdown runbook from supplied inputs."""
    lines = [
        f"# Runbook: [{SKILL_SPEC['id']}] {SKILL_SPEC['title']}",
        f"- Category: {SKILL_SPEC['category']}",
        "",
        "## Provided Inputs",
    ]
    for item in SKILL_SPEC["inputsRequired"]:
        field = item["field"]
        lines.append(f"- **{field}**: {payload.get(field, '<missing>')}")
    lines.append("")
    lines.append("## Workflow Steps")
    for idx, step in enumerate(SKILL_SPEC["workflowSteps"], start=1):
        lines.append(f"{idx}. **{step['stepTitle']}**")
        for act in step["actions"]:
            lines.append(f"   - {act}")
    lines.append("")
    lines.append("## Checklist")
    for chk in SKILL_SPEC["checklist"]:
        lines.append(f"- [ ] {chk}")
    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(description=f"Runner for {SKILL_SPEC['slug']}")
    parser.add_argument("--info", action="store_true")
    parser.add_argument("--checklist", action="store_true")
    parser.add_argument("--template", metavar="FILE")
    parser.add_argument("--validate", metavar="FILE")
    parser.add_argument("--runbook", metavar="FILE")
    args = parser.parse_args()

    if args.template:
        out_path = Path(args.template)
        out_path.write_text(json.dumps(build_template(), indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        print(f"Wrote starter input template to {out_path}")
        return 0
    if args.validate:
        data = json.loads(Path(args.validate).read_text(encoding="utf-8"))
        report = validate_payload(data)
        print(json.dumps(report, indent=2, ensure_ascii=False))
        return 0 if report["ready"] else 2
    if args.runbook:
        data = json.loads(Path(args.runbook).read_text(encoding="utf-8"))
        print(render_runbook(data))
        return 0
    if args.checklist:
        for idx, chk in enumerate(SKILL_SPEC["checklist"], start=1):
            print(f"{idx}. [ ] {chk}")
        return 0

    print(json.dumps({
        "id": SKILL_SPEC["id"],
        "slug": SKILL_SPEC["slug"],
        "title": SKILL_SPEC["title"],
        "category": SKILL_SPEC["category"],
        "requiredInputCount": len(SKILL_SPEC["inputsRequired"]),
        "workflowStepCount": len(SKILL_SPEC["workflowSteps"]),
    }, indent=2, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
