// Every tappable control on the lobby has to be nameable by a screen reader.
//
// The semantics tree carries a control's name in two fields - `label` and
// `tooltip` - and both are announced, so the check is "one of them is
// non-empty". A node with neither is read as "button" and nothing else, which
// is what the ten-node dump found on the two header controls before this test
// existed. The count assertion is there so a screen that quietly loses its
// controls fails rather than passing an empty list.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/arena/arena_lobby_screen.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

Future<void> _mount(WidgetTester t) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  const viewport = Size(320, 568);
  t.view.physicalSize = viewport;
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  await t.pumpWidget(Sizer(
    builder: (_, __, ___) => MediaQuery(
      data: const MediaQueryData(size: viewport, textScaler: TextScaler.linear(1.0)),
      child: MaterialApp(
        theme: AppTheme.darkTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: ThemeMode.dark,
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const ArenaLobbyScreen(),
      ),
    ),
  ));
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 60));
  }
}

List<SemanticsNode> _tapNodes(WidgetTester t) {
  final out = <SemanticsNode>[];
  final root = t.binding.pipelineOwner.semanticsOwner?.rootSemanticsNode;
  void walk(SemanticsNode n) {
    if (n.getSemanticsData().hasAction(SemanticsAction.tap)) out.add(n);
    n.visitChildren((c) {
      walk(c);
      return true;
    });
  }

  if (root != null) walk(root);
  return out;
}

void main() {
  testWidgets('every tappable node on the lobby has a name', (t) async {
    final handle = t.ensureSemantics();
    await _mount(t);
    final taps = _tapNodes(t);
    // Named controls, not a count: how many rows the lazy list has built
    // depends on the harness, and a count assertion that moves with it is a
    // count of the harness. These four must always be there and be nameable.
    final names = taps
        .map((n) {
          final d = n.getSemanticsData();
          return d.label.trim().isEmpty ? d.tooltip.trim() : d.label.trim();
        })
        .toList();
    for (final must in ['Challenge', 'Ladder', 'Groups']) {
      expect(names.any((n) => n.startsWith(must)), isTrue,
          reason: 'the "$must" control is not tappable or has no name: $names');
    }
    expect(names.any((n) => n.startsWith('Start round')), isTrue,
        reason: 'the start CTA is not tappable or has no name: $names');
    final unnamed = <String>[];
    for (final n in taps) {
      final d = n.getSemanticsData();
      if (d.label.trim().isEmpty && d.tooltip.trim().isEmpty) {
        unnamed.add('node ${n.id} rect ${n.rect}');
      }
    }
    expect(unnamed, isEmpty,
        reason: 'a tappable control with no label and no tooltip is read as '
            '"button" and nothing else: $unnamed');
    handle.dispose();
  });

  testWidgets('the mute control names its state, not just its action',
      (t) async {
    final handle = t.ensureSemantics();
    await _mount(t);
    String muteName() {
      for (final n in _tapNodes(t)) {
        final d = n.getSemanticsData();
        final name = d.label.trim().isEmpty ? d.tooltip.trim() : d.label.trim();
        if (name == 'Mute' || name == 'Sound on') return name;
      }
      return '';
    }

    expect(muteName(), 'Mute');
    await t.tap(find.byKey(const ValueKey('arena-mute')));
    await t.pump(const Duration(milliseconds: 300));
    expect(muteName(), 'Sound on',
        reason: 'a control that still says "Mute" while muted is worse than '
            'one that says nothing');
    handle.dispose();
  });
}
