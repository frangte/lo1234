# Deploy lo1234

| Phần | Ở đâu | Địa chỉ |
|---|---|---|
| API Go (WebSocket) | server Linux của bạn, Caddy lo HTTPS | `https://api.lo1234.tinymap.live`, `wss://api.lo1234.tinymap.live/ws` |
| Web (React) | Render, static site | `https://lo1234.tinymap.live` |
| App mobile | build với `--dart-define=WS_URL=wss://api.lo1234.tinymap.live/ws` | |

## 1. DNS

- `api.lo1234` → bản ghi **A** trỏ về IP server.
- `lo1234` → bản ghi **CNAME** trỏ về `lo1234-web.onrender.com` (Render hiện tên chính xác ở mục Custom Domains).

Nếu DNS nằm ở Cloudflare và bạn bật proxy (đám mây cam) cho `api.lo1234`: đặt SSL/TLS mode là **Full (strict)**, bật **Network → WebSockets**, và chạy setup với `BEHIND_CLOUDFLARE=1`. Bật thêm **Rules → Managed Transforms → Add visitor location headers** để app đoán được tỉnh.

## 2. API (lần đầu)

Server Ubuntu/Debian, đăng nhập SSH được bằng key, có quyền root hoặc sudo, mở cổng 80 và 443.

```bash
DEPLOY_HOST=root@<IP> ./deploy/deploy-api.sh setup     # cài Caddy, tạo user, systemd, cấu hình
DEPLOY_HOST=root@<IP> ./deploy/deploy-api.sh           # test, build, upload, restart, kiểm tra
```

Thêm `BEHIND_CLOUDFLARE=1` trước lệnh `setup` nếu dùng proxy Cloudflare. Script tự nhận server là amd64 hay arm64. Máy chưa cài Go thì script dùng file build sẵn trong `deploy/build/`.

## 3. API (các lần sau)

```bash
DEPLOY_HOST=root@<IP> ./deploy/deploy-api.sh           # deploy bản mới
DEPLOY_HOST=root@<IP> ./deploy/deploy-api.sh status    # trạng thái + số người online
DEPLOY_HOST=root@<IP> ./deploy/deploy-api.sh logs      # xem log
DEPLOY_HOST=root@<IP> ./deploy/deploy-api.sh rollback  # quay về bản trước
```

Script tự chạy test trước khi build, giữ bản cũ để rollback, và tự quay lại bản cũ nếu bản mới không khởi động được.

Trên server:
- Cấu hình: `/etc/lo1234/api.env` (có `ADMIN_TOKEN` để xem báo cáo qua `/api/admin/reports`).
- Dữ liệu: `/var/lib/lo1234` (báo cáo, metadata, danh sách chặn). Nhớ backup thư mục này.

## 4. Web trên Render

1. Đẩy repo lên GitHub.
2. Render → **New → Blueprint** → chọn repo. Render đọc `render.yaml` ở thư mục gốc.
3. Render build `web/` với `VITE_WS_URL=wss://api.lo1234.tinymap.live/ws` và gắn domain `lo1234.tinymap.live`.
4. Sau đó mỗi lần push vào nhánh chính, Render tự deploy lại khi có thay đổi trong `web/` hoặc `shared/`.
