# alo1234 mobile (để sau)

Kế hoạch: **Expo (React Native) + TypeScript**, dùng chung backend và giao thức WS.

1. `npx create-expo-app mobile -t expo-template-blank-typescript`
2. Copy `web/src/lib/alo.ts` sang. File này không dùng React DOM, chỉ cần:
   - thay `localStorage` trong `storage.ts` bằng `@react-native-async-storage/async-storage` (hoặc MMKV)
   - thay `wsURL()` bằng URL server thật (`wss://alo1234.vn/ws`)
   - thay `window.setTimeout` bằng `setTimeout`
3. Các màn: Home → Chat (bottom sheet game) → Bạn bè. Giữ style viền đen, nút vàng như web.
4. Thêm push notification (Expo Notifications) khi bạn bè nhắn lúc app ở nền. Cần backend lưu push token theo pair.
5. Lên store: Apple/Google bắt buộc app chat ẩn danh phải có **báo cáo + chặn + điều khoản + lọc nội dung**. Backend đã có báo cáo và chặn, còn phải thêm lọc từ ngữ trước khi nộp.
