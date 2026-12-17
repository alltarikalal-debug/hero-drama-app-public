import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// True while a game's result card is on screen. The Games hub reads it to dim
/// and lock the cards and the toggle behind the card, so nothing that is not
/// part of the result looks tappable.
class GameResult {
  GameResult._();
  static final ValueNotifier<bool> snakeOver = ValueNotifier<bool>(false);
  static final ValueNotifier<bool> match3Over = ValueNotifier<bool>(false);

  /// Safe to call from build: the write waits for the end of the frame.
  static void set(ValueNotifier<bool> n, bool v) {
    if (n.value == v) return;
    SchedulerBinding.instance.addPostFrameCallback((_) => n.value = v);
  }
}
