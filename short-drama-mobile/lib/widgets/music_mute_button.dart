import 'package:flutter/material.dart';

import '../services/audio_service.dart';

/// Small always-reachable music on/off button. Hidden during the intro and
/// over the video player. One tap mutes the background music, the choice is
/// remembered (AudioService), sound effects keep their own switch.
class MusicMuteButton extends StatelessWidget {
  const MusicMuteButton({super.key});

  @override
  Widget build(BuildContext context) {
    final a = AudioService.instance;
    if (a == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: a,
      builder: (context, _) {
        if (a.inPlayer || a.splashHolding) return const SizedBox.shrink();
        final muted = a.musicMuted;
        return Positioned(
          right: 8,
          bottom: MediaQuery.of(context).padding.bottom + 96,
          child: Material(
            color: Colors.black.withValues(alpha: 0.45),
            shape: const CircleBorder(),
            child: InkWell(
              key: const ValueKey('music-mute-button'),
              customBorder: const CircleBorder(),
              onTap: () => a.setMusicMuted(!muted),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Icon(
                  muted ? Icons.music_off_rounded : Icons.music_note_rounded,
                  size: 20,
                  color: Colors.white.withValues(alpha: muted ? 0.6 : 0.9),
                  semanticLabel: muted ? 'Music off' : 'Music on',
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
