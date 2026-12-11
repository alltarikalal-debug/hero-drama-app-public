/// Legal screens for HERO DRAMA.
///
/// Self-contained: imports Flutter's material library, [legal_texts.dart] and
/// package_info_plus (the About block reads the live package version). The
/// parent app wires [LegalRoutes] into its router; no route registration is
/// performed here.
library;

import '../../core/zt.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/app_version.dart';
import '../character/widgets/character_peek.dart';
import '../../l10n/app_localizations.dart';

import 'legal_config.dart';
import 'legal_extra.dart';
import 'legal_privacy_zh.dart';
import 'legal_subscription_zh.dart';
import 'legal_terms_zh.dart';
import 'legal_texts.dart';
import '../../widgets/app_bar_title.dart';

/// Named routes for the legal section.
class LegalRoutes {
  const LegalRoutes._();

  static const String hub = '/legal';
  static const String privacy = '/legal/privacy';
  static const String terms = '/legal/terms';
  static const String subscription = '/legal/subscription';
  static const String licenses = '/legal/licenses';
  static String page(String slug) => '/legal/$slug';
}

String _lastUpdated(AppLocalizations l10n) =>
    l10n.legalEffectiveDate(LegalConfig.effectiveDate);

/// Hub listing every legal document and the licenses/about screen.
class LegalHubScreen extends StatelessWidget {
  const LegalHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    return Scaffold(
      appBar: AppBar(
            toolbarHeight: appBarTitleHeight(context),leading: const SmartBackButton(), title: appBarTitle(context, Text(l10n.profileLegal))),
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
            child: Text(
              'HERO DRAMA',
              style: theme.textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Text(
              l10n.legalHubSubtitle,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
          const Divider(height: 1),
          _LegalRow(
            icon: Icons.privacy_tip_outlined,
            title: l10n.privacyPolicy,
            subtitle: l10n.legalPrivacySubtitle,
            onTap: () => Navigator.of(context).pushNamed(LegalRoutes.privacy),
          ),
          _LegalRow(
            icon: Icons.description_outlined,
            title: l10n.termsOfService,
            subtitle: l10n.legalTermsSubtitle,
            onTap: () => Navigator.of(context).pushNamed(LegalRoutes.terms),
          ),
          _LegalRow(
            icon: Icons.subscriptions_outlined,
            title: l10n.legalSubscriptionTitle,
            subtitle: l10n.legalSubscriptionSubtitle,
            onTap: () =>
                Navigator.of(context).pushNamed(LegalRoutes.subscription),
          ),
          for (final pg in kExtraLegalPages)
            _LegalRow(
              icon: Icons.article_outlined,
              title: pg.titleEn,
              subtitle: ZT.code == 'zh' ? pg.titleZh : '',
              onTap: () => Navigator.of(context).pushNamed(LegalRoutes.page(pg.slug)),
            ),
          _LegalRow(
            icon: Icons.info_outline,
            title: l10n.legalLicensesTitle,
            subtitle: l10n.legalLicensesSubtitle,
            onTap: () => Navigator.of(context).pushNamed(LegalRoutes.licenses),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              _lastUpdated(l10n),
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}

class _LegalRow extends StatelessWidget {
  const _LegalRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: subtitle.isEmpty ? null : Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}

/// Shared scrollable, selectable full-text document screen. English plus an
/// optional Simplified Chinese version (toggle shown when [zh] exists).
/// Dashboard overrides for [slug] replace the bundled text.
class _LegalDocumentScreen extends StatefulWidget {
  const _LegalDocumentScreen({required this.title, required this.text, this.titleZh, this.zh, this.slug});

  final String title;
  final String text;
  final String? titleZh;
  final String? zh;
  final String? slug;

  @override
  State<_LegalDocumentScreen> createState() => _LegalDocumentScreenState();
}

class _LegalDocumentScreenState extends State<_LegalDocumentScreen> {
  /// The viewer's explicit choice, or null while the screen follows the app
  /// locale. A Chinese build opens the Chinese document without anyone having
  /// to find the toggle, and a viewer who taps the toggle keeps their choice
  /// for as long as the screen lives, across rebuilds.
  bool? _zhOverride;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bodyStyle = (theme.textTheme.bodyMedium ?? const TextStyle())
        .copyWith(height: 1.6, fontSize: 15);
    final o = widget.slug == null ? null : LegalConfig.overrides[widget.slug!];
    final en = (o != null && o['en']!.isNotEmpty) ? o['en']! : widget.text;
    final zhText = (o != null && o['zh']!.isNotEmpty) ? o['zh']! : widget.zh;
    final hasZh = zhText != null && zhText.isNotEmpty;
    final zhOn = _zhOverride ??
        (Localizations.localeOf(context).languageCode == 'zh');
    final showZh = zhOn && hasZh;
    return Scaffold(
      appBar: AppBar(
            toolbarHeight: appBarTitleHeight(context),
        leading: const SmartBackButton(),
        title: appBarTitle(context, Text(showZh ? (widget.titleZh ?? widget.title) : widget.title)),
        actions: [
          if (hasZh)
            TextButton(
              key: const Key('legal_lang_toggle'),
              onPressed: () => setState(() => _zhOverride = !zhOn),
              child: Text(zhOn ? 'EN' : '中文'),
            ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // The document's own first line is "Effective date: {DATE}"
              // (legal_texts.dart:17, legal_*_zh.dart:9), so the screen does
              // not print it again above it. One date, in the body, where the
              // document says it belongs.
              const SizedBox(height: 4),
              if (widget.slug == 'privacy') ...[
                CompanyDetailsCard(zh: showZh),
                const SizedBox(height: 16),
              ],
              SelectableText(LegalConfig.fill(showZh ? zhText : en), style: bodyStyle),
            ],
          ),
        ),
      ),
    );
  }
}

/// One of the store-compliance pages from [kExtraLegalPages].
class LegalPageScreen extends StatelessWidget {
  const LegalPageScreen({super.key, required this.slug});
  final String slug;

  @override
  Widget build(BuildContext context) {
    final pg = legalPageFor(slug)!;
    return _LegalDocumentScreen(title: pg.titleEn, titleZh: pg.titleZh, text: pg.en, zh: pg.zh, slug: slug);
  }
}

/// Full Privacy Policy screen.
class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return _LegalDocumentScreen(
      title: (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).privacyPolicy,
      slug: 'privacy',
      text: privacyPolicy,
      zh: privacyPolicyZh,
    );
  }
}

