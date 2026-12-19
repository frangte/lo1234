import 'package:flutter/material.dart';
import '../core/alo_client.dart';
import '../core/regions.dart';
import 'buttons.dart';
import 'sheet.dart';
import 'tokens.dart';

/// Province controls shown before and while searching (port of web Region.tsx).
class RegionBar extends StatelessWidget {
  final AloClient client;
  const RegionBar({super.key, required this.client});

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return ListenableBuilder(
      listenable: client,
      builder: (context, _) {
        final p = client.prefs;
        final region = p.region;

        // First visit: confirm the IP guess (often wrong on 4G, never apply it silently).
        if (region.isEmpty && client.guess.isNotEmpty) {
          return Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text.rich(
                  TextSpan(children: [
                    const TextSpan(text: 'Có vẻ bồ ở '),
                    TextSpan(text: regionName(client.guess), style: const TextStyle(fontWeight: FontWeight.w700)),
                    const TextSpan(text: ', đúng hông?'),
                  ]),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: t.fg, fontSize: 15),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    AloButton(label: 'Đúng rồi', solid: true, onPressed: () => client.setPrefs(region: client.guess)),
                    AloButton(label: 'Chọn tỉnh khác', onPressed: () => showRegionSheet(context, client)),
                  ],
                ),
              ],
            ),
          );
        }

        final sameOn = p.same && region.isNotEmpty;
        return Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AloButton(
                label: region.isNotEmpty ? regionName(region) : 'Chọn tỉnh',
                icon: const Icon(Icons.place_outlined),
                trailing: p.hide && region.isNotEmpty
                    ? Text('· đang ẩn', style: TextStyle(color: t.mut, fontWeight: FontWeight.w400))
                    : null,
                onPressed: () => showRegionSheet(context, client),
              ),
              Opacity(
                opacity: region.isEmpty ? 0.45 : 1,
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: region.isEmpty ? null : () => client.setPrefs(same: !sameOn),
                  child: Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Checkbox(
                          value: sameOn,
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          onChanged: region.isEmpty ? null : (v) => client.setPrefs(same: v ?? false),
                        ),
                        Text('Ưu tiên cùng tỉnh', style: TextStyle(color: t.fg, fontSize: 14, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

Future<void> showRegionSheet(BuildContext context, AloClient client) {
  return showAloSheet<void>(
    context: context,
    fullHeight: true,
    builder: (_) => _RegionSheet(client: client),
  );
}

class _RegionSheet extends StatefulWidget {
  final AloClient client;
  const _RegionSheet({required this.client});

  @override
  State<_RegionSheet> createState() => _RegionSheetState();
}

class _RegionSheetState extends State<_RegionSheet> {
  String _q = '';

  void _pick(String region) {
    final c = widget.client;
    c.setPrefs(region: region, same: region.isNotEmpty ? c.prefs.same : false);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final c = widget.client;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final q = fold(_q);
        final list = regions.where((r) => fold(r.name).contains(q)).toList();
        final p = c.prefs;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHeader(title: 'Bồ ở đâu nè?', onClose: () => Navigator.of(context).pop()),
            TextField(
              onChanged: (v) => setState(() => _q = v),
              textInputAction: TextInputAction.search,
              style: TextStyle(color: t.fg, fontSize: 15),
              decoration: InputDecoration(
                hintText: 'Tìm tỉnh, vd: da nang',
                hintStyle: TextStyle(color: t.mut),
                filled: true,
                fillColor: t.soft,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: t.line)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: t.mut)),
              ),
            ),
            const SizedBox(height: 6),
            InkWell(
              onTap: () => c.setPrefs(hide: !p.hide),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 2),
                decoration: BoxDecoration(border: Border(bottom: BorderSide(color: t.line))),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Ẩn tỉnh của tui', style: TextStyle(color: t.fg, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 2),
                          Text(
                            'Vẫn ghép theo tỉnh, nhưng người lạ không thấy bồ ở đâu',
                            style: TextStyle(color: t.mut, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Switch(value: p.hide, onChanged: (v) => c.setPrefs(hide: v)),
                  ],
                ),
              ),
            ),
            Expanded(
              child: ListView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                children: [
                  for (final r in list)
                    _RegionRow(
                      label: r.name,
                      onTap: () => _pick(r.code),
                      trailing: p.region == r.code
                          ? Icon(Icons.check, size: 18, color: t.fg)
                          : (p.region.isEmpty && c.guess == r.code)
                              ? Text('có vẻ là đây', style: TextStyle(color: t.mut, fontSize: 13))
                              : null,
                    ),
                  if (list.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text('Hông thấy tỉnh nào', textAlign: TextAlign.center, style: TextStyle(color: t.mut)),
                    ),
                  if (p.region.isNotEmpty && _q.isEmpty)
                    _RegionRow(label: 'Không chọn tỉnh', muted: true, onTap: () => _pick('')),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _RegionRow extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final Widget? trailing;
  final bool muted;
  const _RegionRow({required this.label, required this.onTap, this.trailing, this.muted = false});

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 2),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: t.line))),
        child: Row(
          children: [
            Expanded(
              child: Text(label, style: TextStyle(color: muted ? t.mut : t.fg, fontWeight: FontWeight.w500, fontSize: 15)),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      ),
    );
  }
}
