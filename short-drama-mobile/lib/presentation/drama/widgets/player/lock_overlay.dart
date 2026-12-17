import 'package:flutter/material.dart';

import '../../../../l10n/app_localizations.dart';

/// Shown while the player controls are locked.
///
/// The lock control is a hold, not a tap: pressing it starts a progress ring
/// around the button and shows the hint, and the ring completing unlocks. Let
/// go early and the ring empties again, so a stray tap can never unlock the
/// screen by accident.
class LockOverlay extends StatefulWidget {
  const LockOverlay({super.key, required this.onUnlock});

  /// How long the lock has to be held. The ring fills over exactly this long.
  static const Duration holdDuration = Duration(milliseconds: 900);

  final VoidCallback onUnlock;

  @override
  State<LockOverlay> createState() => _LockOverlayState();
}

class _LockOverlayState extends State<LockOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _hold = AnimationController(
    vsync: this,
    duration: LockOverlay.holdDuration,
  )..addStatusListener((status) {
      if (status == AnimationStatus.completed) widget.onUnlock();
    });

  /// The hint is on screen from the moment the lock appears, not only after a
  /// touch: a padlock with no words told a first-time viewer nothing, and the
  /// unlock is a long press they would have had to guess. A tap anywhere on the
  /// locked surface keeps it on; it never unlocks, so a stray tap is still safe.
  bool _showHint = true;

  @override
  void dispose() {
    _hold.dispose();
    super.dispose();
  }

  void _startHold() {
    _hold.forward(from: 0);
  }

  void _cancelHold() {
    if (!_hold.isAnimating) return;
    _hold.stop();
    _hold.value = 0;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context) ??
        lookupAppLocalizations(const Locale('en'));
    return Positioned.fill(
      // A Listener, not a GestureDetector: a tap recognizer up here would
      // compete with the lock button's own recognizer in the gesture arena,
      // and the button's onTapDown would not fire until the pointer came up -
      // which is exactly the hold this control needs to start on the way down.
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) {
          if (!_showHint) setState(() => _showHint = true);
        },
        child: Align(
          alignment: Alignment.centerRight,
          child: Padding(
            padding: const EdgeInsets.only(right: 16),
            child: AnimatedBuilder(
              animation: _hold,
              builder: (context, _) {
                final holding = _hold.isAnimating || _hold.value > 0;
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (holding || _showHint)
                      Flexible(
                        child: Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.6),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              child: Text(
                                l10n.playerScreenLockedHint,
                                key: const ValueKey('player_lock_hint'),
                                textAlign: TextAlign.end,
                                style: const TextStyle(
                                    color: Colors.white, fontSize: 11),
                              ),
                            ),
                          ),
                        ),
                      ),
                    Semantics(
                      button: true,
                      label: l10n.playerScreenLockedHint,
                      // Raw pointer events, not a tap recognizer: the hold has
                      // to start on the way down, and a recognizer's onTapDown
                      // waits for the gesture arena to settle.
                      child: Listener(
                        key: const ValueKey('player_unlock_hold'),
                        behavior: HitTestBehavior.opaque,
                        onPointerDown: (_) => _startHold(),
                        onPointerUp: (_) => _cancelHold(),
                        onPointerCancel: (_) => _cancelHold(),
                        child: SizedBox(
                          width: 56,
                          height: 56,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              SizedBox(
                                width: 56,
                                height: 56,
                                child: CircularProgressIndicator(
                                  value: _hold.value,
                                  strokeWidth: 3,
                                  backgroundColor: Colors.white24,
                                  valueColor: const AlwaysStoppedAnimation(
                                      Colors.white),
                                ),
                              ),
                              Container(
                                width: 46,
                                height: 46,
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.5),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.lock_rounded,
                                    color: Colors.white, size: 22),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
