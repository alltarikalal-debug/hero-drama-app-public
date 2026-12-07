import 'package:flutter/foundation.dart';
import 'package:video_player/video_player.dart';

import '../../models/drama/episode_model.dart';
import '../../models/drama/series_model.dart';

/// One playback session, owned by nobody and adopted by whoever is showing it.
///
/// The player screen used to own its controller outright: closing the screen
/// disposed the video, so leaving an episode always ended it. A mini player
/// needs the opposite, the video outliving the screen, and the cheap way to get
/// that (a second controller, or a second player instance) would restart the
/// stream, double the decoder, and break the rules the player already keeps
/// about resume, preload and ads. So this is a single holder: the screen hands
/// its live controller over when it leaves, the mini bar adopts it, and the
/// screen takes it back when the viewer returns. One controller, one session,
/// and the position never leaves the object that is playing it.
class PlaybackSession extends ChangeNotifier {
  PlaybackSession._();

  static final PlaybackSession instance = PlaybackSession._();

  VideoPlayerController? _controller;
  bool _mini = false;
  String? _episodeId;
  String? _seriesId;
  String? _seriesTitle;
  String? _episodeLabel;
  SeriesModel? _series;
  List<EpisodeModel> _episodes = const [];
  int _index = 0;

  VideoPlayerController? get controller => _controller;
  String? get episodeId => _episodeId;
  String? get seriesId => _seriesId;
  String? get seriesTitle => _seriesTitle;
  String? get episodeLabel => _episodeLabel;
  SeriesModel? get series => _series;
  List<EpisodeModel> get episodes => _episodes;
  int get index => _index;

  /// True while the session is playing somewhere other than the player screen.
  /// Ads read this: an interstitial belongs to the player, never to the bar.
  bool get isMini => _mini && _controller != null;

  /// The player screen hands its live controller over as it leaves. The
  /// controller is not disposed and not restarted; it keeps playing exactly
  /// where it was.
  void handoff({
    required VideoPlayerController controller,
    required String episodeId,
    required String seriesId,
    required String seriesTitle,
    required String episodeLabel,
    required SeriesModel series,
    required List<EpisodeModel> episodes,
    required int index,
  }) {
    _controller = controller;
    _episodeId = episodeId;
    _seriesId = seriesId;
    _seriesTitle = seriesTitle;
    _episodeLabel = episodeLabel;
    _series = series;
    _episodes = List.unmodifiable(episodes);
    _index = index;
    _mini = true;
    notifyListeners();
  }

  /// The player screen takes the session back, but only for the episode it is
  /// actually about to show. A different episode means this session is stale:
  /// it is closed here so the app never ends up with two live controllers.
  Future<VideoPlayerController?> takeForPlayer(String episodeId) async {
    final c = _controller;
    if (c == null) return null;
    if (episodeId != _episodeId) {
      await close();
      return null;
    }
    _controller = null;
    _mini = false;
    notifyListeners();
    return c;
  }

  /// A full-screen ad (rewarded) must not play with the bar's audio behind it.
  void pauseForAd() {
    if (!isMini) return;
    try {
      _controller?.pause();
    } catch (_) {}
  }

  /// Ends the session for good: the bar's close button, a stale session, or
  /// the end of the episode. Disposal is best-effort so a dead controller can
  /// never take the bar down with it.
  Future<void> close() async {
    final c = _controller;
    _controller = null;
    _mini = false;
    _episodeId = null;
    _seriesId = null;
    _seriesTitle = null;
    _episodeLabel = null;
    _series = null;
    _episodes = const [];
    _index = 0;
    notifyListeners();
    if (c == null) return;
    try {
      await c.pause();
    } catch (_) {}
    try {
      await c.dispose();
    } catch (_) {}
  }

  @visibleForTesting
  void resetForTest() {
    _controller = null;
    _mini = false;
    _episodeId = null;
    _seriesId = null;
    _seriesTitle = null;
    _episodeLabel = null;
    _series = null;
    _episodes = const [];
    _index = 0;
  }
}
