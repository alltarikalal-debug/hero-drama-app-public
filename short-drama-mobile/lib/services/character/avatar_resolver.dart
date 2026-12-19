import 'character_service.dart';
import 'pack_characters.dart';

/// One place that turns a stored or bundled avatar reference into the art the
/// app draws today.
///
/// Profiles saved before the pack existed stored a path of the form
/// `assets/characters/huoling/avatar.webp`. Those ids are not pack ids, so
/// every surface that resolved the path directly fell through to a blank
/// circle or an initials letter while the rest of the app showed the new cast.
/// The mapping itself is not written here: [CharacterService.legacyToPack] is
/// the one map, and [CharacterService.migrate] is the one lookup.
///
/// A path that resolves to nothing is returned unchanged - a caller's own
/// fallback then applies, and there is only ever one of those per surface.
class AvatarResolver {
  AvatarResolver._();

  static final RegExp _legacyAvatar =
      RegExp(r'^assets/characters/([a-z0-9_]+)/avatar\.webp$');

  /// True when [path] is a pre-pack companion avatar.
  static bool isLegacy(String? path) =>
      path != null && _legacyAvatar.hasMatch(path);

  /// The pack portrait for a character id, old or new. Null when the pack is
  /// switched off, in which case the caller keeps the art it already had.
  static String? packPortraitFor(String? id) =>
      PackCharacters.avatarOf(CharacterService.migrate(id));

  /// The face to draw for a character id, old or new.
  ///
  /// Pack portrait when the pack owns the id (directly, or through the legacy
  /// map); the pre-pack cast art when it does not; null for no id at all. Every
  /// surface that draws a companion or an arena face calls this instead of
  /// composing `assets/characters/<id>/avatar.webp` itself, so the rule lives
  /// here once and a rename cannot leave one screen on the old set.
  static String? portraitFor(String? id) =>
      id == null ? null : (packPortraitFor(id) ?? 'assets/characters/$id/avatar.webp');

  /// The path the app should draw for [path].
  ///
  /// - a legacy companion avatar resolves to the pack portrait of the
  ///   character that stands in its place;
  /// - anything else is returned as it came in, including a pack path, a
  ///   network URL and a bundled logo.
  static String? resolve(String? path) {
    if (path == null || path.isEmpty) return null;
    final m = _legacyAvatar.firstMatch(path);
    if (m != null) {
      final portrait = packPortraitFor(m.group(1));
      if (portrait != null) return portrait;
    }
    return path;
  }
}
