# Giao thức WebSocket alo1234

Kết nối: `GET /ws?cid=<device-id>`. `device-id` là chuỗi 16–64 ký tự `[a-zA-Z0-9-]`, sinh 1 lần và lưu trên máy.
Mỗi frame là JSON, có field `t` là loại tin.

## Client → Server

| t | field | ý nghĩa |
|---|---|---|
| `hello` | `pairs: string[]` | gửi sau khi kết nối: danh sách mã cặp bạn bè đang lưu trên máy |
| `find` | `region?, same?, hide?, name?, gender?` | tìm người lạ. `name` (tối đa 40 ký tự) và `gender` (`nam` / `nu` / rỗng) là hồ sơ chọn trên máy, server chỉ chuyển cho người lạ, không lưu. Nếu đang chat thì kết thúc cuộc cũ (= Next). `region` là mã tỉnh (34 tỉnh, xem `backend/internal/region`), `same` = ưu tiên cùng tỉnh (sau 10 giây sẽ ghép với bất kỳ ai), `hide` = không cho người lạ thấy tỉnh của mình. Gửi lại `find` khi đang tìm để đổi tuỳ chọn |
| `cancel` | | thôi tìm |
| `leave` | | rời cuộc tám |
| `msg` | `text` | gửi tin |
| `typing` | `on: bool` | đang gõ / ngừng gõ |
| `report` | `reason` | báo cáo, chặn và kết thúc cuộc tám |
| `sticker` | `id`, `text` (= id dòng, để thả cảm xúc) | gửi sticker muffin (động). `id` là tên file Lottie: vui, cuoi, yeu, ngacnhien, buon, gian, ngu, nhay, cho, win, lose, dance-quay, dance-lac, dance-floss, dance-moonwalk, dance-siuuu. Người kia nhận `{t:"sticker", id, ts}` |
| `room_create` | | tạo phòng riêng, server trả `room_code {code, expires}`. Link: `https://<web>/r/<code>` |
| `room_join` | `id` (mã 6 ký tự) | vô phòng riêng của bạn. Được thì cả hai nhận `matched` có `private: true`, không thì `room_fail {reason: gone\|self\|busy}`. Mã dùng một lần, mở 30 phút |
| `room_cancel` | | huỷ phòng mình đang chờ |
| `react` | `id` (id tin nhắn), `text` (❤️ 😂 😮 😢 👍 😡, rỗng = gỡ) | thả cảm xúc. Người kia nhận `{t:"react", id, emoji}`. `msg` giờ gửi kèm `id` (8–32 ký tự chữ/số) và người kia nhận lại đúng `id` đó |
| `block` | | chặn: dừng cuộc tám, không bao giờ ghép lại, không gửi báo cáo, không tính gậy. Người kia chỉ thấy `ended` lý do `leave` |
| `keep` | | muốn tám tiếp (thành bồ quen). Dùng được trong lúc tám và 2 phút sau khi cuộc tám kết thúc |
| `call` | `pair` | rủ bồ quen tám lại (cả hai phải đang không tám với ai) |
| `call_accept` / `call_decline` | `pair` | nhận / từ chối lời rủ (lời rủ hết hạn sau 45 giây) |
| `call_cancel` | | huỷ lời rủ mình đã gửi |
| `solo_start` | `game: caro\|ttt\|c4\|tau` (server vẫn nhận rps, wyr, doanso) | chơi với muffin (bot) trong lúc chờ ghép. Mình là người chơi 0 |
| `solo_move` | `data` | nước đi, giống `game_move` |
| `solo_quit` | | thôi chơi với muffin |
| `game_invite` | `game: caro\|ttt\|c4\|rps\|wyr\|…` | mời chơi (mời lại = phục thù) |
| `game_accept` / `game_decline` | | nhận / từ chối lời mời (người mời gửi decline = huỷ lời mời) |
| `game_move` | `data` | ttl (hai thật một xạo) `{say:[3 câu], lie:0-2}` rồi `{guess:0-2}`, caro `{r:0-14, c:0-14}` (15×15, 5 con thẳng hàng thắng, không xét chặn 2 đầu), ttt `{cell:0-8}`, c4 `{col:0-6}`, rps `{choice:rock\|paper\|scissors}`, wyr `{choice:a\|b}` |
| `game_quit` | | thoát game |
| `dm` | `pair, text, id` | nhắn cho bạn bè (`id` do client tạo, dùng để xác nhận đã gửi) |
| `dm_typing` | `pair, on` | |
| `unpair` | `pair` | huỷ kết bạn |
| `ping` | | |

## Server → Client

