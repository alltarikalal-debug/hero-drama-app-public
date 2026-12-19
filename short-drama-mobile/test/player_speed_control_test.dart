// Item 3: the owner wants the speed control visible in the player, not only in
// a sheet. The rates and the persistence already existed; what is pinned here
// is the one-tap cycle behind the new in-player control.
import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/presentation/drama/episode_player_screen.dart';

void main() {
  test('the in-player control cycles 1x -> 1.5x -> 2x -> 1x', () {
    expect(EpisodePlayerScreen.nextQuickSpeed(1.0), 1.5);
    expect(EpisodePlayerScreen.nextQuickSpeed(1.5), 2.0);
    expect(EpisodePlayerScreen.nextQuickSpeed(2.0), 1.0);
  });

  test('a rate outside the cycle lands on a rate the control can show', () {
    expect(EpisodePlayerScreen.nextQuickSpeed(0.75), 1.0);
    expect(EpisodePlayerScreen.nextQuickSpeed(1.25), 1.0);
  });
}
