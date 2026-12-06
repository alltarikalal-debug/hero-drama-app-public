import 'package:video_player/video_player.dart';

/// Test seam: when set, [videoControllerFor] returns this instead of a real
/// controller. Null in production, so the real factory is the only path the
/// app can take. The tests that need it are the ones proving the player and
/// the Shorts feed recover when a decoder never answers — which cannot be
/// observed with a controller that talks to a real platform decoder.
VideoPlayerController Function(String url)? debugVideoControllerFactory;

/// Builds a player controller for [url]. URLs starting with `asset:` play a
/// video bundled in the app (used by the offline library sample episode);
/// everything else streams over the network.
VideoPlayerController videoControllerFor(String url) {
  final override = debugVideoControllerFactory;
  if (override != null) return override(url);
  if (url.startsWith('asset:')) {
    return VideoPlayerController.asset(url.substring('asset:'.length));
  }
  return VideoPlayerController.networkUrl(Uri.parse(url));
}