| t | field | ý nghĩa |
|---|---|---|
| `welcome` | `online, guess` | `guess` là mã tỉnh đoán từ IP qua header Cloudflare `CF-Region` (có thể rỗng) |
| `online` | `n` | cập nhật số người online mỗi 15 giây |
| `searching` | | đang ở trong hàng đợi |
| `matched` | `country, region, name, gender, pair?` | đã ghép được. Có `pair` khi đây là bồ quen tám lại. `region` là mã tỉnh của người lạ, rỗng nếu họ ẩn hoặc chưa chọn. `name`, `gender`: hồ sơ người lạ tự chọn |
| `msg` | `text, ts` | |
| `typing` | `on` | |
| `ended` | `reason: skip\|leave\|disconnect\|report, by: you\|peer` | người bị báo cáo chỉ nhận `leave` |
| `banned` | | bị khoá tạm |
| `slow_down` | | gửi nhanh quá |
| `keep_sent` / `keep_req` | | mình đã rủ / người kia rủ |
| `masked` | `text` | tin mình vừa gửi có từ bậy, người kia nhận bản đã che `*` (bộ lọc: `backend/internal/filter/badwords.json` hoặc `BADWORDS_FILE`) |
| `keep_fail` | | người kia đã off |
| `kept` | `pair, expires, late` | thành bồ quen. `late` = mình đang tám với người khác rồi |
| `call` | `pair` | bồ quen rủ mình tám lại |
| `call_sent` / `call_declined` / `call_cancel` | `pair` | đã gửi lời rủ / bị từ chối / người rủ đã huỷ |
| `call_fail` | `pair, reason: offline\|busy\|gone` | |
| `solo_end` | `reason: matched\|cancel\|quit` | ván với muffin kết thúc (`matched` = có người thật rồi) |
| `game_invited` / `game_invite` | `game` | mình đã mời / được mời |
| `game_declined` | | |
| `game_state` | `game, state, solo?` | trạng thái game (`solo: true` = ván với muffin), đã lọc theo góc nhìn người chơi (`state.you` = 0/1) |
| `game_error` | `error` | |
| `game_end` | `by` | |
| `presence_all` | `online: {pair: bool}` | trả lời `hello` |
| `presence` | `pair, online` | |
| `dm` | `pair, text, ts, id` | |
| `dm_ok` / `dm_fail` | `pair, id, ts?/reason` | |
| `dm_typing` | `pair, on` | |
| `unpaired` | `pair` | cặp đã bị huỷ hoặc hết hạn, xoá ở máy |
| `replaced` | | cùng device mở ở tab khác |

## HTTP

- `GET /api/presets` → `{"goi_chuyen": [...], "tra_loi_nhanh": [...]}`: tin nhắn mẫu bấm là gửi. `goi_chuyen` hiện 3 câu ngẫu nhiên khi mới ghép, `tra_loi_nhanh` hiện khi bấm nút ⚡ cạnh ô nhắn. Sửa ở `backend/internal/presets/presets.json` (hoặc đặt `PRESETS_FILE` trỏ tới file khác), mỗi câu tối đa 200 ký tự.
- `GET /api/names` → `{"nam": [...], "nu": [...]}`: danh sách tên ngẫu nhiên. Sửa ở `backend/internal/names/names.json` (hoặc đặt `NAMES_FILE` trỏ tới file khác).

## Game mới

| game | move | state |
|---|---|---|
| `noitu` (Nối từ) | `{word}` từ 2 tiếng, `{giveup:true}` chịu thua, `{next:true}` ván mới | `words, by, need, count, turn, winner, score, round, you`. Lỗi: `word_format`, `word_chain`, `word_used` (gửi qua `game_error`) |
| `doanso` (Đoán số 1–100) | `{n}`, `{next:true}` | `lo, hi, guesses[{by,n,hint}], turn, winner, score, round, you`, `secret` chỉ có khi đã trúng |
| `nhanh` (Ai nhanh hơn) | `{round, ms}` hoặc `{round, early:true}` | `round, delay` (ms chờ trước khi bấm), `tapped, peerTapped, last{ms,winner}, score, target, winner, you`. Ai đủ 3 điểm thắng |
| `tau` (Bắn tàu, biển 8x8, tàu 4-3-2-2) | `{shuffle:true}` xếp lại, `{ready:true}`, `{cell}` bắn (0–63). Bắn trúng được bắn tiếp | `size, mine[], theirs[]` (mỗi ô: `""` nước, `s` tàu, `x` trúng, `o` trượt, `k` tàu chìm; tàu người lạ chỉ lộ khi hết ván), `ready, peerReady, playing, turn, winner, last{by,cell,result}, left, ships, you` |

## Kiểm duyệt

Trang `/admin` trên web (nhập `ADMIN_TOKEN`). API, đều cần header `Authorization: Bearer <ADMIN_TOKEN>`:

- `GET /api/admin/reports` → báo cáo mới nhất trước, kèm `times` (người đó bị báo cáo mấy lần), `banned`, `done`.
- `POST /api/admin/resolve` `{"report": id, "action": "ignore"|"ban", "days": 1|7|0}`: `days: 0` = vĩnh viễn. Khoá theo thiết bị (không khoá IP, vì nhiều máy dùng chung IP nhà mạng), người đang online bị đá ra ngay.
- `GET /api/admin/bans`, `POST /api/admin/unban` `{"key": "cid:…"}`.

Dữ liệu nằm trong `DATA_DIR`: `reports.jsonl` (báo cáo kèm đoạn chat gốc, chưa che), `reports_done.json`, `bans.json`, `blocks.json`.
