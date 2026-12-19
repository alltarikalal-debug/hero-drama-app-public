import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/widgets/music_mute_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

/// The owner asked for the music mark to be fixed in the header, not floating.
/// The control must never silently vanish: with no AudioService it is still in
/// the header, disabled, saying sound is not available.
void main() {
  testWidgets('no AudioService: the control is present and says so',
      (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(Sizer(
      builder: (_, __, ___) => MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(body: MusicMuteButton()),
      ),
    ));
    await tester.pump();
    expect(find.byKey(const ValueKey('music-mute-button')), findsOneWidget,
        reason: 'the header control must not shrink away when there is no '
            'AudioService');
    expect(find.bySemanticsLabel('Sound is not available'), findsOneWidget);
    handle.dispose();
  });
}
