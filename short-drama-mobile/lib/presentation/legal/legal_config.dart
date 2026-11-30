/// Single place for the facts that legal pages quote. Nothing here is
/// invented: anything the owner has not supplied stays a marked placeholder.
class LegalConfig {
  const LegalConfig._();

  /// Official website, always lowercase.
  static const String website = 'www.herodramaapp.com';
  static const String websiteUrl = 'https://www.herodramaapp.com';

  // Placeholders the owner must fill (see docs/legal-placeholders.md).
  static String company = '[COMPANY NAME]';
  static String address = '[POSTAL ADDRESS]';
  static String supportEmail = '[SUPPORT EMAIL]';
  static String dmcaEmail = '[COPYRIGHT / DMCA EMAIL]';
  static String jurisdiction = '[GOVERNING LAW / JURISDICTION]';
  static String effectiveDate = '[EFFECTIVE DATE]';

  /// Proposed public addresses of the same pages on the website. The pages
  /// must be published there before store submission.
  static const String privacyWebUrl = '$websiteUrl/privacy';
  static const String termsWebUrl = '$websiteUrl/terms';
  static const String deleteWebUrl = '$websiteUrl/delete-account';

  static const String _phCompany = '[COMPANY NAME]';
  static const String _phAddress = '[POSTAL ADDRESS]';
  static const String _phEmail = '[SUPPORT EMAIL]';
  static const String _phDmca = '[COPYRIGHT / DMCA EMAIL]';
  static const String _phLaw = '[GOVERNING LAW / JURISDICTION]';
  static const String _phDate = '[EFFECTIVE DATE]';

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
    supportEmail = pick('supportEmail', _phEmail);
    dmcaEmail = pick('dmcaEmail', _phDmca);
    jurisdiction = pick('jurisdiction', _phLaw);
    effectiveDate = pick('effectiveDate', _phDate);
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
      .replaceAll('{WEBSITE}', website)
      .replaceAll('{WEBSITE_URL}', websiteUrl)
      .replaceAll('{COMPANY}', company)
      .replaceAll('{ADDRESS}', address)
      .replaceAll('{EMAIL}', supportEmail)
      .replaceAll('{DMCA_EMAIL}', dmcaEmail)
      .replaceAll('{JURISDICTION}', jurisdiction)
      .replaceAll('{DATE}', effectiveDate);
}
