import { ChevronLeft } from 'lucide-react'
import { Link, useNavigate } from 'react-router-dom'
import { TopBar } from '../components/Layout'

function Page({ title, children }: { title: string; children: React.ReactNode }) {
  const nav = useNavigate()
  return (
    <div className="col">
      <TopBar
        start={<button className="icon-btn" aria-label="Quay lại" onClick={() => nav(-1)}><ChevronLeft size={24} /></button>}
        title={title}
      />
      <main className="panel">{children}</main>
    </div>
  )
}

export function Terms() {
  return (
    <Page title="Điều khoản">
      <div className="prose">
        <h1>Điều khoản sử dụng</h1>
        <p className="muted">Bản nháp, cần luật sư xem lại trước khi chạy thật.</p>
        <ol>
          <li>lo1234 chỉ dành cho người từ <b>18 tuổi</b> trở lên.</li>
          <li>Không gửi nội dung phạm pháp, khiêu dâm trẻ em, bạo lực, thù ghét, lừa đảo, spam hay quảng cáo.</li>
          <li>Không quấy rối, đe doạ, hay cố tìm ra danh tính thật của người khác.</li>
          <li>Không dùng bot, script hay công cụ tự động.</li>
          <li>Người vi phạm có thể bị chặn tạm thời hoặc vĩnh viễn mà không cần báo trước.</li>
          <li>Bồ tự chịu trách nhiệm về những gì mình nhắn và những thông tin mình chia sẻ với người lạ.</li>
          <li>Dịch vụ được cung cấp "nguyên trạng", có thể thay đổi hoặc ngừng bất cứ lúc nào.</li>
        </ol>
        <Link to="/" className="btn">Về trang chủ</Link>
      </div>
    </Page>
  )
}

export function Privacy() {
  return (
    <Page title="Quyền riêng tư">
      <div className="prose">
        <h1>Quyền riêng tư</h1>
        <p className="muted">Bản nháp, cần luật sư xem lại trước khi chạy thật.</p>
        <h3>Server lưu gì?</h3>
        <ul>
          <li><b>Không lưu nội dung tin nhắn</b> của các cuộc tám bình thường.</li>
          <li>Thông tin thống kê của mỗi cuộc tám: thời gian bắt đầu/kết thúc, số tin nhắn, ai kết thúc, game đã chơi. Không có nội dung.</li>
          <li>Khi bồ <b>báo cáo</b> ai đó: đoạn chat của cuộc tám đó được lưu để đội kiểm duyệt xem xét.</li>
          <li>Mã thiết bị ẩn danh và địa chỉ IP của người bị báo cáo, để không ghép lại hai người với nhau và chặn người vi phạm.</li>
          <li><b>Không lưu tên, giới tính hay nơi ở</b> bồ chọn. Server chỉ chuyển cho người lạ đang tám với bồ.</li>
          <li>Địa chỉ IP được dùng để đoán bồ ở tỉnh nào (chỉ để gợi ý, không lưu), nhờ dữ liệu <a href="https://db-ip.com" target="_blank" rel="noreferrer">IP Geolocation by DB-IP</a>.</li>
        </ul>
        <h3>Máy của bồ lưu gì?</h3>
        <ul>
          <li>Mã thiết bị ẩn danh.</li>
          <li>Tên ngẫu nhiên, giới tính và nơi ở bồ chọn.</li>
          <li>Cuộc tám gần nhất, trong 1 ngày.</li>
        </ul>
        <p>Xoá dữ liệu trình duyệt là xoá sạch mọi thứ trên máy.</p>
        <Link to="/" className="btn">Về trang chủ</Link>
      </div>
    </Page>
  )
}

