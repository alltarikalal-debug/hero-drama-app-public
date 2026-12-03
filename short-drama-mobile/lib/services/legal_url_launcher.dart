import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../presentation/legal/legal_screens.dart';
import '../widgets/top_toast.dart';
import 'firebase/remote_config_service.dart';

/// Opens Terms / Privacy URLs from Firebase Remote Config only.
class LegalUrlLauncher {
  LegalUrlLauncher._();

  static String termsUrl() => RemoteConfigService.instance.termsUrl.trim();

  static String privacyUrl() => RemoteConfigService.instance.privacyUrl.trim();

  /// Terms and Privacy open the in-app legal pages (always available offline,
  /// editable from the dashboard). The website copies live at
  /// www.herodramaapp.com/terms and /privacy.
  static Future<void> openTerms(BuildContext context) async {
    await Navigator.of(context).pushNamed(LegalRoutes.terms);
  }

  static Future<void> openPrivacy(BuildContext context) async {
    await Navigator.of(context).pushNamed(LegalRoutes.privacy);
  }

  static Future<void> launchWithToast(
    BuildContext context,
    String url,
    String failureMessage,
  ) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      if (context.mounted) showTopToastError(context, failureMessage);
      return;
    }
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && context.mounted) {
        showTopToastError(context, failureMessage);
      }
    } catch (_) {
      if (context.mounted) showTopToastError(context, failureMessage);
    }
  }
}
