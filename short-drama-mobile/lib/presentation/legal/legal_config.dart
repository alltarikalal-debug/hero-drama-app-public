/// Single place for the facts that legal pages quote. Nothing here is
/// invented: anything the owner has not supplied stays a marked placeholder.
class LegalConfig {
  const LegalConfig._();

  /// Official website, always lowercase.
  static const String website = 'www.herodramaapp.com';
  static const String websiteUrl = 'https://www.herodramaapp.com';

  // Placeholders the owner must fill (see docs/legal-placeholders.md).
  // Company details supplied by the owner (Dec 2, 2026). The dashboard legal
  // editor can still override them (GET /legal values).
  static const String companyZh = '广州大白小黑影视传媒有限公司';
  static const String companyEn = 'Guangzhou Dabai Xiaohei Film & Television Media Co., Ltd.';
  static const String addressZh = '广东省广州市天河区珠江新城星汇国际中心A座1208室';
  static const String addressEn =
      'Room 1208, Tower A, Xinghui International Center, Zhujiang New Town, Tianhe District, Guangzhou, Guangdong, China';
  static const String phoneDefault = '+86 131 2345 6789';
  static const String countryEn = 'China';
  static const String countryZh = '中国';
  static String phone = phoneDefault;
  /// Dashboard overrides (Legal & Store). Empty = use the bundled defaults.
  static String companyOverride = '';
  static String addressOverride = '';
  static String countryOverride = '';
  static String sealUrl = '';
  static String siteHost = website;
  static String siteUrl = websiteUrl;
  static String company = '$companyEn ($companyZh)';
  static String address = '$addressEn ($addressZh)';
  static String supportEmail = '[SUPPORT EMAIL]';
  /// Copyright notices go to the support address unless the dashboard sets a
  /// separate one. The support email is the only value the owner still supplies.
  static String _dmcaOverride = '';
  static String get dmcaEmail => _dmcaOverride.isEmpty ? supportEmail : _dmcaOverride;
  static String jurisdiction = defaultJurisdiction;
  static String jurisdictionZh = defaultJurisdictionZh;
  static String effectiveDate = defaultEffectiveDate;

  /// Proposed public addresses of the same pages on the website. The pages
  /// must be published there before store submission.
  static const String privacyWebUrl = '$websiteUrl/privacy';
  static const String termsWebUrl = '$websiteUrl/terms';
  static const String deleteWebUrl = '$websiteUrl/delete-account';

  static final String _phCompany = '$companyEn ($companyZh)';
  static final String _phAddress = '$addressEn ($addressZh)';
  static const String _phEmail = '[SUPPORT EMAIL]';
  static const String defaultJurisdiction =
      "the People's Republic of China (courts of Guangzhou)";
  static const String defaultJurisdictionZh = '中华人民共和国（广州市有管辖权的法院）';
  static const String defaultEffectiveDate = '2026-12-05';

  /// Per-page text overrides edited in the dashboard: slug -> {en, zh}.
  static Map<String, Map<String, String>> overrides = {};

  /// Applies the dashboard legal editor payload (GET /legal). Empty or
  /// missing values keep the marked placeholder.
  static void applyRemote(Map<String, dynamic>? data) {
    final v = (data?['values'] is Map) ? Map<String, dynamic>.from(data!['values'] as Map) : const <String, dynamic>{};
    String pick(String k, String ph) {
      final x = '${v[k] ?? ''}'.trim();
      return x.isEmpty ? ph : x;
    }
    company = pick('company', _phCompany);
    address = pick('address', _phAddress);
    phone = pick('phone', phoneDefault);
    companyOverride = pick('company', '');
    addressOverride = pick('address', '');
    countryOverride = pick('country', '');
    final su = pick('sealUrl', '');
    sealUrl = (su.startsWith('https://') || su.startsWith('http://')) ? su : '';
    final dom = pick('domain', '').replaceFirst(RegExp(r'^https?://'), '').replaceAll(RegExp(r'/+$'), '').toLowerCase();
    siteHost = dom.isEmpty ? website : dom;
    siteUrl = dom.isEmpty ? websiteUrl : 'https://$dom';
    supportEmail = pick('supportEmail', _phEmail);
    _dmcaOverride = pick('dmcaEmail', '');
    jurisdiction = pick('jurisdiction', defaultJurisdiction);
    // A dashboard jurisdiction with no Chinese value is used for both languages.
    jurisdictionZh = pick('jurisdictionZh', pick('jurisdiction', '').isEmpty ? defaultJurisdictionZh : jurisdiction);
    effectiveDate = pick('effectiveDate', defaultEffectiveDate);
    final o = <String, Map<String, String>>{};
    final pages = data?['pages'];
    if (pages is Map) {
      pages.forEach((k, val) {
        if (val is Map) {
          final en = '${val['en'] ?? ''}'.trim();
          final zh = '${val['zh'] ?? ''}'.trim();
          if (en.isNotEmpty || zh.isNotEmpty) o['$k'] = {'en': en, 'zh': zh};
        }
      });
    }
    overrides = o;
  }

  /// Replaces the placeholder tokens used inside the long legal texts.
  static String fill(String t) => t
      .replaceAll('support@herodrama.app', supportEmail)
      .replaceAll(' (placeholder — replace with your monitored support address before publication)', '')
      .replaceAll(' (placeholder — replace before publication)', '')
      .replaceAll('{WEBSITE}', siteHost)
      .replaceAll('{WEBSITE_URL}', siteUrl)
      .replaceAll('{COMPANY}', company)
      .replaceAll('{ADDRESS}', address)
      .replaceAll('{EMAIL}', supportEmail)
      .replaceAll('{DMCA_EMAIL}', dmcaEmail)
      .replaceAll('{JURISDICTION_ZH}', jurisdictionZh)
      .replaceAll('{JURISDICTION}', jurisdiction)
      .replaceAll('{DATE}', effectiveDate);
}
