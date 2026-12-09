import 'package:dio/dio.dart';
import 'package:drama_now/services/api/api_client.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('empty server address still gives a valid Dio base URL', () {
    // Before the fix this threw ArgumentError on native platforms.
    final o = BaseOptions(baseUrl: apiBaseWithPath(''));
    expect(Uri.parse(o.baseUrl).host, isNotEmpty);
    expect(apiBaseWithPath('https://x.example'), 'https://x.example/api/v1');
  });
  test('the old empty form is rejected by Dio (documents the root cause)', () {
    expect(() => BaseOptions(baseUrl: '/api/v1'), throwsArgumentError);
  });
}
