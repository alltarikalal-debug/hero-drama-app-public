import 'package:flutter/widgets.dart';

/// Tiny in-app translator for the companion/arena/rewards layer, which was
/// written Chinese-first. Chinese stays for the zh locale,
/// English for everyone else. [ZT.code] follows the app locale (set once in
/// the MaterialApp builder).
class ZT {
  ZT._();
  static String code = 'en';
  static void sync(BuildContext context) {
    code = Localizations.localeOf(context).languageCode;
  }
}

/// [zt] with the locale handed in by the caller.
///
/// A pure function or a data getter has no widget tree to ask, so it takes the
/// locale it is drawn in. Without one the value comes from [ZT.code], the
/// process-wide default: a zh tree with the code left at 'en' drew English
/// inside a Chinese sentence.
String ztFor(String zh, String en, String? localeName) =>
    (localeName ?? ZT.code) == 'zh' ? zh : en;

String zt(String zh, String en) => ztFor(zh, en, null);

/// "N rounds left", with the singular the English branch used to miss.
String ztRoundsLeft(int rounds) => rounds == 1
    ? zt('剩 1 回合', '1 round left')
    : zt('剩 $rounds 回合', '$rounds rounds left');

/// "N eps behind", with the singular the English branch used to miss.
String ztEpsBehind(int eps) =>
    eps == 1 ? zt('差 1 集', '1 ep') : zt('差 $eps 集', '$eps eps');

final _rtlStrong = RegExp(r'[\u0590-\u08FF\uFB1D-\uFDFF\uFE70-\uFEFF]');
final _ltrStrong = RegExp(
    r'[A-Za-z\u00C0-\u024F\u0370-\u03FF\u0400-\u04FF\u3040-\u30FF\u4E00-\u9FFF\uAC00-\uD7AF]');

/// Paragraph direction for [text], from its first strong character (the
/// Unicode bidi "first strong" rule). Most copy in this app is LTR text
/// rendered inside whatever directionality the ambient locale imposes:
/// under an RTL locale the sentence keeps its LTR word order, but the
/// bidi algorithm reorders its trailing period to the START of the line
/// (".Subscriptions are not available right now", V2 audit D5). Giving a
/// Text the direction of its own content isolates it from the ambient
/// directionality, so its punctuation stays where it was written.
TextDirection textDirectionFor(String text) {
  for (final rune in text.runes) {
    final ch = String.fromCharCode(rune);
    if (_rtlStrong.hasMatch(ch)) return TextDirection.rtl;
    if (_ltrStrong.hasMatch(ch)) return TextDirection.ltr;
  }
  return TextDirection.ltr;
}

final _cjk = RegExp(r'[\u3400-\u9fff]');

/// Catalogue text can arrive carrying both languages in one field, either as
/// "English / 中文" or as a Chinese segment inside an English sentence (the
/// series synopsis does both: "Modern family / 现代家庭. Trial set: ...").
/// The English UI shows the English only; the zh locale keeps the text as it
/// was sent.
String ztOneLanguage(String raw) {
  if (raw.isEmpty || ZT.code == 'zh' || !_cjk.hasMatch(raw)) return raw;
  // Pair form: keep the half without Chinese.
  var s = raw.replaceAllMapped(
      RegExp(r'([^/\n]+?)\s*/\s*([^/\n]+?)(?=\s*[.。;；]|$)'), (m) {
    final a = m.group(1)!.trim();
    final b = m.group(2)!.trim();
    final aC = _cjk.hasMatch(a), bC = _cjk.hasMatch(b);
    if (aC != bC) return aC ? b : a;
    return m.group(0)!;
  });
  // Anything Chinese left is a stray segment: drop it, then tidy the gap.
  s = s.replaceAll(RegExp(r'[\u3400-\u9fff][\u3400-\u9fff\s，。、；：]*'), ' ');
  s = s.replaceAllMapped(RegExp(r'\s+([.,;])'), (m) => m.group(1)!);
  s = s.replaceAllMapped(RegExp(r'([.,;])\s*([.,;])'), (m) => m.group(1)!);
  s = s.replaceAll(RegExp(r'\s{2,}'), ' ');
  return s.trim();
}

const Map<String, String> _names = {
  'huoling': 'Huo Ling',
  'shenyue': 'Shen Yue',
  'fengyu': 'Feng Yu',
  'xuelian': 'Xue Han',
  'jinlei': 'Jin Lei',
  'blaze': 'Blaze',
  'luna': 'Luna',
  'viper': 'Viper',
  'frost': 'Frost',
  'thunder': 'Thunder',
  'classic': 'Classic',
};
const Map<String, String> _namesZh = {
  'huoling': '火铃',
  'shenyue': '沈月',
  'fengyu': '风羽',
  'xuelian': '雪寒',
  'jinlei': '金蕾',
  // The pack characters are named too, so they get names in Chinese as well:
  // a Latin Thunder beside 火铃 reads as an unfinished build. These five must
  // agree with nameZh in services/character/pack_characters.dart, and a test
  // in chinese_strings_test.dart holds the two together.
  'blaze': '烈焰',
  'luna': '月神',
  'viper': '蝰蛇',
  'frost': '霜',
  'thunder': '雷霆',
  'classic': '经典',
};

/// Display name of a companion for the current language.
String charName(String id) =>
    (ZT.code == 'zh' ? _namesZh[id] : _names[id]) ?? '';

/// Chinese-name lookup that only answers for the zh locale (the English
/// name is shown elsewhere, so other locales get null and fall back).
class ZhNames {
  const ZhNames();
  String? operator [](String id) => ZT.code == 'zh' ? _namesZh[id] : null;
}
