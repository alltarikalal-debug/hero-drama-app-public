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

String zt(String zh, String en) => ZT.code == 'zh' ? zh : en;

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
  'blaze': 'Blaze',
  'luna': 'Luna',
  'viper': 'Viper',
  'frost': 'Frost',
  'thunder': 'Thunder',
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
