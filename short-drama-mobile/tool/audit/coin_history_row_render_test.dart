// Coin history row render + measurement (audit items 44 and the money row).
//
// Mounts the real CoinHistoryScreen at phone widths and reports the meta line
// as rendered: how many lines it takes, what character ends each line, and the
// painted box of the row's text. A wrap that strands a separator is only
// visible this way; a picture of it is a second opinion, not the measurement.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/models/user/coin_transaction.dart';
import 'package:drama_now/models/user/user_model.dart';
import 'package:drama_now/presentation/account/coin_history_screen.dart';
import 'package:drama_now/services/account_service.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:drama_now/core/zt.dart';
import '../../test/support/audit_shot.dart';

class _Fake extends AccountServiceBase {
  _Fake(this.items);
  final List<CoinTransaction> items;

  @override
  Future<UserModel> updateProfile({
    String? name,
    String? image,
    bool? autoplayNext,
    String? videoQuality,
    String? locale,
    bool? notificationsEnabled,
  }) async =>
      throw UnimplementedError();

  @override
  Future<({List<CoinTransaction> items, int total})> fetchTransactions({
    int limit = 50,
    int offset = 0,
  }) async =>
      (items: items.skip(offset).take(limit).toList(), total: items.length);
}

Future<void> _loadFonts() async {
  const families = <String, List<String>>{
    'Inter': [
      'assets/fonts/Inter-Regular.ttf',
      'assets/fonts/Inter-Medium.ttf',
      'assets/fonts/Inter-SemiBold.ttf',
      'assets/fonts/Inter-Bold.ttf',
      'assets/fonts/Inter-ExtraBold.ttf',
    ],
    'MaterialIcons': [
      '/home/sandbox/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'
    ],
    'Roboto': [
      '/home/sandbox/flutter/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf'
    ],
  };
  for (final e in families.entries) {
    final loader = FontLoader(e.key);
    for (final p in e.value) {
      try {
        final bytes = File(p).readAsBytesSync();
        loader.addFont(Future.value(ByteData.view(bytes.buffer)));
      } catch (_) {}
    }
    await loader.load();
  }
}

Widget _wrap(Widget child, Locale locale) => MaterialApp(
      locale: locale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en'), Locale('zh')],
      theme: AppTheme.darkTheme,
      home: child,
    );

List<CoinTransaction> _rows() => [
      CoinTransaction(
        id: 'a',
        amount: 50,
        type: 'daily_chest',
        balanceAfter: 12845,
        createdAt: DateTime.utc(2026, 11, 22, 9, 5),
      ),
      CoinTransaction(
        id: 'b',
        amount: -30,
        type: 'episode_unlock',
        balanceAfter: 12795,
        createdAt: DateTime.utc(2026, 11, 21, 23, 40),
      ),
      CoinTransaction(
        id: 'c',
        amount: 8,
        type: 'watch_reward',
        balanceAfter: 12825,
        createdAt: DateTime.utc(2026, 11, 20, 14, 2),
      ),
    ];

Future<void> _run(WidgetTester tester, String tag, double w, double h,
    {Locale locale = const Locale('en')}) async {
  ZT.code = locale.languageCode;
  tester.view.physicalSize = Size(w, h);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
      _wrap(CoinHistoryScreen(balance: 12845, service: _Fake(_rows())), locale));
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }

  // Every paragraph in the list, in order, with its painted box.
  print('COINHIST $tag width=${w.toInt()}');
  for (final el in find.byType(RichText).evaluate()) {
    final para = el.renderObject as RenderParagraph;
    if (!para.hasSize || !para.attached) continue;
    final o = para.localToGlobal(Offset.zero);
    final text = para.text.toPlainText();
    if (text.trim().isEmpty) continue;
    final metrics = para.getBoxesForSelection(
        TextSelection(baseOffset: 0, extentOffset: text.length));
    final lines = <int>{};
    for (final b in metrics) {
      lines.add(b.top.round());
    }
    final oneLineHeight = para.size.height;
    print('COINHIST $tag para "${text.replaceAll('\n', r'\n')}" '
        'x${o.dx.toStringAsFixed(1)} y${o.dy.toStringAsFixed(1)} '
        '${para.size.width.toStringAsFixed(1)}x${oneLineHeight.toStringAsFixed(1)} '
        'lineTops=${lines.length}');
    if (lines.length > 1) {
      // What ends each line: the last glyph box on that line.
      final tops = lines.toList()..sort();
      for (final t in tops) {
        final onLine = metrics.where((b) => b.top.round() == t).toList();
        if (onLine.isEmpty) continue;
        final right = onLine.map((b) => b.right).reduce((a, b) => a > b ? a : b);
        final lastChar = para.getPositionForOffset(Offset(right - 0.5, t + 1.0));
        final idx = lastChar.offset;
        final prev = idx > 0 ? text.substring(0, idx) : '';
        print('COINHIST $tag line@$t ends at "${prev.length > 24 ? prev.substring(prev.length - 24) : prev}" '
            'width=${right.toStringAsFixed(1)}');
      }
    }
  }
  await writeAuditFrame(tester, '/tmp/audit/coinhist_${tag}.png');
  await tester.pumpWidget(const SizedBox.shrink());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await _loadFonts();
  });

  testWidgets('coinhist_320_en', (tester) async {
    await _run(tester, '320_en', 320, 640);
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('coinhist_412_en', (tester) async {
    await _run(tester, '412_en', 412, 824);
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('coinhist_320_zh', (tester) async {
    await _run(tester, '320_zh', 320, 640, locale: const Locale('zh'));
  }, timeout: const Timeout(Duration(seconds: 120)));
}
