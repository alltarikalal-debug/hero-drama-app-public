import '../../core/hero_config.dart';
import 'pack_characters.dart';

/// The bust set: one still portrait per companion and mood, 240x240 PNG with
/// alpha, named `<character>_<state>.png` under assets/characters/bust/.
///
/// Four of the twenty (the frost states) were still being re-emitted when this
/// landed, so nothing here assumes a file exists: [fallbackChain] always ends
/// at art the pack already ships.
class PackBust {
  PackBust._();

  /// Dashboard: `companions.bust`, default on.
  static bool get enabled => HeroConfig.bustEnabled;

  static const List<String> characters = [
    'thunder',
    'viper',
    'frost',
    'blaze',
    'luna',
  ];

  static const List<String> states = ['greeting', 'celebrate', 'idle', 'sad'];

  static String asset(String characterId, String state) =>
      'assets/characters/bust/${characterId}_$state.png';

  /// The bust for a character and mood, or the pack's own art when that bust
  /// is missing: the character's idle bust, then its portrait.
  static List<String> fallbackChain(String characterId, String state) {
    final chain = <String>[asset(characterId, state)];
    if (state != 'idle') chain.add(asset(characterId, 'idle'));
    if (PackCharacters.enabled) {
      chain.add(PackCharacters.byId(characterId).portrait);
    }
    return chain;
  }

  /// Every file this set can point at, for the bundle test.
  static List<String> get allAssets => [
        for (final c in characters)
          for (final s in states) asset(c, s),
      ];
}
