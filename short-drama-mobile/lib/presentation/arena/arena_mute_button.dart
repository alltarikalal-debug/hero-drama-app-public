import 'package:flutter/material.dart';

import '../../core/zt.dart';
import '../../services/arena/arena_sound.dart';

/// The Arena's one sound switch. Put it in any Arena header row.
class ArenaMuteButton extends StatelessWidget {
  const ArenaMuteButton({super.key, this.color = const Color(0xFFF6EEE2)});

  final Color color;

  @override
  Widget build(BuildContext context) {
    final s = ArenaSound.instance;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final m = s.muted;
        return IconButton(
          key: const ValueKey('arena-mute'),
          tooltip: m ? zt('开启声音', 'Sound on') : zt('静音', 'Mute'),
          icon: Icon(m ? Icons.volume_off_rounded : Icons.volume_up_rounded,
              color: color),
          onPressed: () {
            final wasMuted = m;
            s.setMuted(!wasMuted);
            if (wasMuted) s.tap();
          },
        );
      },
    );
  }
}
