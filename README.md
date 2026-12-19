# alo1234 💬

Hai người lạ. Một cuộc tám. Bản clone tính năng của twostranger.com, UI thuần Việt.

- **backend/**: Go + WebSocket (gorilla/websocket). Không cần database.
- **web/**: React + Vite + TypeScript, CSS thuần.
- **mobile/**: app iOS/Android bằng Flutter, xem `mobile/README.md`.
- **shared/**: phần lõi TypeScript (kết nối, trạng thái, 34 tỉnh) mà web dùng.
- **docs/protocol.md**: giao thức WebSocket, web và mobile dùng chung.

## Tính năng

| | |
|---|---|
| Ghép ngẫu nhiên 1-1 | Hàng đợi trong RAM. Không ghép lại người mình đã báo cáo (theo device-id + IP) |
| Chat chữ | Hiện "đang gõ", tối đa 1000 ký tự, chống spam 3 tin/giây |
| Next / Rời | Next phải bấm 2 lần ("Chắc chưa?") |
| 4 game | Ca-rô 3x3, Thả 4, Oẳn tù tì, Bạn chọn cái nào. Server tính kết quả, không gian lận được |
| Làm bạn | Cả hai cùng bấm thì giữ liên lạc 30 ngày. Nhắn được khi cả hai cùng online, lịch sử lưu trên máy |
| Báo cáo | Lưu đoạn chat bị báo cáo để kiểm duyệt. 5 lần bị báo cáo trong 24h thì khoá 1 tiếng |
| 18+ | Hỏi xác nhận tuổi lần đầu. Có trang Điều khoản / Quyền riêng tư |

## Lưu dữ liệu gì

Server **không lưu nội dung chat**, chỉ lưu:
- `data/sessions.jsonl`: metadata từng cuộc tám (thời gian, số tin, ai kết thúc, game, có kết bạn không)
- `data/reports.jsonl`: báo cáo kèm đoạn chat của **riêng** cuộc tám bị báo cáo
- `data/blocks.json`: ai chặn ai
- `data/pairs.json`: cặp bạn bè (mã cặp + 2 device-id), hết hạn sau 30 ngày

Máy người dùng (localStorage) lưu: device-id, cuộc tám gần nhất (1 ngày), chat với bạn bè (30 ngày).

## Chạy dev

Cần Go ≥ 1.22 và Node ≥ 20.

```bash
# terminal 1
cd backend && go run ./cmd/server        # :8080

# terminal 2
cd web && npm install && npm run dev     # http://localhost:5173
```

Mở 2 trình duyệt (hoặc 1 cửa sổ ẩn danh) để tự ghép với chính mình.

Test: `make test`

## Biến môi trường (backend)

| Biến | Mặc định | |
|---|---|---|
| `ADDR` | `:8080` | |
| `DATA_DIR` | `./data` | thư mục lưu file |
| `STATIC_DIR` | (trống) | ví dụ `../web/dist` để Go serve luôn web |
| `ADMIN_TOKEN` | (trống) | bật API kiểm duyệt |
| `ALLOWED_ORIGINS` | (tất cả) | ví dụ `https://alo1234.vn` |
| `TRUST_PROXY` | | `1` nếu chạy sau Nginx/Cloudflare (đọc IP từ `X-Forwarded-For`) |

Cờ quốc gia của người lạ lấy từ header `CF-IPCountry` (chạy sau Cloudflare thì có).

## API kiểm duyệt

```bash
curl -H "Authorization: Bearer $ADMIN_TOKEN" localhost:8080/api/admin/reports?limit=50
curl -H "Authorization: Bearer $ADMIN_TOKEN" localhost:8080/api/admin/sessions?limit=50
curl localhost:8080/api/stats      # online, đang tìm, số cuộc chat
```

## Deploy

```bash
docker build -t alo1234 .
docker run -p 8080:8080 -v alo-data:/data -e ADMIN_TOKEN=... -e TRUST_PROXY=1 alo1234
```

Backend chạy 1 instance là đủ cho vài nghìn người online. Muốn chạy nhiều instance thì chuyển hàng đợi + định tuyến tin nhắn sang Redis pub/sub, và chuyển store sang Postgres (chỉ cần viết lại các method trong `internal/store`).

## Cấu trúc

```
backend/
  cmd/server/main.go        HTTP, /ws, /api/*, serve web tĩnh
  internal/hub/             ghép đôi, chat, report, bạn bè, game (+ test tích hợp)
  internal/game/            luật 4 game (+ test)
  internal/store/           lưu file JSON / JSONL
web/src/
  lib/alo.ts                toàn bộ state + WebSocket, TypeScript thuần (mobile dùng lại được)
  lib/storage.ts            localStorage
  pages/                    Home, Chat, Friends, Legal
  components/               Layout (header, 18+), games/
```
