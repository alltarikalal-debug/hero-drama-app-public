import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:sizer/sizer.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/hero_config.dart';
import '../../../services/site_links_service.dart';
import '../../../l10n/app_localizations.dart';
import '../../../widgets/top_toast.dart';
import 'settings_menu_card.dart';
import 'settings_opacity_tap.dart';
import 'package:drama_now/theme/typography.dart';

/// D4 hardening (V2 audit): never force-unwrap the localization lookup on
/// the settings path — fall back to English via the generated lookup when
/// the active locale lacks ARB coverage.
AppLocalizations _safeL10n(BuildContext context) =>
    AppLocalizations.of(context) ??
    lookupAppLocalizations(const Locale('en'));


enum _SocialBrand { instagram, facebook, x, tiktok, youtube, telegram }

class SettingsSocialContactCard extends StatelessWidget {
  const SettingsSocialContactCard({
    super.key,
    required this.isDark,
    required this.textColor,
    required this.secondaryTextColor,
  });

  final bool isDark;
  final Color textColor;
  final Color secondaryTextColor;

  /// The endpoint's link when the dashboard has one, the app's own otherwise.
  ///
  /// One card feeds the website and the app; before this the app read only its
  /// own remote-config defaults, so the owner could set a link in the dashboard
  /// and watch the site pick it up while the app kept showing the old page.
  /// The fallback is per link, not per payload: an endpoint that answers null
  /// for instagram means "nothing set in the dashboard", not "drop the page the
  /// app has always shown", and an endpoint that never answers at all leaves
  /// every link exactly as it is today.
  static Map<_SocialBrand, String> linksFor(SiteLinks? remote) {
    String pick(String? fromDashboard, String builtIn) =>
        (fromDashboard != null && fromDashboard.isNotEmpty)
            ? fromDashboard
            : builtIn;
    return <_SocialBrand, String>{
      _SocialBrand.instagram: pick(remote?.instagram, HeroConfig.instagramUrl),
      _SocialBrand.facebook: pick(remote?.facebook, HeroConfig.facebookUrl),
      // X and TikTok have no built-in page: they appear only once the owner
      // puts one in the dashboard.
      _SocialBrand.x: pick(remote?.x, ''),
      _SocialBrand.tiktok: pick(remote?.tiktok, ''),
      _SocialBrand.youtube: pick(remote?.youtube, ''),
      _SocialBrand.telegram: pick(remote?.telegram, ''),
    };
  }

  @override
  Widget build(BuildContext context) {
    // The card repaints when the endpoint answers, and draws the built-in links
    // until then: it is never empty while it has something to show.
    return ListenableBuilder(
      listenable: SiteLinksService.instance,
      builder: (context, _) => _card(context, linksFor(SiteLinksService.instance.links)),
    );
  }

  Widget _card(BuildContext context, Map<_SocialBrand, String> links) {
    // The template's social accounts were removed (they belonged to another brand).
    // The card stays hidden until the owner's own accounts are added.
    if (links.values.every((u) => u.isEmpty)) return const SizedBox.shrink();
    final l10n = _safeL10n(context);

    return SettingsMenuCard(
      isDark: isDark,
      secondaryTextColor: secondaryTextColor,
      header: Row(
        children: [
          Icon(
            Icons.favorite_border_rounded,
            size: 16,
            color: secondaryTextColor,
          ),
          SizedBox(width: 2.w),
          Text(
            l10n.settingsContactUs,
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: textColor.withValues(alpha: 0.85),
            ).copyWith(fontFamilyFallback: AppType.fallback),
          ),
        ],
      ),
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 2.h),
          // Six networks now, and a phone can be 320 wide: a Wrap keeps every
          // icon on the card instead of letting the last one run off it.
          child: Wrap(
            alignment: WrapAlignment.spaceEvenly,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 2.w,
            runSpacing: 1.h,
            children: _SocialBrand.values
                .where((b) => links[b]!.isNotEmpty)
                .map(
                  (brand) => _SocialCircleButton(
                    brand: brand,
                    onTap: () => _openUrl(context, links[brand]!),
                  ),
                )
                .toList(),
          ),
        ),
      ],
    );
  }

  /// Opens the owner's page in the device browser, never in an in-app webview.
  ///
  /// No browser means nothing happens: a toast for a phone with no handler is
  /// noise about a link the viewer cannot open anyway. A URL the launcher
  /// refuses (a malformed dashboard override) still says so, because that one
  /// is our bug and silence would hide it.
  Future<void> _openUrl(BuildContext context, String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    try {
      if (!await canLaunchUrl(uri)) return;
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (context.mounted) {
        showAppToastError(
          context,
          _safeL10n(context).couldNotOpenLink,
        );
      }
    }
  }
}

