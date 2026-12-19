import '../../core/media_url.dart';

/// One playable quality rendition of an episode.
class QualityOption {
  final String label;
  final String url;

  const QualityOption({required this.label, required this.url});

  factory QualityOption.fromJson(Map<String, dynamic> json) {
    return QualityOption(
      label: (json['label'] as String?) ?? '',
      url: rewriteMediaUrl(json['url'] as String?) ?? '',
    );
  }
}

/// Whether the quality menu should be offered at all (CODE_READINESS
/// item 9): only when the playback carries at least two DISTINCT rendition
/// URLs. A menu whose every entry plays the identical file is dishonest —
/// while the backend serves a single URL for all labels, the menu hides.
bool qualityMenuVisible(List<QualityOption> qualities) {
  return qualities
          .map((q) => q.url)
          .where((u) => u.isNotEmpty)
          .toSet()
          .length >=
      2;
}

/// A dashboard-defined blur over part of the video: from second [from] to
/// second [to], over the whole frame or a region (fractions of the frame).
class BlurSegment {
  const BlurSegment({
    required this.from,
    required this.to,
    this.x = 0,
    this.y = 0,
    this.w = 1,
    this.h = 1,
    this.sigma = 14,
  });
  final double from;
  final double to;
  final double x, y, w, h;
  final double sigma;

  bool activeAt(double seconds) => seconds >= from && seconds < to;

  static BlurSegment? tryParse(dynamic j) {
    if (j is! Map) return null;
    double d(dynamic v, double def) => (v is num) ? v.toDouble() : def;
    final f = d(j['from'], -1), t = d(j['to'], -1);
    if (f < 0 || t <= f) return null;
    return BlurSegment(
      from: f,
      to: t,
      x: d(j['x'], 0).clamp(0.0, 1.0),
      y: d(j['y'], 0).clamp(0.0, 1.0),
      w: d(j['w'], 1).clamp(0.01, 1.0),
      h: d(j['h'], 1).clamp(0.01, 1.0),
      sigma: d(j['sigma'], 14).clamp(2.0, 40.0),
    );
  }
}

/// One rung of the server's HLS ladder. The server publishes the ladder with
/// the manifest; the bandwidth is what a client needs to decide which rung it
/// can carry, and there is deliberately no URL here: the manifest is signed as
/// a whole and the server rewrites every variant and segment URI inside it.
class HlsRung {
  const HlsRung({
    required this.label,
    this.width = 0,
    this.height = 0,
    this.bandwidth = 0,
    this.mode = '',
  });

  final String label;
  final int width;
  final int height;
  final int bandwidth;
  final String mode;

  static HlsRung? tryParse(dynamic j) {
    if (j is! Map) return null;
    final label = '${j['label'] ?? ''}'.trim();
    if (label.isEmpty) return null;
    int i(dynamic v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
    return HlsRung(
      label: label,
      width: i(j['width']),
      height: i(j['height']),
      bandwidth: i(j['bandwidth']),
      mode: '${j['mode'] ?? ''}',
    );
  }
}

/// The optional `hls` key of GET /episodes/:id/playback.
///
/// The server sends it only when a transcode has been published for the
/// episode, and the server builds it from the BASE episode, never from a dub.
/// So a dubbed playback must never use this even when it is present: the
/// manifest carries the original audio under the picture.
class HlsPlayback {
  const HlsPlayback({
    required this.manifestUrl,
    this.expiresAt = 0,
    this.durationSeconds = 0,
    this.ladder = const [],
  });

  final String manifestUrl;
  final int expiresAt;
  final int durationSeconds;
  final List<HlsRung> ladder;

