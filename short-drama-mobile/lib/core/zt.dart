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
