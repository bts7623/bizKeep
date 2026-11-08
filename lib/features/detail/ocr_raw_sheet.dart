import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../data/db.dart';
import '../../data/ocr_parser.dart';
import '../list/widgets.dart';

/// 저장된 OCR 원문을 줄 단위로 보여주고, 줄을 누르면 필드에 바로 꽂는다 (타이핑 없이 2탭 수정).
class OcrRawSheet extends ConsumerWidget {
  const OcrRawSheet({super.key, required this.contact});
  final Contact contact;

  static Future<void> show(BuildContext context, Contact c) => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: C.surface,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(R.sheet))),
        builder: (_) => OcrRawSheet(contact: c),
      );

  static const _fields = <(String, String)>[
    ('name', '이름'), ('company', '회사'), ('department', '부서'), ('title', '직책'),
    ('phoneMobile', '휴대전화'), ('phoneOffice', '사무실'), ('fax', '팩스'),
    ('email', '이메일'), ('address', '주소'), ('website', '웹'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lines = contact.ocrRaw.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
    final h = MediaQuery.sizeOf(context).height;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: h * 0.8),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const SizedBox(height: 10),
        Container(width: 40, height: 5, decoration: BoxDecoration(color: const Color(0xFFD5D8DE), borderRadius: BorderRadius.circular(3))),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 12, 4),
          child: Row(children: [
            Text('OCR 원문', style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(width: 8),
            Text('${lines.length}줄', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: C.inkMuted)),
            const Spacer(),
            IconButton(
              tooltip: '전체 복사',
              onPressed: lines.isEmpty ? null : () { Clipboard.setData(ClipboardData(text: contact.ocrRaw)); Toast.show(context, '복사했어요', icon: Icons.check_rounded); },
              icon: const Icon(Icons.copy_rounded, color: C.inkMuted, size: 20),
            ),
            IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded, color: C.inkMuted), tooltip: '닫기'),
          ]),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 10),
          child: Align(alignment: Alignment.centerLeft, child: Text('줄을 누르면 원하는 항목에 넣을 수 있어요', style: TextStyle(fontSize: 12, color: C.inkFaint))),
        ),
        Flexible(
          child: lines.isEmpty
              ? const Padding(padding: EdgeInsets.all(32), child: Text('저장된 인식 텍스트가 없어요', style: TextStyle(color: C.inkMuted)))
              : ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                  itemCount: lines.length,
                  separatorBuilder: (_, __) => const Divider(height: 1, color: C.line),
                  itemBuilder: (_, i) => InkWell(
                    onTap: () => _assign(context, ref, lines[i]),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      child: Row(children: [
                        Expanded(child: Text(lines[i], style: const TextStyle(fontSize: 15, color: C.ink, fontFamily: 'Menlo'))),
                        const Icon(Icons.chevron_right_rounded, color: C.inkFaint, size: 20),
                      ]),
                    ),
                  ),
                ),
        ),
      ]),
    );
  }

  Future<void> _assign(BuildContext context, WidgetRef ref, String line) async {
    final field = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: C.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(R.sheet))),
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Align(alignment: Alignment.centerLeft, child: Text(line, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, color: C.inkMuted, fontFamily: 'Menlo'))),
          ),
          Wrap(
            spacing: 8, runSpacing: 8,
            children: [
              for (final (key, label) in _fields)
                ActionChip(
                  label: Text(label),
                  onPressed: () => Navigator.pop(ctx, key),
                  backgroundColor: const Color(0xFFF0F2F5), side: BorderSide.none,
                  labelStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: C.ink),
                ),
            ],
          ),
          const SizedBox(height: 16),
        ]),
      ),
    );
    if (field == null || !context.mounted) return;
    final value = _clean(field, line);
    final c = contact;
    final updated = switch (field) {
      'name' => c.copyWith(name: value), 'company' => c.copyWith(company: value), 'department' => c.copyWith(department: value),
      'title' => c.copyWith(title: value), 'phoneMobile' => c.copyWith(phoneMobile: value), 'phoneOffice' => c.copyWith(phoneOffice: value),
      'fax' => c.copyWith(fax: value), 'email' => c.copyWith(email: value), 'address' => c.copyWith(address: value),
      'website' => c.copyWith(website: value), _ => c,
    };
    await ref.read(repoProvider).update(updated);
    if (context.mounted) {
      Toast.show(context, '${_fields.firstWhere((f) => f.$1 == field).$2}에 넣었어요 · $value', icon: Icons.check_rounded);
      Navigator.pop(context);
    }
  }

  /// 줄에서 라벨("Mobile:", "TEL") 떼고, 번호는 정규화, 메일·웹은 토큰만 추출.
  static String _clean(String field, String line) {
    var s = line.replaceFirst(RegExp(r'^\s*(hp|h\.?p|mobile|m|h|cell|c|휴대전화|휴대|핸드폰|tel|t|phone|p|전화|office|o|fax|f|팩스|e-?mail|e|이메일|web|w|www|site|a|addr|address|주\s*소)\s*[:.]?\s*', caseSensitive: false), '').trim();
    switch (field) {
      case 'phoneMobile' || 'phoneOffice' || 'fax':
        final m = RegExp(r'(\+?\d[\d\s\-.()]{7,}\d)').firstMatch(s);
        return OcrParser.normalizePhone(m?.group(1) ?? s);
      case 'email':
        return RegExp(r'[\w.+-]+@[\w-]+\.[\w.-]+').firstMatch(s)?.group(0) ?? s;
      case 'website':
        return RegExp(r'(https?://)?[\w-]+(\.[\w-]+)+(/\S*)?').firstMatch(s)?.group(0) ?? s;
      default:
        return s;
    }
  }
}
