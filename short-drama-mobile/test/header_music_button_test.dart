// The music switch belongs to the header row. As a floating button over the
// page it sat on top of Claim buttons, the sponsor bar's close control and the
// picker's Continue, so which control it covered changed with every screen.

import 'package:drama_now/providers/app/user_provider.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/services/media/audio_service.dart';
import 'package:drama_now/widgets/app_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the music switch is inside the header row', (t) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await MockApi.instance.ensureLoaded();
    final a = AudioService();
    a.releaseSplash();
    await t.pump(const Duration(seconds: 3));

    await t.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<UserProvider>(create: (_) => UserProvider()),
      ],
      child: Sizer(
        builder: (_, __, ___) => const MaterialApp(
          home: Scaffold(body: Column(children: [AppHeader()])),
        ),
      ),
    ));
    await t.pump(const Duration(milliseconds: 200));

    final header = find.byType(AppHeader);
    expect(header, findsOneWidget);
    expect(
      find.descendant(
          of: header, matching: find.byKey(const ValueKey('music-mute-button'))),
      findsOneWidget,
      reason: 'the music switch must be a header control, not an overlay',
    );
    await t.pump(const Duration(seconds: 3));
  });
}
