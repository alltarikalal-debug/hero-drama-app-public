// signedVideoUrl: prefer it when the server sends one, otherwise leave the old
// path alone.
//
// Main's ruling: when the field is present and non-empty the player uses it,
// when it is absent the old path is untouched, and a signed URL that fails to
// play surfaces as a failure rather than falling back silently - a silent
// fallback would hide the whole mechanism being broken.
//
// This tests the choice, not the player: the choice is a pure function in
// core/media_url.dart, and the failure path after it is the player's existing
// one.
import 'package:drama_now/core/media_url.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the signed URL wins when the server sends one', () {
    expect(
        preferredPlaybackUrl({
          'videoUrl': 'https://cdn.example/plain.mp4',
          'signedVideoUrl': 'https://cdn.example/signed.mp4?sig=abc',
        }),
        'https://cdn.example/signed.mp4?sig=abc');
  });

  test('the plain URL is used when there is no signed one', () {
    expect(preferredPlaybackUrl({'videoUrl': 'https://cdn.example/plain.mp4'}),
        'https://cdn.example/plain.mp4');
    expect(
        preferredPlaybackUrl({
          'videoUrl': 'https://cdn.example/plain.mp4',
          'signedVideoUrl': null,
        }),
        'https://cdn.example/plain.mp4');
  });

  test('an empty or whitespace signed URL is not a signed URL', () {
    expect(
        preferredPlaybackUrl({
          'videoUrl': 'https://cdn.example/plain.mp4',
          'signedVideoUrl': '',
        }),
        'https://cdn.example/plain.mp4');
    expect(
        preferredPlaybackUrl({
          'videoUrl': 'https://cdn.example/plain.mp4',
          'signedVideoUrl': '   ',
        }),
        'https://cdn.example/plain.mp4',
        reason: 'a blank signature is not a playable URL');
  });

  test('neither field present is null, not an exception', () {
    expect(preferredPlaybackUrl(const {}), isNull);
  });
}
