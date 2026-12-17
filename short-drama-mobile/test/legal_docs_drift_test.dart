import 'dart:io';

import 'package:drama_now/presentation/legal/legal_config.dart';
import 'package:drama_now/presentation/legal/legal_texts.dart';
import 'package:flutter_test/flutter_test.dart';

/// The website copies of the two documents are generated from the same
/// constants the app renders. This test is what stops the published policy
/// from going stale: edit the text, run the generator, or CI is red.
String _body(String s) {
  final i = s.indexOf('-->');
  return (i < 0 ? s : s.substring(i + 3));
}

String _norm(String s) =>
    s.split('\n').map((l) => l.trimRight()).join('\n').trim();

void main() {
  test('the published markdown matches the app text', () {
    LegalConfig.applyRemote(null);
    final docs = <String, String>{
      '../docs/PRIVACY_POLICY.md': privacyPolicy,
      '../docs/TERMS_OF_SERVICE.md': termsOfService,
    };
    for (final e in docs.entries) {
      final f = File(e.key);
      expect(f.existsSync(), isTrue,
          reason: '${e.key} is missing: run dart run tool/gen_legal_docs.dart');
      expect(_norm(_body(f.readAsStringSync())), _norm(LegalConfig.fill(e.value)),
          reason: '${e.key} is stale: run dart run tool/gen_legal_docs.dart');
    }
  });
}
