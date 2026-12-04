import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:drama_now/services/character/character_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('every companion pose and the level look resolve to a file that exists', () {
    final svc = CharacterService();
    for (final c in CharacterService.all) {
      for (final pose in ['greeting', 'idle', 'sad', 'crying', 'watching', 'touched', 'nextepisode', 'chest', 'celebrate']) {
        expect(File(c.asset(pose)).existsSync(), isTrue, reason: '${c.id} $pose -> ${c.asset(pose)}');
      }
      expect(File(c.headAsset).existsSync(), isTrue, reason: c.headAsset);
      for (final lv in [1, 5, 10]) {
        svc.setLevel(lv);
        final look = svc.levelLook(c);
        if (look != null) expect(File(look).existsSync(), isTrue, reason: '${c.id} lv$lv $look');
      }
    }
  });
}
