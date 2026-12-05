import '../../../core/zt.dart';
import 'package:flutter/material.dart';

/// One-time coach-mark overlay teaching the player's luxury gestures
/// (CODE_READINESS item 8 / Critic-1 suspect S7). Shown on the first player
/// open and again when replayed from Settings. Simple stacked hints — no
/// external packages, dismiss via "Got it".
class PlayerTutorialOverlay extends StatelessWidget {
  final VoidCallback onDismiss;

  /// Feature-flag lookup, so a tip is only taught while the gesture it
  /// describes is actually switched on. Every gesture here is behind a
  /// remote-config flag; teaching a gesture the build does not perform is the
  /// kind of coach mark that makes a first run feel broken. Defaults to ON so
  /// a caller that does not pass it behaves exactly as before.
  final bool Function(String flag)? flagOn;

  const PlayerTutorialOverlay({
    super.key,
    required this.onDismiss,
    this.flagOn,
  });

  /// Every hint carries the flag its gesture sits behind, in the same order the
  /// player checks them: swipe (episode_player_screen swipe handler),
  /// double_tap_seek, long_press_2x, edge_brightness_volume.
  static final List<(String, IconData, String, String)> allHints = [
    (
      'swipe_next_episode',
      Icons.swipe_vertical_rounded,
      zt('上下滑动', 'Swipe up or down'),
      zt('切换上一集或下一集', 'Go to the previous or next episode'),
    ),
    (
      'double_tap_seek',
      Icons.fast_forward_rounded,
      zt('双击两侧', 'Double-tap the sides'),
      zt('快进或快退10秒', 'Skip forward or back 10 seconds'),
    ),
    (
      'long_press_2x',
      Icons.speed_rounded,
      zt('长按', 'Press and hold'),
      zt('按住时两倍速播放', 'Plays at 2x while held'),
    ),
    (
      'edge_brightness_volume',
      Icons.brightness_6_rounded,
      zt('拖动边缘', 'Drag an edge'),
      zt('左侧调亮度，右侧调音量', 'Left edge brightness, right edge volume'),
    ),
  ];

  /// The hints whose gesture is switched on.
  List<(IconData, String, String)> get hints => [
        for (final (flag, icon, title, subtitle) in allHints)
          if (flagOn == null || flagOn!(flag)) (icon, title, subtitle),
      ];

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onDismiss,
        child: Material(
        color: Colors.black.withValues(alpha: 0.78),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  zt('播放手势', 'Player gestures'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  zt('几个小技巧，让观看更顺手：', 'A few tips to make watching easier:'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70, fontSize: 14),
                ),
                const SizedBox(height: 28),
                for (final (icon, title, subtitle) in hints) ...[
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(icon, color: Colors.white, size: 24),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              subtitle,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                ],
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: onDismiss,
                  child: Text(zt('知道了', 'Got it')),
                ),
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }
}