/// Full Terms of Service screen.
class TermsOfServiceScreen extends StatelessWidget {
  const TermsOfServiceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return _LegalDocumentScreen(
      title: (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).termsOfService,
      slug: 'terms',
      text: termsOfService,
      zh: termsOfServiceZh,
    );
  }
}

/// Full Subscription & Purchases terms screen.
class SubscriptionTermsScreen extends StatelessWidget {
  const SubscriptionTermsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return _LegalDocumentScreen(
      title: (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).legalSubscriptionTitle,
      slug: 'subscription',
      text: subscriptionTerms,
      zh: subscriptionTermsZh,
    );
  }
}

/// Open source licenses + About screen.
///
/// [version] is displayed in the About block; the parent app may pass the
/// live package version. Defaults to the current release version.
class LicensesScreen extends StatefulWidget {
  const LicensesScreen({super.key, this.version, this.commit});

  /// Override for tests and callers that already know the version. When null
  /// the screen reads the live package version, so the About block can never
  /// drift from the build the viewer is running.
  final String? version;

  /// The commit this build was made from. Defaults to the value the workflow
  /// stamped at compile time, so the screen reports the binary it is running
  /// in rather than anything fetched or passed from outside.
  final String? commit;

  @override
  State<LicensesScreen> createState() => _LicensesScreenState();
}

