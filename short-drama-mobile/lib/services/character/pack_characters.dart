import '../../core/hero_config.dart';
import '../../core/zt.dart';

/// Moments a pack character can be shown in. One clip exists per moment for
/// each character, so the caller names the moment and gets the right art.
enum PackMoment {
  idle,
  greeting,
  guide,
  talk,
  celebrate,
  sad,
  angry,
  joyful,
  surprised,
  sleepy,
}

/// One of the five animated companions Muse drew for the app. Every clip is a
/// 240x360 animated WebP with alpha, looped, 12-14 real frames at 24 fps.
class PackCharacter {
  const PackCharacter({
    required this.id,
    required String name,
    required String nameZh,
    required String tagline,
    required String taglineZh,
    required this.accent,
    String description = '',
    required String descriptionZh,
  })  : _name = name,
        _nameZh = nameZh,
        _tagline = tagline,
        _taglineZh = taglineZh,
        _description = description,
        _descriptionZh = descriptionZh;

  final String id;
  final String accent;

  final String _name;
  final String _nameZh;
  final String _tagline;
  final String _taglineZh;
  final String _description;
  final String _descriptionZh;

  /// Name to print. Chinese under zh, on the same rule as the copy: the older
  /// cast in `core/zt.dart` is 火灵 / 沈月 / 风羽 there, and a Latin Thunder
  /// beside 火灵 reads as an unfinished build. The two tables must agree, and a
  /// test checks that they do.
  String get name => ZT.code == 'zh' ? _nameZh : _name;

  /// Tagline for the current locale. The Chinese sits beside the English in
  /// this file rather than in the ARB, because the pack is a constant list and
  /// a pair here cannot be half-filled: both are required constructor
  /// arguments, so a new character with English only does not compile.
  String get tagline => ZT.code == 'zh' ? _taglineZh : _tagline;

  /// Description for the current locale, on the same rule as [tagline].
  String get description => ZT.code == 'zh' ? _descriptionZh : _description;

  /// English copy, for tests and for anything that must not follow the locale.
  String get nameEn => _name;
  String get taglineEn => _tagline;
  String get descriptionEn => _description;

  /// Animated clip for [moment]. Files are named after the moment, so adding a
  /// moment means dropping the file in and naming it here.
  String clip(PackMoment moment) =>
      'assets/characters/pack/$id/${_fileName(moment)}.webp';

  /// Static 240px portrait, for lists and small avatars.
  String get portrait => 'assets/characters/pack/$id/portrait.webp';

  /// 240x360 still taken from frame 0 of the idle clip: the image a view draws
  /// when it is not the one animating. Same framing as the clips, so the swap
  /// from still to animation does not jump and the figure is not cropped.
  String get still => 'assets/characters/pack/$id/still.webp';

  /// What to try, in order, for [moment]: the moment's own clip, then the
  /// still portrait. It used to fall back to the greeting clip, so any decode
  /// failure silently played a wave where the moment called for a celebration.
  /// There is no per-moment still, so the portrait is the honest fallback.
  List<String> fallbackChain(PackMoment moment) =>
      <String>[clip(moment), portrait];

  static String _fileName(PackMoment m) {
    switch (m) {
      case PackMoment.idle:
        return 'idle';
      case PackMoment.greeting:
        return 'greeting';
      case PackMoment.guide:
        return 'guide';
      case PackMoment.talk:
        return 'talk';
      case PackMoment.celebrate:
        return 'celebrate';
      case PackMoment.sad:
        return 'sad';
      case PackMoment.angry:
        return 'angry';
      case PackMoment.joyful:
        return 'joyful';
      case PackMoment.surprised:
        return 'surprised';
      case PackMoment.sleepy:
        return 'sleepy';
    }
  }
}

/// The pack as the app sees it. Everything is dashboard-controlled through the
/// `hero` block of `GET /config` (server setting `hero_json`, dashboard tab
/// "Hero settings"), with the documented defaults below used whenever the API
/// is down, a key is missing, or the value is nonsense. Turn the whole pack
/// off with `characters.pack.enabled = false` and the app falls back to the
/// code-drawn cast it shipped before.
class PackCharacters {
  PackCharacters._();

  /// Dashboard keys, documented so the dashboard and this file cannot drift.
  static const String configSection = 'characters';
  static const String configGroup = 'pack';

