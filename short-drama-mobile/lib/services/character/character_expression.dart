import 'package:flutter/foundation.dart';

/// The three reaction moods the cast was drawn for but nothing triggered yet.
enum CharacterMood { surprised, joyful, touched }

extension CharacterMoodPose on CharacterMood {
  /// Pose file name inside `assets/characters/<id>/`.
  String get pose => switch (this) {
        CharacterMood.surprised => 'surprised',
        CharacterMood.joyful => 'joyful',
        CharacterMood.touched => 'touched',
      };
}

/// The companion's current reaction, shared by every screen that shows the
/// companion. App events call [trigger]; the character widget reads [mood]
/// and swaps to that pose for a moment.
///
/// Local only: nothing is sent anywhere and nothing is persisted. There is no
/// timer in here on purpose, so a widget that leaves the tree cannot leave a
/// pending timer behind; the pose simply expires when [mood] is read late.
class CharacterExpression extends ChangeNotifier {
  CharacterExpression._();

  static final CharacterExpression instance = CharacterExpression._();

  @visibleForTesting
  factory CharacterExpression.forTest() => CharacterExpression._();

  CharacterMood? _mood;
  DateTime? _until;
  int _seq = 0;

  /// Changes on every trigger, so a widget can tell a new reaction from a
  /// re-read of the same one.
  int get seq => _seq;

  /// How long a reaction stays up, in milliseconds.
  static const int holdMs = 2600;

  /// The mood that is still live, or null.
  CharacterMood? get mood {
    final until = _until;
    if (_mood == null || until == null) return null;
    return DateTime.now().isBefore(until) ? _mood : null;
  }

  bool get active => mood != null;

  void trigger(CharacterMood mood, {Duration hold = const Duration(milliseconds: holdMs)}) {
    _mood = mood;
    _until = DateTime.now().add(hold);
    _seq++;
    notifyListeners();
  }

  void clear() {
    if (_mood == null) return;
    _mood = null;
    _until = null;
    notifyListeners();
  }

  @visibleForTesting
  void resetForTest() {
    _mood = null;
    _until = null;
    _seq = 0;
  }
}
