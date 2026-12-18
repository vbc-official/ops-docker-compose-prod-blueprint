#!/usr/bin/env bash
set -euo pipefail

SKILL_ID="429"
SKILL_SLUG="ops-docker-compose-prod-blueprint"
REPO_URL="https://github.com/vbc-official/ops-docker-compose-prod-blueprint.git"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

show_help() {
  cat <<EOF
Usage: bash scripts/quickstart.sh [--info | --inputs | --checklist | --template FILE | --validate FILE | --install DIR]
Skill: [${SKILL_ID}] ${SKILL_SLUG}
EOF
}

show_info() {
  printf 'Skill ID: %s\n' "${SKILL_ID}"
  printf 'Slug:     %s\n' "${SKILL_SLUG}"
  printf 'Repo:     %s\n' "${REPO_URL}"
}

show_inputs() {
  printf 'Required inputs for %s:\n' "${SKILL_SLUG}"
  printf '  - %s: %s\n' "Ngôn ngữ và Stack ứng dụng" "Node.js, Python, Go hoặc PHP kèm các dịch vụ phụ thuộc (PostgreSQL, Redis, Worker)."
  printf '  - %s: %s\n' "Tài nguyên VPS khả dụng" "Tổng số vCPU, dung lượng RAM và dung lượng ổ đĩa để chia hạn mức (deploy.resources.limits)."
  printf '  - %s: %s\n' "Chính sách lưu trữ dữ liệu" "Đường dẫn bind mount hoặc named volume cho dữ liệu bền vững (DB, uploads)."
  printf '  - %s: %s\n' "Endpoint kiểm tra sức khỏe" "Đường dẫn HTTP (ví dụ /healthz) hoặc lệnh CLI để khai báo healthcheck."
}

show_checklist() {
  printf 'Verification checklist for %s:\n' "${SKILL_SLUG}"
  printf '%s\n' "1. [ ] Dockerfile Multi-stage đã loại bỏ devDependencies và chạy dưới user non-root."
  printf '%s\n' "2. [ ] Tệp .dockerignore loại trừ node_modules, .git, .env, logs."
  printf '%s\n' "3. [ ] Tệp docker-compose.yml có đủ healthcheck, depends_on service_healthy, logging max-size/max-file và giới hạn tài nguyên."
  printf '%s\n' "4. [ ] Toàn bộ container đạt trạng thái Up (healthy) và không phơi bày cổng DB ra 0.0.0.0."
}

MODE="${1:---info}"
case "${MODE}" in
  --help|-h) show_help ;;
  --info) show_info ;;
  --inputs) show_inputs ;;
  --checklist) show_checklist ;;
  --playbook)
    printf 'Workflow Playbook for %s:\n' "${SKILL_SLUG}"
  printf '%s\n' "1. Tối ưu Dockerfile với Multi-stage build và Non-root user"
  printf '   - %s\n' "Tách giai đoạn builder (cài devDependencies, biên dịch code) và giai đoạn runner (chỉ giữ runtime tối thiểu như alpine/slim và artifact đã build)."
  printf '   - %s\n' "Tạo user/group riêng (addgroup -S app && adduser -S app -G app), chuyển quyền sở hữu thư mục làm việc và khai báo USER app trước CMD."
  printf '%s\n' "2. Thiết kế mạng tách biệt và ẩn cổng cơ sở dữ liệu"
  printf '   - %s\n' "Tạo mạng nội bộ backend (internal: true nếu không cần ra Internet) cho app nói chuyện với DB/Redis, và mạng proxy cho Reverse Proxy giao tiếp với app."
  printf '   - %s\n' "Loại bỏ mục ports trên container PostgreSQL/Redis hoặc chỉ bind 127.0.0.1:5432:5432 để không bị lộ ra ngoài qua iptables của Docker."
  printf '%s\n' "3. Cấu hình Healthcheck và thứ tự khởi động phụ thuộc"
  printf '   - %s\n' "Thêm khối healthcheck cho mọi service (ví dụ pg_isready cho Postgres, redis-cli ping cho Redis, curl/wget hoặc node script cho App)."
  printf '   - %s\n' "Sử dụng depends_on với condition: service_healthy để ứng dụng chỉ khởi động khi database đã sẵn sàng nhận kết nối."
  printf '%s\n' "4. Giới hạn tài nguyên và xoay vòng nhật ký (Log Rotation)"
  printf '   - %s\n' "Cấu hình logging: driver: json-file với options: max-size: '20m', max-file: '5' cho từng service (hoặc cấu hình toàn cục tại /etc/docker/daemon.json)."
  printf '   - %s\n' "Đặt mem_limit / cpus (hoặc deploy.resources.limits) và restart: unless-stopped cùng security_opt: [no-new-privileges:true]."
  printf '%s\n' "5. Kiểm thử triển khai và xác minh vận hành"
  printf '   - %s\n' "Chạy docker compose config để xác thực cú pháp và biến môi trường trước khi khởi chạy."
  printf '   - %s\n' "Kiểm tra docker ps (cột STATUS phải là healthy), kiểm tra user chạy trong container bằng docker exec <container> id và xác nhận log không vượt ngưỡng."
    printf '\nRules & Guardrails:\n'
  printf '  * %s\n' "Công thức giới hạn log tối đa: Dung lượng log tối đa toàn hệ thống = Số service x max-size x max-file (ví dụ 5 service x 20MB x 5 file = 500MB)."
  printf '  * %s\n' "Quy tắc Bảo mật cổng Docker: Mọi service nội bộ không bao giờ dùng ports: ['5432:5432']; chỉ dùng expose hoặc bind 127.0.0.1."
  printf '  * %s\n' "Không dùng tag :latest trong Production; luôn ghim phiên bản cụ thể (ví dụ postgres:16.4-alpine)."
    ;;
  --template)
    OUT_FILE="${2:-input-template.json}"
    if command -v python >/dev/null 2>&1; then python "${SCRIPT_DIR}/run_skill.py" --template "${OUT_FILE}"; else node "${SCRIPT_DIR}/validate_skill.js" --template "${OUT_FILE}"; fi
    ;;
  --validate)
    IN_FILE="${2:?Missing input JSON file path}"
    if command -v python >/dev/null 2>&1; then python "${SCRIPT_DIR}/run_skill.py" --validate "${IN_FILE}"; else node "${SCRIPT_DIR}/validate_skill.js" --validate "${IN_FILE}"; fi
    ;;
  --install)
    TARGET_DIR="${2:-.agents/skills/${SKILL_SLUG}}"
    git clone "${REPO_URL}" "${TARGET_DIR}"
    ;;
  *)
    show_help
    exit 1
    ;;
esac