  /// The five characters, in the order they are offered.
  static const List<PackCharacter> all = [
    PackCharacter(
      id: 'thunder',
      name: 'Thunder',
      nameZh: '雷霆',
      tagline: 'Thunder-god monk',
      taglineZh: '雷神僧人',
      description: 'A calm monk who calls down lightning.',
      descriptionZh: '沉静的僧人，能召唤雷电。',
      accent: '#3B6FD4',
    ),
    PackCharacter(
      id: 'viper',
      name: 'Viper',
      nameZh: '蝰蛇',
      tagline: 'Special-ops fighter',
      taglineZh: '特种兵',
      description: 'Quick, quiet and always one step ahead.',
      descriptionZh: '快、静，永远比对手早一步。',
      accent: '#4C7A3A',
    ),
    PackCharacter(
      id: 'frost',
      name: 'Frost',
      nameZh: '霜',
      tagline: 'Ice assassin',
      taglineZh: '冰霜刺客',
      description: 'Cold focus, a clean strike.',
      descriptionZh: '心如寒冰，一击致命。',
      accent: '#2E4A8C',
    ),
    PackCharacter(
      id: 'blaze',
      name: 'Blaze',
      nameZh: '烈焰',
      tagline: 'Fire brawler',
      taglineZh: '烈焰格斗家',
      description: 'Loud, fearless, all heart.',
      descriptionZh: '张扬、无畏，全凭一腔热血。',
      accent: '#C0392B',
    ),
    PackCharacter(
      id: 'luna',
      name: 'Luna',
      nameZh: '月神',
      tagline: 'Moon princess',
      taglineZh: '月光公主',
      description: 'Gentle moonlight with a sharp mind.',
      descriptionZh: '温柔的月光，机敏的心。',
      accent: '#6B4A9C',
    ),
  ];

  /// Shown when the dashboard names a character that does not exist.
  static const String defaultCharacterId = 'thunder';

  static PackCharacter byId(String? id) => all.firstWhere(
        (c) => c.id == id,
        orElse: () => all.firstWhere((c) => c.id == defaultCharacterId),
      );

  /// The pack entry for [id], or null when the id belongs to something else
  /// (the old cast, or nothing). Everything that draws a character and labels
  /// it goes through here, so a name can never describe a different drawing.
  static PackCharacter? byIdOrNull(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final c in all) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// Name to print for the character drawn as [id]: the pack's name when the
  /// pack is on and owns the id, otherwise null so the caller can fall back.
  static String? nameOf(String? id) =>
      enabled ? byIdOrNull(id)?.name : null;

  static String? taglineOf(String? id) =>
      enabled ? byIdOrNull(id)?.tagline : null;

  /// Avatar image for [id], or null when the pack does not own it.
  static String? avatarOf(String? id) =>
      enabled ? byIdOrNull(id)?.portrait : null;

  /// `characters.pack.enabled`, default true: the pack is the app's companion
  /// art unless the dashboard says otherwise.
  static bool get enabled => HeroConfig.packEnabled;

  /// `characters.pack.character`, default `thunder`. An unknown id falls back
  /// to the default instead of leaving a blank space on screen.
  /// QA ONLY: the /qa-placements gallery sets this to show each character.
  /// Always null in the shipping app.
  static String? qaOverride;

  /// The companion the user picked in the chooser (a pack id), or null when
  /// none is chosen or Classic is. Set by CharacterService.
  static String? chosenId;

  static String get activeId {
    final c = chosenId;
    if (qaOverride != null) return qaOverride!;
    if (c != null && byIdOrNull(c) != null) return c;
    return HeroConfig.packCharacter;
  }

  /// The character to draw, or null when the pack is switched off.
  static PackCharacter? get active => enabled ? byId(activeId) : null;

  /// `characters.pack.moments.<moment>`, default true. A moment switched off
  /// simply does not draw a character; the surrounding screen keeps its
  /// layout, so nothing shifts.
  static bool momentEnabled(PackMoment moment) =>
      enabled && HeroConfig.packMomentEnabled(moment.name);

  /// The app's older pose names mapped onto pack moments, so every screen that
  /// already asks for a pose gets the matching clip instead of a new API.
  static PackMoment momentForPose(String pose) {
    switch (pose) {
      case 'greeting':
      case 'greeting_blink':
        return PackMoment.greeting;
      case 'celebrate':
      case 'celebrate_blink':
      case 'nextepisode':
        return PackMoment.celebrate;
      case 'crying':
        return PackMoment.sad;
      case 'angry':
        return PackMoment.angry;
      case 'joyful':
      case 'touched':
        return PackMoment.joyful;
      case 'surprised':
        return PackMoment.surprised;
      case 'sleepy':
        return PackMoment.sleepy;
      case 'present':
        return PackMoment.guide;
      case 'chest':
        return PackMoment.talk;
      case 'watching':
      case 'watching_blink':
      case 'watching_talk':
      case 'greeting_talk':
      default:
        return PackMoment.idle;
    }
  }

  /// Clip for a legacy pose name, or null when the pack is switched off.
  static String? clipForPose(String pose, {String? characterId}) {
    if (!enabled) return null;
    return byId(characterId ?? activeId).clip(momentForPose(pose));
  }

  /// Every asset the pack can draw. Used by the tests and by the precache step
  /// so a missing file is caught before it shows up as a blank space.
  static List<String> get allAssetPaths => [
        for (final c in all) ...[
          c.portrait,
          for (final m in PackMoment.values) c.clip(m),
        ],
      ];
}
