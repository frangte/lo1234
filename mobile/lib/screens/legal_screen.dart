import 'package:flutter/material.dart';
import '../widgets/buttons.dart';
import '../widgets/tokens.dart';

class _LegalPage extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const _LegalPage({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Quay lại',
          icon: const Icon(Icons.chevron_left, size: 28),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        titleSpacing: 0,
        title: Text(title),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 40),
          children: [
            ...children,
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: AloButton(
                label: 'Về trang chủ',
                onPressed: () =>
                    Navigator.of(context).popUntil((r) => r.isFirst),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _H1 extends StatelessWidget {
  final String text;
  const _H1(this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 4),
        child: Text(text,
            style: TextStyle(
                color: Tokens.of(context).fg,
                fontSize: 24,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.5)),
      );
}

class _H3 extends StatelessWidget {
  final String text;
  const _H3(this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 6),
        child: Text(text,
            style: TextStyle(
                color: Tokens.of(context).fg,
                fontSize: 16,
                fontWeight: FontWeight.w700)),
      );
}

class _P extends StatelessWidget {
  final String text;
  final bool muted;
  const _P(this.text, {this.muted = false});
  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(text,
          style: TextStyle(
              color: muted ? t.mut : t.fg, fontSize: 15, height: 1.4)),
    );
  }
}

/// A list item. Segments in [bold] are rendered bold: pass parts as (text, isBold).
class _Li extends StatelessWidget {
  final String marker;
  final List<(String, bool)> parts;
  const _Li(this.marker, this.parts);
  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final style = TextStyle(color: t.fg, fontSize: 15, height: 1.4);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6, left: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 24, child: Text(marker, style: style)),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  for (final (s, b) in parts)
                    TextSpan(
                        text: s,
                        style: b
                            ? const TextStyle(fontWeight: FontWeight.w700)
                            : null),
                ],
              ),
              style: style,
            ),
          ),
        ],
      ),
    );
  }
}

class TermsScreen extends StatelessWidget {
  const TermsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const items = <List<(String, bool)>>[
      [
        ('lo1234 chỉ dành cho người từ ', false),
        ('18 tuổi', true),
        (' trở lên.', false)
      ],
      [
        (
          'Không gửi nội dung phạm pháp, khiêu dâm trẻ em, bạo lực, thù ghét, lừa đảo, spam hay quảng cáo.',
          false
        )
      ],
      [
        (
          'Không quấy rối, đe doạ, hay cố tìm ra danh tính thật của người khác.',
          false
        )
      ],
      [('Không dùng bot, script hay công cụ tự động.', false)],
      [
        (
          'Người vi phạm có thể bị chặn tạm thời hoặc vĩnh viễn mà không cần báo trước.',
          false
        )
      ],
      [
        (
          'Bồ tự chịu trách nhiệm về những gì mình nhắn và những thông tin mình chia sẻ với người lạ.',
          false
        )
      ],
      [
        (
          'Dịch vụ được cung cấp "nguyên trạng", có thể thay đổi hoặc ngừng bất cứ lúc nào.',
          false
        )
      ],
    ];
    return _LegalPage(
      title: 'Điều khoản',
      children: [
        const _H1('Điều khoản sử dụng'),
        const SizedBox(height: 8),
        for (var i = 0; i < items.length; i++) _Li('${i + 1}.', items[i]),
      ],
    );
  }
}

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _LegalPage(
      title: 'Quyền riêng tư',
      children: [
        _H1('Quyền riêng tư'),
        _P('Bản nháp, cần luật sư xem lại trước khi chạy thật.', muted: true),
        _H3('Server lưu gì?'),
        _Li('•', [
          ('Không lưu nội dung tin nhắn', true),
          (' của các cuộc tám bình thường.', false)
        ]),
        _Li('•', [
          (
            'Thông tin thống kê của mỗi cuộc tám: thời gian bắt đầu/kết thúc, số tin nhắn, ai kết thúc, game đã chơi. Không có nội dung.',
            false
          )
        ]),
        _Li('•', [
          ('Khi bồ ', false),
          ('báo cáo', true),
          (
            ' ai đó: đoạn chat của cuộc tám đó được lưu để đội kiểm duyệt xem xét.',
            false
          ),
        ]),
        _Li('•', [
          (
            'Mã thiết bị ẩn danh và địa chỉ IP của người bị báo cáo, để không ghép lại hai người với nhau và chặn người vi phạm.',
            false
          )
        ]),
        _Li('•', [
          ('Không lưu tên, giới tính hay nơi ở', true),
          (' bồ chọn. Server chỉ chuyển cho người lạ đang tám với bồ.', false),
        ]),
        _Li('•', [
          (
            'Địa chỉ IP được dùng để đoán bồ ở tỉnh nào (chỉ để gợi ý, không lưu), nhờ dữ liệu IP Geolocation by DB-IP (db-ip.com).',
            false
          )
        ]),
        _H3('Máy của bồ lưu gì?'),
        _Li('•', [('Mã thiết bị ẩn danh.', false)]),
        _Li('•', [('Tên ngẫu nhiên, giới tính và nơi ở bồ chọn.', false)]),
        _Li('•', [('Cuộc tám gần nhất, trong 1 ngày.', false)]),
        _P('Xoá dữ liệu app là xoá sạch mọi thứ trên máy.'),
      ],
    );
  }
}
