import 'package:flutter/material.dart';

import '../core/app_export.dart';
import '../core/hero_config.dart';
import '../core/net_error.dart';

/// What the viewer sees instead of an empty screen when a request failed.
///
/// Three honest cases (no connection / slow connection / server problem), each
/// with a plain sentence and a Retry. The words come from the dashboard
/// (`hero.network`) with the defaults documented in [HeroConfig].
class NetworkStateView extends StatelessWidget {
  const NetworkStateView({
    super.key,
    required this.error,
    this.onRetry,
    this.compact = false,
  });

  final Object? error;
  final VoidCallback? onRetry;

  /// Inline variant for a section inside a scrolling page (smaller, no icon).
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final kind = classifyNetError(error);
    // One locale for the whole card, named here rather than read from the
    // global inside each getter: a card can only be in one language.
    final lang = Localizations.localeOf(context).languageCode;
    final title = switch (kind) {
      NetErrorKind.offline => HeroConfig.networkOfflineTitle(localeName: lang),
      NetErrorKind.slow => HeroConfig.networkSlowTitle(localeName: lang),
      _ => HeroConfig.networkServerTitle(localeName: lang),
    };
    final body = switch (kind) {
      NetErrorKind.offline => HeroConfig.networkOfflineBody(localeName: lang),
      NetErrorKind.slow => HeroConfig.networkSlowBody(localeName: lang),
      _ => HeroConfig.networkServerBody(localeName: lang),
    };
    final icon = switch (kind) {
      NetErrorKind.offline => Icons.wifi_off_rounded,
      NetErrorKind.slow => Icons.hourglass_bottom_rounded,
      _ => Icons.cloud_off_rounded,
    };

    if (compact) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 18, color: AppTheme.textSecondaryDark),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppTheme.textPrimaryDark,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              body,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.textSecondaryDark,
                fontSize: 12,
              ),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 10),
              _retryButton(context),
            ],
          ],
        ),
      );
    }

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 44, color: AppTheme.textSecondaryDark),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.textPrimaryDark,
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              body,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.textSecondaryDark,
                fontSize: 13,
                height: 1.35,
              ),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 18),
              _retryButton(context),
            ],
          ],
        ),
      ),
    );
  }

  /// One retry control for every no-network state (defect 126). The compact
  /// view used a thin outlined button with red text while the full view used
  /// the filled pill, so the same failure looked like two different products -
  /// a filled red pill on the series page, an outlined one in search. Same
  /// control in both, only the space above it differs.
  Widget _retryButton(BuildContext context) => FilledButton.icon(
        key: const Key('network_retry_button'),
        onPressed: onRetry,
        icon: const Icon(Icons.refresh_rounded, size: 18),
        label: Text(HeroConfig.networkRetryLabel(
            localeName: Localizations.localeOf(context).languageCode)),
      );
}
