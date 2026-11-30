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

/// Result of `GET /episodes/:id/playback`.
class EpisodePlayback {
  final String? videoUrl;
  final List<QualityOption> qualities;
  final List<String> captionLanguages;
  final List<BlurSegment> blurSegments;

  const EpisodePlayback({
    this.videoUrl,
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
        final s = c.toString();
        if (s.isNotEmpty) caps.add(s);
      }
    }
    return EpisodePlayback(
      videoUrl: rewriteMediaUrl(json['videoUrl'] as String?),
      qualities: qualities,
      captionLanguages: caps,
      blurSegments: [
        if (json['blurSegments'] is List)
          for (final b in json['blurSegments'] as List)
            if (BlurSegment.tryParse(b) != null) BlurSegment.tryParse(b)!,
      ],
    );
  }

  /// URL for [label], or null for Auto / unknown labels.
  String? urlForLabel(String label) {
    for (final q in qualities) {
      if (q.label == label) return q.url;
    }
    return null;
  }
}
