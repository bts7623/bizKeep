import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:bizkeep/core/image_paths.dart';
import 'package:bizkeep/core/providers.dart';
import 'package:bizkeep/features/capture/image_io.dart';
import 'package:bizkeep/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// 앱스토어 스크린샷용 (가상의 회사·인물만 사용). iPhone 18 Pro Max(6.9", 1320×2868) 시뮬레이터에서:
/// flutter drive --driver=test_driver/integration_test.dart --target=integration_test/store_shots.dart -d `<UDID>`
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> shot(WidgetTester t, String name) async {
    await t.pumpAndSettle(const Duration(milliseconds: 400));
    await binding.takeScreenshot(name);
  }

  /// 가상의 명함 이미지를 그려서 PNG 로 (1200×720)
  Future<Uint8List> drawCard({required String company, required String name, required String title, required String phone, required String email, required Color accent}) async {
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    const w = 1200.0, h = 720.0;
    c.drawRect(const Rect.fromLTWH(0, 0, w, h), Paint()..color = Colors.white);
    c.drawRect(const Rect.fromLTWH(0, 0, 18, h), Paint()..color = accent);
    void text(String s, double x, double y, double size, {FontWeight weight = FontWeight.w500, Color color = const Color(0xFF111318)}) {
      final tp = TextPainter(text: TextSpan(text: s, style: TextStyle(fontSize: size, fontWeight: weight, color: color)), textDirection: TextDirection.ltr)..layout();
      tp.paint(c, Offset(x, y));
    }
    text(company, 90, 90, 44, weight: FontWeight.w800, color: accent);
    text(name, 90, 290, 64, weight: FontWeight.w800);
    text(title, 90 + name.length * 66.0, 312, 32, color: const Color(0xFF6B7280));
    text('M. $phone', 90, 540, 28, color: const Color(0xFF374151));
    text('E. $email', 90, 590, 28, color: const Color(0xFF374151));
    final img = await rec.endRecording().toImage(w.toInt(), h.toInt());
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    return bytes!.buffer.asUint8List();
  }

  testWidgets('store screenshots', (t) async {
    await ImagePaths.init();
    final container = ProviderContainer();
    final repo = container.read(repoProvider);
    for (final c in await repo.db.select(repo.db.contacts).get()) {
      await repo.delete(c.id);
    }
    final samples = [
      ('김하늘', '맑은소프트', '개발팀', '팀장', '010-2345-6789', '02-555-0101', 'haneul.kim@malgeun.example', '서울 강남구 테헤란로 152, 12층', '통합 인증 구축 담당 · 12/10 킥오프'),
      ('이서준', '하늘정보기술', '영업본부', '부장', '010-3456-7890', '02-555-0202', 'sj.lee@haneul-it.example', '서울 금천구 가산디지털1로 168', '유지보수 계약 창구'),
      ('박지민', '푸른네트웍스', '', '과장', '010-4567-8901', '', 'jm.park@pureun.example', '경기 성남시 분당구 판교로 235', '네트워크 장비 견적'),
      ('최유진', '별빛디자인', '', '대표', '010-5678-9012', '02-555-0303', 'yujin@byeolbit.example', '서울 마포구 월드컵북로 396', '홈페이지 리뉴얼 미팅 (11월 세미나)'),
      ('정도윤', '온누리컨설팅', '', '수석컨설턴트', '010-6789-0123', '', 'dy.jung@onnuri.example', '세종특별자치시 한누리대로 2130', 'ISMS 사전진단'),
      ('한예린', '두루미테크', '연구소', '책임연구원', '010-7890-1234', '031-555-0404', 'yr.han@durumi.example', '경기 수원시 영통구 광교로 145', ''),
      ('오시우', '맑은소프트', 'PMO', '차장', '010-8901-2345', '02-555-0101', 'siwoo.oh@malgeun.example', '', '일정·산출물 관리'),
      ('윤가은', '하늘정보기술', '', '대리', '010-9012-3456', '', 'ge.yoon@haneul-it.example', '', ''),
      ('강태오', '서초회계법인', '', '회계사', '010-1234-9876', '02-555-0505', 'to.kang@seocho-cpa.example', '서울 서초구 서초대로 301', '결산 자문'),
      ('송나래', '푸른네트웍스', '기술지원', '사원', '010-2222-8888', '', 'nr.song@pureun.example', '', '장애 접수 1차 창구'),
    ];
    var i = 0;
    for (final s in samples.reversed) {
      i++;
      String? front, thumb;
      if (s.$1 == '김하늘' || s.$1 == '최유진' || s.$1 == '이서준') {
        final accent = s.$1 == '김하늘' ? const Color(0xFF2F62E6) : s.$1 == '최유진' ? const Color(0xFFD9655C) : const Color(0xFF1FA5A0);
        final png = await drawCard(company: s.$2, name: s.$1, title: s.$4, phone: s.$5, email: s.$7, accent: accent);
        final saved = await ImageIo.saveFull(png, 'store$i');
        front = ImagePaths.toStored(saved.front);
        thumb = ImagePaths.toStored(saved.thumb);
      }
      final c = await repo.create(name: s.$1, company: s.$2, department: s.$3, title: s.$4, phoneMobile: s.$5, phoneOffice: s.$6, email: s.$7, address: s.$8, memo: s.$9, imageFront: front, thumb: thumb);
      if (s.$1 == '김하늘') await repo.setFavorite(c.id, true);
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    await repo.setCompanyFavorite('맑은소프트', true);

    await t.pumpWidget(UncontrolledProviderScope(container: container, child: const BizKeepApp()));
    await t.pumpAndSettle(const Duration(seconds: 1));
    await shot(t, 'store_01_list');

    // 상세 (명함 이미지 있는 사람)
    await t.tap(find.textContaining('김하늘').first);
    await shot(t, 'store_02_detail');
    await t.tap(find.byIcon(Icons.close_rounded).first);
    await t.pumpAndSettle();

    // 검색: 이름·회사 동시 매칭
    await t.enterText(find.byType(TextField).first, '하늘');
    await shot(t, 'store_03_search');
    await t.enterText(find.byType(TextField).first, '');
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pump(const Duration(milliseconds: 400));
    await t.pumpAndSettle();

    // 회사순 트리
    await t.tap(find.text('회사순'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('푸른네트웍스'), 200, scrollable: find.byType(Scrollable).first);
    await t.tap(find.text('푸른네트웍스'));
    await t.pumpAndSettle();
    await t.drag(find.byType(Scrollable).first, const Offset(0, 1500));
    await shot(t, 'store_04_company');
    await t.tap(find.text('최근 등록'));
    await t.pumpAndSettle();

    // 설정
    await t.tap(find.bySemanticsLabel('설정'));
    await shot(t, 'store_05_settings');
  });
}
