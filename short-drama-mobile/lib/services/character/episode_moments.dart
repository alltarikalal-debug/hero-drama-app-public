import '../../core/zt.dart';

/// Item 11: the companion comments on the episode while it plays.
///
/// The words live here, in both languages, keyed to moments rather than to
/// timestamps: a series has no fixed episode length in the catalogue, so a
/// moment is a fraction of the episode. Each moment is said at most once per
/// episode, in order, and a seek backwards does not replay what was already
/// said. Nothing here is per-series copy: the lines have to be true of any
/// episode, which is also why they never name a character or a plot point.
class EpisodeMoments {
  EpisodeMoments._();

  /// The moment a line belongs to, and where in the episode it lands.
  static const List<({String id, double at, List<String> zh, List<String> en})>
      moments = [
    (
      id: 'opening',
      at: 0.06,
      zh: ['开始了，我陪你一起看。', '坐好，我们开始。'],
      en: ['Here we go, I am watching with you.', 'Settle in, it is starting.'],
    ),
    (
      id: 'turn',
      at: 0.35,
      zh: ['哎，这里好像不太对劲。', '这一下我没料到。'],
      en: ['Wait, something feels off here.', 'I did not see that coming.'],
    ),
    (
      id: 'climax',
      at: 0.68,
      zh: ['名场面来了，你看到了吗？', '我心跳都快了。'],
      en: ['This is the scene. Did you see it?', 'My heart is racing.'],
    ),
    (
      id: 'ending',
      at: 0.9,
      zh: ['快结束了，别急着走。', '这一集要收尾了。'],
      en: ['Almost over, do not rush off.', 'This one is wrapping up.'],
    ),
  ];

  /// The line for [momentId] in the language of the screen. [salt] makes the
  /// pick stable for a given episode instead of random per rebuild.
  static String line(String momentId, {int salt = 0}) {
    for (final m in moments) {
      if (m.id != momentId) continue;
      final lines = ZT.code == 'zh' ? m.zh : m.en;
      if (lines.isEmpty) return '';
      return lines[salt.abs() % lines.length];
    }
    return '';
  }
}

/// Tracks which moments an episode has already said.
///
/// [poll] is fed the playback progress (0..1) on every tick and answers with
/// the moment that has just been crossed, or null. A jump forward says only the
/// last crossed moment, not all of them at once, so a viewer who scrubs to the
/// end does not get four lines in a row.
class MomentTracker {
  MomentTracker({this.salt = 0});

  final int salt;
  final Set<String> _said = <String>{};

  /// Moments already spoken this episode.
  Set<String> get said => Set.unmodifiable(_said);

  void reset() => _said.clear();

  String? poll(double progress) {
    if (progress.isNaN || progress <= 0) return null;
    String? crossed;
    double crossedAt = -1;
    for (final m in EpisodeMoments.moments) {
      if (_said.contains(m.id)) continue;
      if (progress >= m.at && m.at > crossedAt) {
        crossed = m.id;
        crossedAt = m.at;
      }
    }
    if (crossed == null) return null;
    // Everything up to and including this moment counts as said: a viewer who
    // starts at 70% should not then hear the 6% and 35% lines.
    for (final m in EpisodeMoments.moments) {
      if (m.at <= crossedAt) _said.add(m.id);
    }
    return EpisodeMoments.line(crossed, salt: salt);
  }
}
