import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../core/alo_client.dart';
import '../core/names.dart';
import '../core/regions.dart';
import 'tokens.dart';

/// Who I am to strangers: random name, gender, optional place. Saved on this device only.
/// Port of web components/Profile.tsx.
class ProfileCard extends StatelessWidget {
  final AloClient client;
  const ProfileCard({super.key, required this.client});

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return ListenableBuilder(
      listenable: client,
      builder: (context, _) {
        final c = client;
        final region = isActiveRegion(c.prefs.region) ? c.prefs.region : '';
        final guess = region.isEmpty && isActiveRegion(c.guess) ? c.guess : '';
        void pickRegion(String r) => c.setPrefs(region: r, same: r.isEmpty ? false : c.prefs.same);

        return ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Người lạ sẽ thấy bồ là', style: TextStyle(color: t.mut, fontSize: 14)),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (c.myAvatar.isNotEmpty) ...[
                    Container(
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: Tokens.of(context).soft2, shape: BoxShape.circle),
                      child: SvgPicture.asset('assets/mascot/${c.myAvatar}.svg', width: 24, height: 24, excludeFromSemantics: true),
                    ),
                    const SizedBox(width: 6),
                  ],
                  Flexible(
                    child: Text(
                      c.myName.isEmpty ? '…' : c.myName,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: t.fg, fontSize: 20, fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Đổi tên và avatar khác',
                    icon: Icon(Icons.casino_outlined, color: t.fg, size: 22),
                    onPressed: c.rerollName,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              _Seg(
                label: 'Giới tính',
                options: const [('nam', 'Nam'), ('nu', 'Nữ'), ('', 'Bí mật')],
                value: c.myGender,
                onChanged: (g) => c.setProfile(gender: g),
              ),
              const SizedBox(height: 10),
              _Seg(
                label: 'Bồ ở đâu (không bắt buộc)',
                options: [('', 'Không nói'), for (final r in activeRegions) (r, regionName(r))],
                value: region,
                onChanged: pickRegion,
              ),
              if (guess.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  alignment: WrapAlignment.center,
                  children: [
                    Text.rich(
                      TextSpan(children: [
                        const TextSpan(text: 'Có vẻ bồ ở '),
                        TextSpan(text: regionName(guess), style: const TextStyle(fontWeight: FontWeight.w700)),
                        const TextSpan(text: '. '),
                      ]),
                      style: TextStyle(color: t.fg, fontSize: 14),
                    ),
                    GestureDetector(
                      onTap: () => pickRegion(guess),
                      child: Text(
                        'Đúng rồi',
                        style: TextStyle(color: t.fg, fontSize: 14, fontWeight: FontWeight.w700, decoration: TextDecoration.underline),
                      ),
                    ),
                  ],
                ),
              ],
              if (region.isNotEmpty) ...[
                const SizedBox(height: 6),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 12,
                  children: [
                    _Check(label: 'Ưu tiên người ${regionName(region)}', value: c.prefs.same, onChanged: (v) => c.setPrefs(same: v)),
                    _Check(label: 'Ẩn nơi ở', value: c.prefs.hide, onChanged: (v) => c.setPrefs(hide: v)),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// "anh Minh Dưa Lưới · Nam · TP.HCM"
String profileLine(String name, String gender, String region) =>
    [name, genderName(gender), region.isEmpty ? '' : regionName(region)].where((s) => s.isNotEmpty).join(' · ');

/// Segmented control like the web `.seg`.
class _Seg extends StatelessWidget {
  final String label;
  final List<(String, String)> options;
  final String value;
  final ValueChanged<String> onChanged;
  const _Seg({required this.label, required this.options, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return Semantics(
      label: label,
      container: true,
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(border: Border.all(color: t.line), borderRadius: BorderRadius.circular(12)),
        child: Row(
          children: [
            for (var i = 0; i < options.length; i++) ...[
              if (i > 0) const SizedBox(width: 3),
              Expanded(
                child: Semantics(
                  selected: options[i].$1 == value,
                  button: true,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(9),
                    onTap: () => onChanged(options[i].$1),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      height: 34,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: options[i].$1 == value ? t.fg : Colors.transparent,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text(
                        options[i].$2,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: options[i].$1 == value ? t.bg : t.mut,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Check extends StatelessWidget {
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  const _Check({required this.label, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => onChanged(!value),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Checkbox(
            value: value,
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            onChanged: (v) => onChanged(v ?? false),
          ),
          Text(label, style: TextStyle(color: t.fg, fontSize: 14, fontWeight: FontWeight.w600)),
          const SizedBox(width: 6),
        ],
      ),
    );
  }
}