class _LicensesScreenState extends State<LicensesScreen> {
  String? _live;

  @override
  void initState() {
    super.initState();
    if (widget.version == null) {
      PackageInfo.fromPlatform().then((info) {
        if (!mounted) return;
        final v = info.version.isEmpty
            ? null
            : '${info.version}+${info.buildNumber}';
        if (v != null) setState(() => _live = v);
      }).catchError((Object _) {
        // No package metadata (tests, stripped builds): fall back below.
        return null;
      });
    }
  }

  String get _version => widget.version ?? _live ?? kAppVersionFallback;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final version = _version;
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    return Scaffold(
      appBar: AppBar(
            toolbarHeight: appBarTitleHeight(context),leading: const SmartBackButton(), title: appBarTitle(context, Text(l10n.legalLicensesTitle))),
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
            child: Text(
              'HERO DRAMA',
              style: theme.textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Text(
              l10n.splashTagline,
              style: theme.textTheme.titleMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.legalVersionLabel(version),
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
                // The commit, baked in at compile time. This is what makes the
                // installed file traceable to a head without trusting a file
                // beside the artefact: open About and read it.
                if ((widget.commit ?? kBuildCommit).isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      l10n.legalCommitLabel(widget.commit ?? kBuildCommit),
                      key: const Key('about_build_commit'),
                      style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.code_outlined),
            title: Text(l10n.legalOpenSourceLicenses),
            subtitle: Text(l10n.legalOpenSourceLicensesSubtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => showLicensePage(
              context: context,
              applicationName: 'HERO DRAMA',
              applicationVersion: version,
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              _lastUpdated(l10n),
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}

/// Company details + official seal shown at the top of the Privacy Policy,
/// in English or Simplified Chinese.
class CompanyDetailsCard extends StatelessWidget {
  const CompanyDetailsCard({super.key, required this.zh});
  final bool zh;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = (theme.textTheme.labelMedium ?? const TextStyle())
        .copyWith(color: theme.colorScheme.onSurfaceVariant);
    final value = (theme.textTheme.bodyMedium ?? const TextStyle())
        .copyWith(height: 1.45, fontWeight: FontWeight.w600);
    Widget row(String l, String v) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Text(l, style: label), const SizedBox(height: 2), SelectableText(v, style: value)],
          ),
        );
    return Container(
      key: const Key('legal_company_card'),
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFD4AF37).withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(zh ? '公司信息' : 'Company information',
              style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          Center(
            child: LegalConfig.sealUrl.isNotEmpty
                ? Image.network(LegalConfig.sealUrl,
                    width: 200,
                    semanticLabel: zh ? '公司公章' : 'Company seal',
                    errorBuilder: (_, __, ___) => Image.asset('assets/images/company_seal.webp', width: 200))
                : Image.asset('assets/images/company_seal.webp',
                    width: 200, semanticLabel: zh ? '公司公章' : 'Company seal'),
          ),
          const SizedBox(height: 12),
          row(zh ? '公司名称' : 'Company',
              LegalConfig.companyOverride.isNotEmpty ? LegalConfig.companyOverride : (zh ? LegalConfig.companyZh : '${LegalConfig.companyEn}\n${LegalConfig.companyZh}')),
          row(zh ? '地址' : 'Address',
              LegalConfig.addressOverride.isNotEmpty ? LegalConfig.addressOverride : (zh ? LegalConfig.addressZh : '${LegalConfig.addressEn}\n${LegalConfig.addressZh}')),
          // No working support line has been supplied, so the row is absent
          // rather than printing a number nobody answers.
          if (LegalConfig.phone.trim().isNotEmpty)
            row(zh ? '电话' : 'Phone', LegalConfig.phone),
          row(zh ? '国家' : 'Country', LegalConfig.countryOverride.isNotEmpty ? LegalConfig.countryOverride : (zh ? LegalConfig.countryZh : LegalConfig.countryEn)),
        ],
      ),
    );
  }
}
