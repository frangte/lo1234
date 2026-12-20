# Linh vật muffin

Đen trắng, nét bo tròn, mặt nét đơn, tay chân que, quay nghiêng về bên phải.
`vui` là dáng mặc định (đang nhảy). 7 con còn lại cùng kiểu, khác biểu cảm.

- `build_mascot.py`: vẽ lại 8 file SVG. Chạy từ gốc repo:
  `python3 tools/mascot/build_mascot.py web/public/mascot mobile/assets/mascot`
- `mascot.png`: xem trước trên nền sáng và nền tối
- Tay, chân và các dấu nhỏ (tim, z, chấm than...) có viền trắng để không chìm trên nền tối.
  Không dùng SVG filter vì flutter_svg không hỗ trợ.

Icon app (iOS, Android, macOS, web) và favicon đều lấy từ con `vui`.

Lottie trong `web/public/lottie` và `mobile/assets/lottie` vẫn là hình cũ, cần làm lại theo bộ này.
