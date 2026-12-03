import 'package:video_player/video_player.dart';

/// Builds a player controller for [url]. URLs starting with `asset:` play a
/// video bundled in the app (used by the offline library sample episode);
/// everything else streams over the network.
VideoPlayerController videoControllerFor(String url) {
  if (url.startsWith('asset:')) {
    return VideoPlayerController.asset(url.substring('asset:'.length));
  }
  return VideoPlayerController.networkUrl(Uri.parse(url));
}
