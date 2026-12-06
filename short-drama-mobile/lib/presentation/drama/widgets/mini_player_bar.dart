import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';

import '../../../services/media/audio_service.dart';
import '../../../services/player/playback_session.dart';
import '../../../theme/app_theme.dart';
import '../drama_navigation.dart';

/// The mini player: one thin bar above the tab bar that keeps the episode the
/// viewer left playing, with play/pause, a way back to the full player, and a
/// close button that ends the session.
///
/// It renders the session's own controller. It never creates one and never
/// seeks: the video is already playing where the viewer left it, so returning
/// to the player resumes the same stream instead of restarting the episode.
class MiniPlayerBar extends StatelessWidget {
  const MiniPlayerBar({super.key});

  static const double height = 56;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: PlaybackSession.instance,
      builder: (context, _) {
        final session = PlaybackSession.instance;
        final controller = session.controller;
        if (!session.isMini || controller == null) {
          return const SizedBox.shrink();
        }
        return _bar(context, session, controller);
      },
    );
  }

  Widget _bar(BuildContext context, PlaybackSession session,
      VideoPlayerController controller) {
    return Material(
      key: const Key('mini_player_bar'),
      color: AppTheme.backgroundDark,
      child: InkWell(
        onTap: () => _returnToPlayer(context, session),
        child: SizedBox(
          height: height,
          child: Row(
            children: [
              SizedBox(
                width: 96,
                height: height,
                child: controller.value.isInitialized
                    ? FittedBox(
                        fit: BoxFit.cover,
                        clipBehavior: Clip.hardEdge,
                        child: SizedBox(
                          width: controller.value.size.width,
                          height: controller.value.size.height,
                          child: VideoPlayer(controller),
                        ),
                      )
                    : Container(
                        color: Colors.black,
                        alignment: Alignment.center,
                        child: const Icon(Icons.movie_outlined,
                            color: Colors.white38, size: 20),
                      ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      session.seriesTitle ?? '',
                      key: const Key('mini_player_title'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600),
                    ),
                    if ((session.episodeLabel ?? '').isNotEmpty)
                      Text(
                        session.episodeLabel!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            const TextStyle(color: Colors.white70, fontSize: 11),
                      ),
                  ],
                ),
              ),
              ValueListenableBuilder<VideoPlayerValue>(
                valueListenable: controller,
                builder: (context, value, _) => IconButton(
                  key: const Key('mini_player_play_pause'),
                  icon: Icon(value.isPlaying ? Icons.pause : Icons.play_arrow,
                      color: Colors.white),
                  tooltip: value.isPlaying ? 'Pause' : 'Play',
                  onPressed: () => _toggle(controller),
                ),
              ),
              IconButton(
                key: const Key('mini_player_close'),
                icon: const Icon(Icons.close, color: Colors.white70),
                tooltip: 'Close',
                onPressed: () => _close(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _toggle(VideoPlayerController controller) {
    try {
      if (!controller.value.isInitialized) return;
      if (controller.value.isPlaying) {
        controller.pause();
      } else {
        controller.play();
      }
    } catch (_) {}
  }

  Future<void> _close(BuildContext context) async {
    final audio = _audio(context);
    await PlaybackSession.instance.close();
    try {
      audio?.exitPlayer();
    } catch (_) {}
  }

  void _returnToPlayer(BuildContext context, PlaybackSession session) {
    final series = session.series;
    if (series == null || session.episodes.isEmpty) return;
    DramaNav.openPlayer(
      context,
      series: series,
      episodes: session.episodes,
      startIndex: session.index,
    );
  }

  AudioService? _audio(BuildContext context) {
    try {
      return context.read<AudioService>();
    } catch (_) {
      return null;
    }
  }
}
