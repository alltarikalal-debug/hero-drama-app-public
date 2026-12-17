import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drama_now/services/episode_social.dart';
import 'package:drama_now/widgets/danmaku_layer.dart';

void main() {
  test('likes and comments count per episode and persist', () async {
    SharedPreferences.setMockInitialValues({});
    final s = EpisodeSocial.instance;
    await s.load();
    expect(s.likeCount('e1'), 0);
    expect(await s.setLiked('e1', true), isTrue);
    expect(await s.setLiked('e1', true), isFalse);
    expect(s.likeCount('e1'), 1);
    expect(await s.addComment('e1', '   '), isNull);
    final c = await s.addComment('e1', '  so   good ');
    expect(c!.text, 'so good');
    expect(s.commentCount('e1'), 1);
    expect(s.commentCount('e2'), 0);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('episode_comments_v1'), contains('so good'));
  });

  testWidgets('a comment the viewer writes shows in the bottom-left stack',
      (t) async {
    SharedPreferences.setMockInitialValues({});
    await t.runAsync(() => EpisodeSocial.instance.load());
    await t.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: DanmakuLayer(
                playing: _no, episodeId: 'ep-x', gap: Duration(seconds: 999)))));
    await t.runAsync(
        () => EpisodeSocial.instance.addComment('ep-x', 'hello there'));
    await t.pump(const Duration(milliseconds: 400));
    final f = find.byKey(const Key('danmaku_bubble'));
    expect(f, findsOneWidget);
    final pos = t.getTopLeft(f);
    final size = t.getSize(find.byType(Scaffold));
    expect(pos.dx, lessThan(size.width * 0.3));
    expect(pos.dy, greaterThan(size.height * 0.5));
    await t.pump(const Duration(seconds: 9));
    expect(f, findsNothing);
  });
}

bool _no() => false;
