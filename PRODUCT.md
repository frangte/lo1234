# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

## Users
- Sinh viên 18–24, thường vào buổi tối khuya: buồn chán, mất ngủ, muốn có người tám cho vui.
- Người đi làm 22–30: giải trí giờ nghỉ, muốn có người nói chuyện.
- Người muốn làm quen, tìm bạn hoặc crush và giữ liên lạc sau cuộc tám.
- Người muốn tâm sự ẩn danh những chuyện khó nói với người quen.

Dùng chủ yếu trên **điện thoại**, thường một tay, trong phòng tối. Desktop là phụ.

## Product Purpose
alo1234 ghép ngẫu nhiên hai người lạ vào một cuộc chat chữ ẩn danh, không đăng ký. Thành công nghĩa là: người dùng tìm được người nói chuyện trong vài giây, cuộc tám đủ vui để ở lại, và hợp nhau thì giữ được liên lạc.

## Positioning
Bản tiếng Việt của kiểu chat người lạ (twostranger), nói bằng giọng GenZ Việt, có sẵn 4 game chơi chung để phá băng, và "làm bạn" bằng cách cả hai cùng bấm, lịch sử lưu trên máy người dùng. Server không lưu tin nhắn thường.

## Operating Context
- Vòng lặp chính: Tìm → chờ ghép → tám → (chơi game) → Next hoặc Làm bạn → tìm tiếp.
- Màn chat là nơi ở lâu nhất. Theo chính sách Google, màn chat không được có quảng cáo. Quảng cáo chỉ ở trang chủ, blog, và các màn trung gian có nội dung thật.

## Capabilities and Constraints
- Ghép ngẫu nhiên 1-1, chỉ chat chữ, "đang gõ", Next (xác nhận 2 lần), rời phòng.
- 4 game do server tính kết quả: Cờ ca-rô 3x3, Thả 4, Oẳn tù tì, Bạn chọn cái nào.
- Làm bạn: cả hai cùng đồng ý, giữ 30 ngày, nhắn khi cả hai online, lịch sử lưu trên máy.
- Báo cáo kèm lý do, chặn vĩnh viễn, khoá tạm khi bị báo cáo nhiều.
- Hỏi xác nhận 18+ khi vào lần đầu. Có trang Điều khoản và Quyền riêng tư.
- Stack: Go backend (WebSocket), React + Vite + TypeScript, CSS thuần. App mobile (Expo) làm sau và dùng lại `web/src/lib/alo.ts`.
- Phải giữ nguyên toàn bộ tính năng và luồng hiện tại.
- Chưa quyết: gói trả phí alo1234+, phòng chờ có nội dung, màn tổng kết sau cuộc tám.

## Brand Commitments
- Tên: alo1234.
- Giọng văn GenZ Việt, xưng "bồ", dùng các từ như "tám", "té", "next", "hông". Bắt buộc giữ.
- Toàn bộ giao diện bằng tiếng Việt.

## Evidence on Hand
Chưa có người dùng thật, số liệu, lời khen hay báo chí. Không được bịa số người online, đánh giá hay lời chứng thực.

## Product Principles
1. Vào là tám: từ trang chủ tới lúc có người chat chỉ một chạm, không form, không đăng ký.
2. Ẩn danh và an toàn trước: báo cáo luôn trong tầm tay, không bao giờ cho người bị báo cáo biết.
3. Phá băng bằng trò chơi, không bằng hồ sơ cá nhân.
4. Riêng tư là thật: không lưu tin nhắn trên server, nói rõ cái gì được lưu và lưu ở đâu.

## Accessibility & Inclusion
Dùng một tay trên điện thoại, trong phòng tối: chữ đủ to, vùng bấm đủ lớn, độ tương phản tốt.
