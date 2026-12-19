# lo1234 mobile (Flutter)

App iOS/Android của lo1234, dùng chung backend Go và giao thức WebSocket với bản web (`docs/protocol.md`).

## Chạy lần đầu

Cần Flutter ≥ 3.22 (`brew install --cask flutter`, rồi chạy `flutter doctor`).

```bash
cd mobile
flutter create . --org vn.lo1234 --project-name lo1234   # tạo thư mục android/ ios/ (giữ nguyên lib/ và pubspec.yaml)
flutter pub get
```

Chạy backend ở máy Mac (`cd backend && go run ./cmd/server`), rồi:

```bash
# Android emulator: 10.0.2.2 là localhost của máy Mac
flutter run

# iPhone simulator
flutter run --dart-define=WS_URL=ws://localhost:8080/ws

# Điện thoại thật cùng Wi-Fi: thay bằng IP LAN của máy Mac (System Settings → Wi-Fi → Details)
flutter run --dart-define=WS_URL=ws://192.168.1.10:8080/ws
```

Bản production: `--dart-define=WS_URL=wss://<domain>/ws`.

Lưu ý khi chạy trên máy thật với `ws://` (không mã hoá):
- Android: thêm `android:usesCleartextTraffic="true"` vào thẻ `<application>` trong `android/app/src/main/AndroidManifest.xml` (chỉ dùng khi dev).
- iOS: thêm `NSAppTransportSecurity` → `NSAllowsArbitraryLoads = true` vào `ios/Runner/Info.plist` (chỉ dùng khi dev).

## Cấu trúc

```
lib/
  main.dart, app.dart        khởi tạo, theme sáng/tối/theo máy
  core/                      AloClient (WebSocket + trạng thái), models, 34 tỉnh
  screens/                   màn chào, chat, điều khoản/quyền riêng tư
  widgets/                   linh vật, chọn tỉnh, nút theme, màu
  games/                     ca-rô, thả 4, oẳn tù tì, bạn chọn cái nào
assets/mascot/               8 biểu cảm muffin (SVG)
```

## Trước khi lên store

App chat ẩn danh với người lạ phải có: điều khoản bắt buộc đồng ý (đã có hộp 18+), báo cáo và chặn (đã có), **lọc nội dung nhạy cảm** (chưa có), và thông tin liên hệ hỗ trợ.
