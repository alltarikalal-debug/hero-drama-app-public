import 'zt.dart';

/// Country names for the first-run picker.
///
/// The picker used to print the ISO code in capitals - BJ, CM, CN, KR, NG, TR,
/// VN - which is a database key, not a word. A viewer in Cairo reading "TR"
/// has no way to know it means Turkey, and the row reads as a debug menu
/// rather than a choice. Names come from here; a code with no name here keeps
/// its code rather than a guess, so a country the catalogue adds tomorrow
/// still renders something true.
const Map<String, String> countryNamesEn = {
  'BJ': 'Benin',
  'CM': 'Cameroon',
  'CN': 'China',
  'KR': 'South Korea',
  'NG': 'Nigeria',
  'TR': 'Türkiye',
  'VN': 'Vietnam',
};

const Map<String, String> countryNamesZh = {
  'BJ': '贝宁',
  'CM': '喀麦隆',
  'CN': '中国',
  'KR': '韩国',
  'NG': '尼日利亚',
  'TR': '土耳其',
  'VN': '越南',
};

/// The country as the viewer reads it, in the screen's own language.
String countryLabel(String iso, {bool? zh}) {
  final code = iso.trim().toUpperCase();
  final useZh = zh ?? (ZT.code == 'zh');
  final name = useZh ? countryNamesZh[code] : countryNamesEn[code];
  return (name ?? code).trim();
}
