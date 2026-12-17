import 'package:flutter_test/flutter_test.dart';
import 'package:drama_now/models/drama/playback_model.dart';

/// The player's URL choice, in the three states the server can send.
///
/// These are compile-level new: `streamUrl` did not exist before this branch,
/// so none of them can be run against the old code. What they pin is that the
/// old behaviour is unchanged when `hls` is absent, and that a dub never sees
/// the manifest.
void main() {
  Map<String, dynamic> base() => {
        'videoUrl': 'https://cdn.example/ep12.mp4',
        'qualities': [
          {'label': '720p', 'url': 'https://cdn.example/ep12.mp4'},
        ],
        'captionLanguages': ['ar'],
        'blurSegments': [],
      };

  group('hls absent: the rollback path is the old path', () {
    test('plays videoUrl', () {
      final p = EpisodePlayback.fromJson(base());
      expect(p.hls, isNull);
      expect(p.streamUrl(), 'https://cdn.example/ep12.mp4');
      expect(p.isHlsActive(), isFalse);
    });

    test('prefers a signed videoUrl when the server sent one', () {
      final j = base()
        ..['signedVideoUrl'] =
            'https://cdn.example/ep12.mp4?exp=99&sig=abc';
      final p = EpisodePlayback.fromJson(j);
      expect(p.hls, isNull);
      expect(p.streamUrl(), 'https://cdn.example/ep12.mp4?exp=99&sig=abc');
      expect(p.isHlsActive(), isFalse);
    });

    test('an empty signedVideoUrl is not a URL', () {
      final j = base()..['signedVideoUrl'] = '';
      expect(EpisodePlayback.fromJson(j).streamUrl(),
          'https://cdn.example/ep12.mp4');
    });
  });

  group('hls present on an original episode', () {
    Map<String, dynamic> withHls() => base()
      ..['signedVideoUrl'] = 'https://cdn.example/ep12.mp4?exp=99&sig=abc'
      ..['hls'] = {
        'type': 'hls',
        'manifestUrl': 'https://cdn.example/ep12/master.m3u8?exp=99&sig=abc',
        'expiresAt': 99,
        'durationSeconds': 92,
        'ladder': [
          {'label': '360p', 'width': 640, 'height': 360, 'bandwidth': 800000},
          {'label': '720p', 'width': 1280, 'height': 720, 'bandwidth': 2400000},
          {'label': '1080p', 'width': 1920, 'height': 1080, 'bandwidth': 5000000},
        ],
      };

    test('the manifest wins over both MP4 URLs', () {
      final p = EpisodePlayback.fromJson(withHls());
      expect(p.streamUrl(), 'https://cdn.example/ep12/master.m3u8?exp=99&sig=abc');
      expect(p.isHlsActive(), isTrue);
    });

    test('the ladder parses with its bandwidths, top rung intact', () {
      final p = EpisodePlayback.fromJson(withHls());
      expect(p.hls!.ladder.map((r) => r.label).toList(),
          ['360p', '720p', '1080p']);
      expect(p.hls!.ladder.last.bandwidth, 5000000);
      expect(p.hls!.durationSeconds, 92);
    });

    test('a rung without a label is dropped, not kept as a blank row', () {
      final j = withHls();
      (j['hls'] as Map)['ladder'] = [
        {'label': '720p', 'bandwidth': 2400000},
        {'bandwidth': 1},
        'not-a-map',
      ];
      final p = EpisodePlayback.fromJson(j);
      expect(p.hls!.ladder.map((r) => r.label).toList(), ['720p']);
    });

    test('an empty manifestUrl falls back to the MP4', () {
      final j = withHls();
      (j['hls'] as Map)['manifestUrl'] = '';
      final p = EpisodePlayback.fromJson(j);
      expect(p.hls, isNull);
      expect(p.streamUrl(), 'https://cdn.example/ep12.mp4?exp=99&sig=abc');
      expect(p.isHlsActive(), isFalse);
    });

    test('hls as a non-object is ignored rather than thrown', () {
      final j = withHls()..['hls'] = 'nonsense';
      final p = EpisodePlayback.fromJson(j);
      expect(p.hls, isNull);
      expect(p.streamUrl(), 'https://cdn.example/ep12.mp4?exp=99&sig=abc');
    });
  });

  group('hls present but the episode is dubbed', () {
    // The server builds the ladder from the base episode. The dub's own audio
    // lives only in the progressive file, so the manifest must never be used
    // here even though the payload carries one.
    Map<String, dynamic> dubbed() => base()
      ..['videoUrl'] = 'https://cdn.example/ep12_dub_en.mp4'
      ..['hls'] = {
        'manifestUrl': 'https://cdn.example/ep12/master.m3u8?exp=99&sig=abc',
        'ladder': [
          {'label': '720p', 'bandwidth': 2400000},
        ],
      };

    test('plays the dub MP4, never the manifest', () {
      final p = EpisodePlayback.fromJson(dubbed());
      expect(p.hls, isNotNull, reason: 'the payload does carry a ladder');
      expect(p.streamUrl(dubbed: true), 'https://cdn.example/ep12_dub_en.mp4');
      expect(p.isHlsActive(dubbed: true), isFalse);
    });

    test('the same payload on the original still takes the manifest', () {
      final p = EpisodePlayback.fromJson(dubbed());
      expect(p.streamUrl(), 'https://cdn.example/ep12/master.m3u8?exp=99&sig=abc');
    });

    test('a dubbed payload with a signed MP4 plays the signed dub', () {
      final j = dubbed()
        ..['signedVideoUrl'] = 'https://cdn.example/ep12_dub_en.mp4?exp=99&sig=z';
      final p = EpisodePlayback.fromJson(j);
      expect(p.streamUrl(dubbed: true),
          'https://cdn.example/ep12_dub_en.mp4?exp=99&sig=z');
    });
  });
}
