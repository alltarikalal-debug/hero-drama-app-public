import 'package:drama_now/widgets/music_mute_button.dart';
import 'package:drama_now/widgets/music_route_observer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a page pushed above the tabs hides the music button, pop shows it',
      (t) async {
    MusicRouteObserver.reset();
    MusicMuteButton.hiddenByRoute.value = false;
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(MaterialApp(
        navigatorKey: nav,
        navigatorObservers: [MusicRouteObserver()],
        home: const Scaffold(body: Text('tabs'))));
    MusicRouteObserver.markBase();
    await t.pump();
    expect(MusicMuteButton.hiddenByRoute.value, isFalse);

    nav.currentState!.push(MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Taste quiz'))));
    await t.pumpAndSettle();
    expect(MusicMuteButton.hiddenByRoute.value, isTrue);

    // A dialog is not a page: depth stays at 1 page above the tabs.
    nav.currentState!.pop();
    await t.pumpAndSettle();
    expect(MusicMuteButton.hiddenByRoute.value, isFalse);
  });
}
