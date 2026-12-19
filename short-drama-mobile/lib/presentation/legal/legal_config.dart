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
  /// No working support line has been supplied. The company card prints the
  /// row only when the dashboard supplies one, so a placeholder never shows.
  static const String phoneDefault = '';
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
  /// The owner's support address, settled on 17 December 2026. This was
  /// 'www.herodramaapp.com', a host rather than an address, so hasSupportAddress
  /// was false and every page routed contact through the website instead of
  /// printing an email.
  static String supportEmail = 'herodramaofficial@gmail.com';
  /// Copyright notices go to the support address unless the dashboard sets a
  /// separate one. The support email is the only value the owner still supplies.
  static String _dmcaOverride = '';
  static String get dmcaEmail => _dmcaOverride.isEmpty ? supportEmail : _dmcaOverride;

  /// True once the owner has supplied a real address. Until then every page
  /// names the route in words instead of printing a website where it would
  /// otherwise say "email".
  static bool get hasSupportAddress => supportEmail.contains('@');
  /// Reads after a verb: "contact us via {CONTACT}".
  static String get contactRoute =>
      hasSupportAddress ? 'email at $supportEmail' : 'the support form at $siteHost';
  static String get contactRouteZh =>
      hasSupportAddress ? supportEmail : '$siteHost 上的客服表单';
  /// Reads after a label: "Contact: {CONTACT_LABEL}".
  static String get contactLabel =>
      hasSupportAddress ? supportEmail : 'the support form at $siteHost';
  static String get contactLabelZh =>
      hasSupportAddress ? supportEmail : '$siteHost（客服表单）';
  static String jurisdiction = defaultJurisdiction;
  static String jurisdictionZh = defaultJurisdictionZh;
  static String courts = defaultCourts;
  static String courtsZh = defaultCourtsZh;
  static String effectiveDate = defaultEffectiveDate;

  /// Proposed public addresses of the same pages on the website. The pages
  /// must be published there before store submission.
  static const String privacyWebUrl = '$websiteUrl/privacy';
  static const String termsWebUrl = '$websiteUrl/terms';
  static const String deleteWebUrl = '$websiteUrl/delete-account';

  static final String _phCompany = '$companyEn ($companyZh)';
  static final String _phAddress = '$addressEn ($addressZh)';
  static const String _phEmail = 'herodramaofficial@gmail.com';
  /// Governing law and forum are two facts, so a sentence can use each in
  /// the place it belongs: "governed by the laws of X ... the courts of Y".
  static const String defaultJurisdiction = "the People's Republic of China";
  static const String defaultJurisdictionZh = '中华人民共和国';
  static const String defaultCourts = 'Guangzhou';
  static const String defaultCourtsZh = '广州市';

  /// The date the published text takes effect. It is the build date: the
  /// release build passes --dart-define=LEGAL_EFFECTIVE_DATE, and the literal
  /// below is only the fallback for a local build. Nobody has to remember to
  /// edit a date before cutting.
  static const String _buildDate =
      String.fromEnvironment('LEGAL_EFFECTIVE_DATE');
  /// The date the published policy carries, which is the one the store links
  /// to. The app must agree with it: a reviewer compares the two, and two
  /// different effective dates for one policy read as two policies.
  ///
  /// It moved from 2026-12-06, a literal no build ever changed, while the
  /// published pages say 17 December 2026. The dashboard's
  /// `values.effectiveDate` still wins when it is set, so a revision can move
  /// both without a build.
  static const String publishedEffectiveDate = '2026-12-17';

  static const String defaultEffectiveDate =
      _buildDate == '' ? publishedEffectiveDate : _buildDate;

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
    courts = pick('courts', defaultCourts);
    courtsZh = pick('courtsZh', pick('courts', '').isEmpty ? defaultCourtsZh : courts);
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
      .replaceAll('{CONTACT_LABEL_ZH}', contactLabelZh)
      .replaceAll('{CONTACT_LABEL}', contactLabel)
      .replaceAll('{CONTACT_ZH}', contactRouteZh)
      .replaceAll('{CONTACT}', contactRoute)
      .replaceAll('{EMAIL}', contactRoute)
      .replaceAll('{DMCA_EMAIL}', contactRoute)
      .replaceAll('{JURISDICTION_ZH}', jurisdictionZh)
      .replaceAll('{JURISDICTION}', jurisdiction)
      .replaceAll('{COURTS_ZH}', courtsZh)
      .replaceAll('{COURTS}', courts)
      .replaceAll('{DATE}', effectiveDate);
}
