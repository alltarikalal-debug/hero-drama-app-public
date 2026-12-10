import '../../../l10n/app_localizations.dart';

/// Copy for the reward tasks that arrive from the bundled rewards.json.
///
/// The app is offline-first: there is no server to ask for a localized title,
/// and rewards.json ships an English title per task. So the copy is mapped here
/// by slug and the JSON title is only the fallback for a slug this table does
/// not know yet, which degrades a new server task to English rather than to a
/// blank line. One table, so the next untranslated string is found by reading
/// this file instead of scrolling a Chinese screen looking for English.
String? rewardTaskTitle(AppLocalizations l10n, String slug) => switch (slug) {
      'connect_email' => l10n.rewardTaskConnectEmail,
      'rate_app' => l10n.rewardTaskRateApp,
      'invite_friend' => l10n.rewardTaskInviteFriend,
      'enable_notifications' => l10n.rewardTaskEnableNotifications,
      'series_watch_3' => l10n.rewardTaskWatch3,
      'series_watch_10' => l10n.rewardTaskWatch10,
      'series_watch_25' => l10n.rewardTaskWatch25,
      'series_collect_5' => l10n.rewardTaskCollect5,
      _ => null,
};

String? rewardTaskDescription(AppLocalizations l10n, String slug) => switch (slug) {
      'connect_email' => l10n.rewardTaskConnectEmailSub,
      'rate_app' => l10n.rewardTaskRateAppSub,
      'invite_friend' => l10n.rewardTaskInviteFriendSub,
      'enable_notifications' => l10n.rewardTaskEnableNotificationsSub,
      'series_watch_3' => l10n.rewardTaskWatch3Sub,
      'series_watch_10' => l10n.rewardTaskWatch10Sub,
      'series_watch_25' => l10n.rewardTaskWatch25Sub,
      'series_collect_5' => l10n.rewardTaskCollect5Sub,
      _ => null,
};
