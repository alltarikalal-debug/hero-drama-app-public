import 'package:drama_now/presentation/character/widgets/character_video.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('no video asset for a character pose means null (PNG path stays in use)', () async {
    CharacterVideos.resetForTest();
    expect(await CharacterVideos.find('fengyu', 'greeting'), isNull);
  });
}