  /// Null when the key is absent, when the manifest URL is empty, or when the
  /// payload is not an object. Every one of those keeps the client on the MP4.
  static HlsPlayback? tryParse(dynamic j) {
    if (j is! Map) return null;
    final url = rewriteMediaUrl('${j['manifestUrl'] ?? ''}'.trim());
    if (url == null || url.isEmpty) return null;
    int i(dynamic v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
    final rungs = <HlsRung>[];
    final raw = j['ladder'];
    if (raw is List) {
      for (final r in raw) {
        final rung = HlsRung.tryParse(r);
        if (rung != null) rungs.add(rung);
      }
    }
    return HlsPlayback(
      manifestUrl: url,
      expiresAt: i(j['expiresAt']),
      durationSeconds: i(j['durationSeconds']),
      ladder: rungs,
    );
  }
}

/// Result of `GET /episodes/:id/playback`.
class EpisodePlayback {
  final String? videoUrl;

  /// Server-signed copy of [videoUrl] (`exp` and `sig` appended). Present only
  /// when the server has a playback signing secret; the app used to ignore it.
  final String? signedVideoUrl;

  /// The optional HLS ladder. Null whenever the server has nothing published
  /// for this episode, which is the rollback path: the MP4 plays as before.
  final HlsPlayback? hls;

  final List<QualityOption> qualities;
  final List<String> captionLanguages;
  final List<BlurSegment> blurSegments;

  const EpisodePlayback({
    this.videoUrl,
    this.signedVideoUrl,
    this.hls,
    this.qualities = const [],
    this.captionLanguages = const [],
    this.blurSegments = const [],
  });

  factory EpisodePlayback.fromJson(Map<String, dynamic> json) {
    final rawQualities = json['qualities'];
    final qualities = <QualityOption>[];
    if (rawQualities is List) {
      for (final q in rawQualities) {
        if (q is Map) {
          final opt = QualityOption.fromJson(Map<String, dynamic>.from(q));
          if (opt.url.isNotEmpty && opt.label.isNotEmpty) qualities.add(opt);
        }
      }
    }
    final rawCaps = json['captionLanguages'];
    final caps = <String>[];
    if (rawCaps is List) {
      for (final c in rawCaps) {
        // An entry is {lang: 'en'} now - source and status are gone. A plain
        // string is still accepted because the bundled mock catalogue sends
        // one, and it is the same value.
        final s = c is Map ? (c['lang'] as String? ?? '') : c.toString();
        if (s.isNotEmpty) caps.add(s);
      }
    }
    return EpisodePlayback(
      videoUrl: rewriteMediaUrl(json['videoUrl'] as String?),
      signedVideoUrl: rewriteMediaUrl(json['signedVideoUrl'] as String?),
      hls: HlsPlayback.tryParse(json['hls']),
      qualities: qualities,
      captionLanguages: caps,
      blurSegments: [
        if (json['blurSegments'] is List)
          for (final b in json['blurSegments'] as List)
            if (BlurSegment.tryParse(b) != null) BlurSegment.tryParse(b)!,
      ],
    );
  }

  /// The URL the player should open.
  ///
  /// [dubbed] is true when a dub language is selected. The server builds the
  /// HLS ladder from the base episode, so a dubbed playback must never take
  /// it: the manifest would put the original audio under the picture. A dubbed
  /// episode plays its progressive MP4, exactly as it did before HLS existed.
  ///
  /// With no `hls` key this returns the signed URL when the server sent one and
  /// [videoUrl] otherwise, which is the pre-HLS behaviour with the signature
  /// the server has been adding and the client has been dropping.
  String? streamUrl({bool dubbed = false}) {
    final manifest = hls?.manifestUrl;
    if (!dubbed && manifest != null && manifest.isNotEmpty) return manifest;
    final signed = signedVideoUrl;
    if (signed != null && signed.isNotEmpty) return signed;
    return videoUrl;
  }

  /// True when [streamUrl] is the HLS manifest rather than a progressive file.
  /// The quality menu is meaningless against the manifest: the ladder decides.
  bool isHlsActive({bool dubbed = false}) =>
      !dubbed && (hls?.manifestUrl.isNotEmpty ?? false);

  /// URL for [label], or null for Auto / unknown labels.
  String? urlForLabel(String label) {
    for (final q in qualities) {
      if (q.label == label) return q.url;
    }
    return null;
  }
}