class _SocialCircleButton extends StatelessWidget {
  const _SocialCircleButton({
    required this.brand,
    required this.onTap,
  });

  final _SocialBrand brand;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final size = 11.w.clamp(40.0, 52.0);

    return SettingsOpacityTap(
      focusDebugLabel: 'settings_social_${brand.name}',
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: _brandBackground(brand),
        ),
        child: Center(
          child: SvgPicture.string(
            '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">'
            '<path fill="#FFFFFF" d="${_brandPath(brand)}"/>'
            '</svg>',
            width: size * 0.46,
            height: size * 0.46,
          ),
        ),
      ),
    );
  }

  Color _brandBackground(_SocialBrand brand) {
    return switch (brand) {
      _SocialBrand.instagram => const Color(0xFFE1306C),
      _SocialBrand.facebook => const Color(0xFF1877F2),
      _SocialBrand.x => const Color(0xFF14171A),
      _SocialBrand.tiktok => const Color(0xFF010101),
      _SocialBrand.youtube => const Color(0xFFFF0000),
      _SocialBrand.telegram => const Color(0xFF26A5E4),
    };
  }

  String _brandPath(_SocialBrand brand) {
    return switch (brand) {
      _SocialBrand.instagram =>
        'M12 2.163c3.204 0 3.584.012 4.85.07 3.252.148 4.771 1.691 4.919 4.919.058 1.265.069 1.645.069 4.849 0 3.205-.012 3.584-.069 4.849-.149 3.225-1.664 4.771-4.919 4.919-1.266.058-1.644.07-4.85.07-3.204 0-3.584-.012-4.849-.07-3.26-.149-4.771-1.699-4.919-4.92-.058-1.265-.07-1.644-.07-4.849 0-3.204.013-3.583.07-4.849.149-3.227 1.664-4.771 4.919-4.919 1.266-.057 1.645-.069 4.849-.069zm0-2.163c-3.259 0-3.667.014-4.947.072-4.358.2-6.78 2.618-6.98 6.98-.059 1.281-.073 1.689-.073 4.948 0 3.259.014 3.668.072 4.948.2 4.358 2.618 6.78 6.98 6.98 1.281.058 1.689.072 4.948.072 3.259 0 3.668-.014 4.948-.072 4.354-.2 6.782-2.618 6.979-6.98.059-1.28.073-1.689.073-4.948 0-3.259-.014-3.667-.072-4.947-.196-4.354-2.617-6.78-6.979-6.98-1.281-.059-1.69-.073-4.949-.073zm0 5.838c-3.403 0-6.162 2.759-6.162 6.162s2.759 6.163 6.162 6.163 6.162-2.759 6.162-6.163c0-3.403-2.759-6.162-6.162-6.162zm0 10.162c-2.209 0-4-1.79-4-4 0-2.209 1.791-4 4-4s4 1.791 4 4c0 2.21-1.791 4-4 4zm6.406-11.845c-.796 0-1.441.645-1.441 1.44s.645 1.44 1.441 1.44c.795 0 1.439-.645 1.439-1.44s-.644-1.44-1.439-1.44z',
      _SocialBrand.facebook =>
        'M24 12.073c0-6.627-5.373-12-12-12s-12 5.373-12 12c0 5.99 4.388 10.954 10.125 11.854v-8.385H7.078v-3.47h3.047V9.43c0-3.007 1.792-4.669 4.533-4.669 1.312 0 2.686.235 2.686.235v2.953H15.83c-1.491 0-1.956.925-1.956 1.874v2.25h3.328l-.532 3.47h-2.796v8.385C19.612 23.027 24 18.062 24 12.073z',
      _SocialBrand.x =>
        'M18.244 2.25h3.308l-7.227 8.26 8.502 11.24H16.17l-5.214-6.817L4.99 21.75H1.68l7.73-8.835L1.254 2.25H8.08l4.713 6.231zm-1.161 17.52h1.833L7.084 4.126H5.117z',
      _SocialBrand.tiktok =>
        'M12.525.02c1.31-.02 2.61-.01 3.91-.02.08 1.53.63 3.09 1.75 4.17 1.12 1.11 2.7 1.62 4.24 1.79v4.03c-1.44-.05-2.89-.35-4.2-.97-.57-.26-1.1-.59-1.62-.93-.01 2.92.01 5.84-.02 8.75-.08 1.4-.54 2.79-1.35 3.94-1.31 1.92-3.58 3.17-5.91 3.21-1.43.08-2.86-.31-4.08-1.03-2.02-1.19-3.44-3.37-3.65-5.71-.02-.5-.03-1-.01-1.49.18-1.9 1.12-3.72 2.58-4.96 1.66-1.44 3.98-2.13 6.15-1.72.02 1.48-.04 2.96-.04 4.44-.99-.32-2.15-.23-3.02.37-.63.41-1.11 1.04-1.36 1.75-.21.51-.15 1.07-.14 1.61.24 1.64 1.82 3.02 3.5 2.87 1.12-.01 2.19-.66 2.77-1.61.19-.33.4-.67.41-1.06.1-1.79.06-3.57.07-5.36.01-4.03-.01-8.05.02-12.07z',
      _SocialBrand.youtube =>
        'M23.498 6.186a3.016 3.016 0 0 0-2.122-2.136C19.505 3.545 12 3.545 12 3.545s-7.505 0-9.377.505A3.017 3.017 0 0 0 .502 6.186C0 8.07 0 12 0 12s0 3.93.502 5.814a3.016 3.016 0 0 0 2.122 2.136c1.871.505 9.376.505 9.376.505s7.505 0 9.377-.505a3.015 3.015 0 0 0 2.122-2.136C24 15.93 24 12 24 12s0-3.93-.502-5.814zM9.545 15.568V8.432L15.818 12l-6.273 3.568z',
      _SocialBrand.telegram =>
        'M11.944 0A12 12 0 0 0 0 12a12 12 0 0 0 12 12 12 12 0 0 0 12-12A12 12 0 0 0 12 0a12 12 0 0 0-.056 0zm4.962 7.224c.1-.002.321.023.465.14a.506.506 0 0 1 .171.325c.016.093.036.306.02.472-.18 1.898-.962 6.502-1.36 8.627-.168.9-.499 1.201-.82 1.23-.696.065-1.225-.46-1.9-.902-1.056-.693-1.653-1.124-2.678-1.8-1.185-.78-.417-1.21.258-1.91.177-.184 3.247-2.977 3.307-3.23.007-.032.014-.15-.056-.212s-.174-.041-.249-.024c-.106.024-1.793 1.14-5.061 3.345-.48.33-.913.49-1.302.48-.428-.008-1.252-.241-1.865-.44-.752-.245-1.349-.374-1.297-.789.027-.216.325-.437.893-.663 3.498-1.524 5.83-2.529 6.998-3.014 3.332-1.386 4.025-1.627 4.476-1.635z',
    };
  }
}
