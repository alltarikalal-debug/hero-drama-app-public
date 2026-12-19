// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'HERO DRAMA';

  @override
  String arenaBestRung(int rung) {
    return 'Best rung so far: $rung';
  }

  @override
  String get arenaClosed => 'Arena closed';

  @override
  String arenaCoinsLine(int perEpisode, int perMinute) {
    return 'Coins: $perEpisode an episode · $perMinute a minute';
  }

  @override
  String arenaDailyCapLine(int cap) {
    return 'Daily coin cap $cap, resets each day';
  }

  @override
  String arenaEpisodesPerRound(int n) {
    return '$n episodes a round';
  }

  @override
  String arenaEpsBehind(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n eps',
      one: '1 ep',
    );
    return '$_temp0';
  }

  @override
  String arenaGroupProgress(int done, int goal) {
    return '$done/$goal episodes';
  }

  @override
  String get arenaHouseCastNote =>
      'House members are the app cast, not strangers';

  @override
  String get arenaLobbyTitle => 'Arena lobby';

  @override
  String get arenaModeChallenge => 'Challenge';

  @override
  String get arenaModeGroups => 'Groups';

  @override
  String get arenaModeLadder => 'Ladder';

  @override
  String get arenaNoRoundsLeft => 'No rounds left';

  @override
  String get arenaOpponentsToday => 'Opponents today';

  @override
  String arenaPeak(String start, String end, String multiplier) {
    return 'Peak $start-$end · ×$multiplier';
  }

  @override
  String arenaPeakNow(String start, String end, String multiplier) {
    return 'Peak now $start-$end · ×$multiplier';
  }

  @override
  String get arenaPickModeAndOpponent => 'Pick a mode and an opponent';

  @override
  String arenaPower(int power) {
    return 'Power $power';
  }

  @override
  String arenaRival(int n) {
    return 'Rival $n';
  }

  @override
  String arenaRoundsLeft(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n rounds left',
      one: '1 round left',
    );
    return '$_temp0';
  }

  @override
  String get arenaRoundsToday => 'Rounds today';

  @override
  String arenaRung(int rung) {
    return 'Rung $rung';
  }

  @override
  String arenaRungPromoted(int rung) {
    return 'Rung $rung · promoted';
  }

  @override
  String arenaRungTier(int rung, String tier) {
    return 'Rung $rung · $tier';
  }

  @override
  String arenaRungTop(int rung) {
    return 'Rung $rung · top';
  }

  @override
  String arenaSeasonPointsLine(int win, int draw, int loss) {
    return 'Season points: $win a win · $draw a draw · $loss a loss';
  }

  @override
  String arenaSeasonPointsShort(int pts) {
    return '$pts pts';
  }

  @override
  String get arenaSimulatedRivals => 'Simulated rivals';

  @override
  String arenaStartRoundVs(String name) {
    return 'Start round · vs $name';
  }

  @override
  String arenaToNextRung(int episodes, int rung, int days) {
    return '$episodes episodes to rung $rung · season ends in $days days';
  }

  @override
  String arenaTopRungSeasonEnd(int days) {
    return 'Top rung · season ends in $days days';
  }

  @override
  String arenaYouWatchedThisWeek(int n) {
    return 'You watched $n episodes this week';
  }

  @override
  String arenaYouWith(String name) {
    return 'You · $name';
  }

  @override
  String charRecommendByName(String name) {
    return '$name recommends';
  }

  @override
  String get charRecommendPicksForYou => 'Picks for you';

  @override
  String get charRecommendTakeALook => 'Take a look';

  @override
  String get dailyHubDraw => 'Draw today\'s fortune';

  @override
  String get dailyHubFeaturedToday => 'Featured today';

  @override
  String get dailyHubFortune => 'Daily fortune';

  @override
  String get dailyHubPickForMe => 'Pick for me';

  @override
  String get dailyHubQuiz => 'Which world suits you? (5 questions)';

  @override
  String dailyHubTodaysPick(String title) {
    return 'Today\'s pick  $title  >';
  }

  @override
  String get dailyHubWeeklyQuest => 'Weekly quest';

  @override
  String get dailyRewardClaimedToday => 'Claimed today';

  @override
  String dailyRewardToday(int coins) {
    return '+$coins today';
  }

  @override
  String playerChestToast(String label, int coins) {
    return 'Chest  $label  +$coins';
  }

  @override
  String get seriesTrailer => 'Trailer';

  @override
  String seriesTrialSet(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Trial set: $count bundled episodes, plays offline',
      one: 'Trial set: 1 bundled episode, plays offline',
    );
    return '$_temp0';
  }

  @override
  String get settings => 'Settings';

  @override
  String get language => 'Language';

  @override
  String get selectLanguage => 'Select Language';

  @override
  String languageChanged(String languageName) {
    return 'Language changed to $languageName';
  }

  @override
  String failedToChangeLanguage(String error) {
    return 'Failed to change language: $error';
  }

  @override
  String get darkMode => 'Dark mode';

  @override
  String get lightMode => 'Light mode';

  @override
  String get rewardClaimed => 'Claimed';

  @override
  String get rewardClaim => 'Claim';

  @override
  String get rewardShare => 'Share';

  @override
  String get settingsProfileUpgradeSubtitle => 'Unlimited episodes, ad-free';

  @override
  String get settingsProfileProSubtitle =>
      'Unlimited episodes & ad-free unlocked';

  @override
  String get settingsProfileUpgrade => 'Upgrade';

  @override
  String get settingsPromoBannerTitle => 'Go VIP';

  @override
  String get settingsProBannerTitle => 'VIP Member';

  @override
  String get settingsContactUs => 'Contact us';

  @override
  String get settingsProfileSignIn => 'Sign in';

  @override
  String get reminder => 'Reminder';

  @override
  String get notifications => 'Notifications';

  @override
  String get notificationsEnabled => 'Notifications enabled';

  @override
  String get notificationsDisabledShort => 'Disabled';

  @override
  String get notificationSettingsDescription =>
      'Manage your push notification preferences';

  @override
  String get pushNotifications => 'Push Notifications';

  @override
  String get rateUs => 'Rate Us';

  @override
  String get support => 'Support';

  @override
  String get restorePurchase => 'Restore Purchase';

  @override
  String get tasteQuizTapAnswer => 'Tap an answer to continue';

  @override
  String get tasteQuizTitle => 'Taste quiz';

  @override
  String get tasteQuizYourWorld => 'Your world';

  @override
  String get termsOfUse => 'Terms of Use';

  @override
  String get privacyPolicy => 'Privacy Policy';

  @override
  String get ready => 'Ready!';

  @override
  String get retry => 'Retry';

  @override
  String get continueButton => 'Continue';

  @override
  String minutesAgo(int minutes) {
    return '${minutes}m ago';
  }

  @override
  String hoursAgo(int hours) {
    return '${hours}h ago';
  }

  @override
  String daysAgo(int days) {
    return '${days}d ago';
  }

  @override
  String get signInSignUp => 'Sign In / Sign Up';

  @override
  String get continueWithGoogle => 'Continue with Google';

  @override
  String get continueWithApple => 'Continue with Apple';

  @override
  String get continueWithEmail => 'Continue with Email';

  @override
  String get saveYourEditsAndSyncAcrossDevices =>
      'Save your edits and sync across devices';

  @override
  String get trailerUnavailable => 'This trailer will not play right now';

  @override
  String get userIdCopiedToClipboard => 'User ID copied to clipboard';

  @override
  String get deleteAccount => 'Delete Account';

  @override
  String get deleteAccountFailed =>
      'Could not submit account deletion. Please try again.';

  @override
  String get successfullySignedInWithGoogle =>
      'Successfully signed in with Google';

  @override
  String get googleSignInCancelledOrFailed =>
      'Google sign-in was cancelled or failed';

  @override
  String get appleSignInOnlyAvailableOnIOS =>
      'Apple Sign-In is only available on iOS and macOS';

  @override
  String get successfullySignedInWithApple =>
      'Successfully signed in with Apple';

  @override
  String get appleSignInCancelledOrFailed =>
      'Apple sign-in was cancelled or failed';

  @override
  String get emailAuthentication => 'Email Authentication';

  @override
  String get signInOrCreateNewAccount => 'Sign in or create a new account';

  @override
  String get signIn => 'Sign In';

  @override
  String get register => 'Register';

  @override
  String get email => 'Email';

  @override
  String get enterYourEmail => 'Enter your email';

  @override
  String get pleaseEnterYourEmail => 'Please enter your email';

  @override
  String get pleaseEnterValidEmail => 'Please enter a valid email';

  @override
  String get password => 'Password';

  @override
  String get enterYourPassword => 'Enter your password';

  @override
  String get pleaseEnterYourPassword => 'Please enter your password';

  @override
  String get passwordMustBeAtLeast6Characters =>
      'Password must be at least 6 characters';

  @override
  String get confirmPassword => 'Confirm Password';

  @override
  String get createAPassword => 'Create a password';

  @override
  String get reEnterYourPassword => 'Re-enter your password';

  @override
  String get pleaseEnterAPassword => 'Please enter a password';

  @override
  String get passwordsDoNotMatch => 'Passwords do not match';

  @override
  String get forgotPassword => 'Forgot Password?';

  @override
  String get successfullySignedIn => 'Successfully signed in';

  @override
  String get signInFailed =>
      'Sign in failed. Please check your email and password.';

  @override
  String error(String error) {
    return 'Error: $error';
  }

  @override
  String get registrationFailed => 'Registration failed. Please try again.';

  @override
  String get pleaseEnterValidEmailAddress =>
      'Please enter a valid email address';

  @override
  String get passwordResetEmailSent =>
      'Password reset email sent! Please check your inbox.';

  @override
  String get failedToSendPasswordResetEmail =>
      'Failed to send password reset email. Please try again.';

  @override
  String get getStarted => 'Get Started';

  @override
  String get byContinuingYouAcceptOur => 'By continuing, you accept our ';

  @override
  String get termsOfService => 'Terms of Service';

  @override
  String get andAcknowledgeReceiptOfOur => ' and acknowledge\nreceipt of our ';

  @override
  String get customizeYourExperience => 'Customize your experience';

  @override
  String get privacyConsentDescription =>
      'We use tracking technologies that either are essential for the app to function correctly or are used to produce aggregated statistics. With your consent, we and our third-party partners will also use tracking technologies to improve the in-app experience, and to provide you with personalized services and targeted advertising. To give your consent, tap Accept All and Continue.';

  @override
  String get privacyConsentAlternative =>
      'Alternatively, you can customize your privacy settings by tapping Customize Preferences, or by going to Privacy Settings at any time. If you don\'t want us to use non-technical tracking technologies, tap Refuse.';

  @override
  String get forMoreInformationAboutHowWeProcess =>
      'For more information about how we process your personal data through tracking technologies, take a look at our ';

  @override
  String get acceptAllAndContinue => 'Accept All and Continue';

  @override
  String get refuse => 'Refuse';

  @override
  String get customizePreferences => 'Customize Preferences';

  @override
  String get userNotAuthenticated => 'User not authenticated';

  @override
  String get notSignedIn => 'Not signed in';

  @override
  String get user => 'User';

  @override
  String get userId => 'User ID';

  @override
  String get signOut => 'Sign Out';

  @override
  String get pressAgainToExit => 'Press back again to exit';

  @override
  String get newReleases => 'New Episodes';

  @override
  String paywallHeadline(String appName) {
    return 'Watch without limits with $appName';
  }

  @override
  String get paywallSocialProof => 'Over 80% of viewers choose this plan';

  @override
  String get paywallContinue => 'Continue';

  @override
  String get paywallPerWeekLabel => 'per week';

  @override
  String get paywallWhatAreSongs => 'Help?';

  @override
  String get paywallHelpTitle => 'What\'s in VIP';

  @override
  String get paywallHelpGotIt => 'Got it';

  @override
  String get paywallPlanYearly => 'Yearly';

  @override
  String get paywallPlanMonthly => 'Monthly';

  @override
  String get paywallPlanWeekly => 'Weekly';

  @override
  String paywallBillingJustYear(String price) {
    return 'just $price/year';
  }

  @override
  String paywallBillingJustMonth(String price) {
    return 'just $price/month';
  }

  @override
  String paywallSavePercent(int percent) {
    return 'Save $percent%';
  }

  @override
  String get paywallCancelAnytime => 'Cancel Anytime, Auto Renewable';

  @override
  String get paywallTerms => 'Terms of Use';

  @override
  String get paywallPrivacy => 'Privacy Policy';

  @override
  String get paywallRestore => 'Restore Purchase';

  @override
  String get paywallGotIt => 'OK';

  @override
  String get paywallNoPackages => 'No subscription packages available.';

  @override
  String get paywallPurchaseFailed => 'Purchase failed';

  @override
  String get paywallRestoreSuccess => 'Purchases restored. VIP is active.';

  @override
  String get paywallRestoreNone => 'No active subscription found to restore.';

  @override
  String get paywallRestoreFailed => 'Restore failed';

  @override
  String get paywallClose => 'Close';

  @override
  String get paywallRetry => 'Retry';

  @override
  String get cancel => 'Cancel';

  @override
  String get settingsFaqDialogTitle => 'Frequently asked questions';

  @override
  String get playerTutorialRow => 'Player tutorial';

  @override
  String get playerTutorialReplayHint =>
      'The gesture tutorial will play next time you open the player.';

  @override
  String get playerTutorialTitle => 'Player gestures';

  @override
  String get playerTutorialIntro => 'A few tips to make watching easier:';

  @override
  String get playerTutorialSwipeTitle => 'Swipe up or down';

  @override
  String get playerTutorialSwipeBody => 'Go to the previous or next episode';

  @override
  String get playerTutorialDoubleTapTitle => 'Double-tap the sides';

  @override
  String get playerTutorialDoubleTapBody => 'Skip forward or back 10 seconds';

  @override
  String get playerTutorialLongPressTitle => 'Press and hold';

  @override
  String get playerTutorialLongPressBody => 'Plays at 2x while held';

  @override
  String get playerTutorialEdgeTitle => 'Drag an edge';

  @override
  String get playerTutorialEdgeBody =>
      'Left edge: brightness. Right edge: volume.';

  @override
  String get playerTutorialGotIt => 'Got it';

  @override
  String get settingsFaqQ1 => 'What\'s included in the Free plan?';

  @override
  String get settingsFaqA1 =>
      'The Free plan lets you browse short dramas, save favorites, and unlock episodes with coins. Upgrade to VIP for unlimited episodes and ad-free watching.';

  @override
  String get settingsFaqQ2 => 'What does VIP include?';

  @override
  String get settingsFaqA2 =>
      'VIP unlocks unlimited episodes and removes ads from playback.';

  @override
  String get settingsFaqQ3 => 'Can I download episodes to watch offline?';

  @override
  String get settingsFaqA3 =>
      'No. Episodes are streamed and cannot be downloaded.';

  @override
  String get settingsFaqQ4 => 'Can I watch dramas from anywhere?';

  @override
  String get settingsFaqA4 =>
      'Yes. Browse short dramas by genre and language, save your favorites, and jump back in anytime.';

  @override
  String get settingsFaqQ6 => 'Can I cancel anytime?';

  @override
  String get settingsFaqA6 =>
      'Yes. You can cancel your subscription whenever you want. You\'ll keep VIP access until the end of your current billing period.';

  @override
  String get settingsFaqQ7 => 'Do you offer refunds?';

  @override
  String get settingsFaqA7 =>
      'If you run into an issue, contact us and we\'ll help. Refund eligibility can vary depending on usage and billing; we\'ll review requests case-by-case.';

  @override
  String get settingsFaqQ8 => 'Can I switch plans later?';

  @override
  String get settingsFaqA8 =>
      'Yes. You can upgrade or downgrade at any time. Changes take effect immediately or at the next billing cycle depending on the plan change.';

  @override
  String get settingsFaqQ9 => 'How does VIP work?';

  @override
  String get settingsFaqA9 =>
      'VIP unlocks every episode and removes ads while your subscription is active. New episodes appear in your library, and you can resume exactly where you left off.';

  @override
  String get settingsFaqQ10 => 'How do My List and watch history work?';

  @override
  String get settingsFaqA10 =>
      'Save series to your list, keep your favorites close, and keep your viewing history synced across sessions so you can continue where you stopped.';

  @override
  String get settingsFaqQ11 => 'Do I need VIP to watch?';

  @override
  String get settingsFaqA11 =>
      'No. You can unlock single episodes with coins, or get VIP for unlimited episodes and ad-free watching.';

  @override
  String get splashTagline => 'Microdrama';

  @override
  String get splashInitErrorTitle => 'The app didn\'t start';

  @override
  String splashInitErrorMessage(String support) {
    return 'Something went wrong while starting HERO DRAMA. Try again. If it keeps happening, email $support and we will help you.';
  }

  @override
  String get splashInitErrorRetry => 'Try again';

  @override
  String get splashInitErrorEmailUs => 'Email us';

  @override
  String get manageSubscriptions => 'Manage Subscriptions';

  @override
  String get settingsPurchasesRestoredSuccess =>
      'Purchases restored successfully';

  @override
  String settingsRestorePurchasesError(String error) {
    return 'Error restoring purchases: $error';
  }

  @override
  String get couldNotOpenSubscriptionPage =>
      'Could not open subscription page. Please visit your device\'s app store settings.';

  @override
  String get couldNotOpenLink => 'Could not open link';

  @override
  String get topUpTierSmall => 'Small';

  @override
  String get topUpTierMedium => 'Medium';

  @override
  String get topUpTierLarge => 'Large';

  @override
  String get topUpPurchaseSetupFailed =>
      'Purchase setup failed. Please try again.';

  @override
  String get forceUpdateTitle => 'Update Required';

  @override
  String get forceUpdateMessage =>
      'A new version of the app is available. Please update to continue using the app.';

  @override
  String get optionalUpdateTitle => 'Update Available';

  @override
  String get optionalUpdateMessage =>
      'A new version is available with improvements and bug fixes. Would you like to update?';

  @override
  String get updateNow => 'Update Now';

  @override
  String get maybeLater => 'Maybe Later';

  @override
  String subtitleOnlySaved(String languageName) {
    return '$languageName saved for subtitles and dubbing. The app text stays unchanged.';
  }

  @override
  String languageSheetHint(String languages) {
    return 'The app text is in $languages. Other languages are saved for subtitles and dubbing.';
  }

  @override
  String get gettingStartedHeadline => 'Short dramas,\nwatched your way';

  @override
  String get loginWelcomeBack => 'Welcome back';

  @override
  String get loginCreateAccount => 'Create your account';

  @override
  String get loginNameLabel => 'Name';

  @override
  String get loginNameHint => 'Your name';

  @override
  String get loginEnterEmailPassword => 'Enter your email and password.';

  @override
  String get loginForgotEmailFirst =>
      'Enter your email first, then tap Forgot password.';

  @override
  String get loginHaveAccount => 'Already have an account? Sign in';

  @override
  String get loginNoAccount => 'Don\'t have an account? Create one';

  @override
  String get loginOrDivider => 'or';

  @override
  String get loginContinueAsGuest => 'Continue as Guest';

  @override
  String get loginGuestNote => 'Guest mode keeps progress on this device.';

  @override
  String get loginAgreePrefix => 'I agree to the ';

  @override
  String get loginAgreeMiddle => ' and ';

  @override
  String get loginAgreeSuffix => ' and confirm I am 13 or older.';

  @override
  String get loginSignInFailedGeneric => 'Sign-in failed. Please try again.';

  @override
  String get loginCreateAccountFailed =>
      'Could not create your account. Please try again.';

  @override
  String get splashOnboardingResetToast =>
      'Onboarding reset! Restart the app to see onboarding.';

  @override
  String get offLabel => 'Off';

  @override
  String get onLabel => 'On';

  @override
  String get settingsAbout => 'About';

  @override
  String settingsAboutVersion(String version, String build) {
    return 'Version $version (build $build)\n\nShort dramas, anytime.';
  }

  @override
  String get settingsAppLock => 'App lock';

  @override
  String get settingsAppLockOn => 'App lock is on';

  @override
  String get settingsAppLockSetup => 'Set up app lock';

  @override
  String get settingsAppLockSetupSubtitle => 'Create a PIN to lock the app';

  @override
  String get settingsAppLockTurnOff => 'Turn off app lock';

  @override
  String get settingsAppLockTurnOn => 'Turn on app lock';

  @override
  String get settingsAutoplayNextEpisode => 'Autoplay next episode';

  @override
  String get settingsAutoplaySaveFailed =>
      'Could not save the autoplay setting. Check your connection and try again.';

  @override
  String get settingsRateOpenFailed =>
      'Could not open the store. Check your connection and try again, or search for HERO DRAMA in your app store.';

  @override
  String get settingsCacheClearFailed =>
      'Could not clear the cache. Close the app, open it again and try once more.';

  @override
  String get settingsCacheCleared => 'Cache cleared';

  @override
  String settingsCacheClearedFiles(int count) {
    return 'Cache cleared ($count files)';
  }

  @override
  String get settingsClearCache => 'Clear cache';

  @override
  String get settingsContactSupportFailed =>
      'Support email is not available yet. Please try again later.';

  @override
  String get settingsContentProtection => 'Content protection';

  @override
  String get settingsHapticFeedback => 'Haptic feedback';

  @override
  String get settingsKeepScreenOn => 'Keep screen on while watching';

  @override
  String get settingsPinChange => 'Change PIN';

  @override
  String get settingsPinConfirmSubtitle => 'Enter the same PIN again.';

  @override
  String get settingsPinConfirmTitle => 'Confirm PIN';

  @override
  String get settingsPinCreateSubtitle =>
      'Choose a 4–6 digit PIN. Biometrics can also unlock when your device offers them.';

  @override
  String get settingsPinCreateTitle => 'Create app-lock PIN';

  @override
  String get settingsPinEnterCurrent => 'Enter current PIN';

  @override
  String get settingsPinEnterError => 'Enter 4–6 digits';

  @override
  String get settingsPinEnterToRemove => 'Enter PIN to remove it';

  @override
  String get settingsPinEnterToTurnOff => 'Enter PIN to turn off app lock';

  @override
  String get settingsPinHint => '4–6 digits';

  @override
  String get settingsPinIncorrect => 'Incorrect PIN';

  @override
  String get settingsPinMismatch => 'PINs did not match';

  @override
  String get settingsPinRemove => 'Remove PIN';

  @override
  String get settingsPinSaveFailed => 'Could not save the PIN on this device';

  @override
  String get settingsProtectionLockedNotice =>
      'Screenshots and screen recording are blocked to protect the content.';

  @override
  String get settingsProtectionOffDesc =>
      'Screenshots and recording are allowed';

  @override
  String get settingsProtectionPlayerOnly => 'Player only';

  @override
  String get settingsProtectionPlayerOnlyDesc =>
      'Block screenshots/recording in the video player';

  @override
  String get settingsProtectionWholeApp => 'Whole app';

  @override
  String get settingsProtectionWholeAppDesc =>
      'Block screenshots/recording across the whole app';

  @override
  String get arenaNotOpenMessage => 'The arena is not open right now.';

  @override
  String get backLabel => 'Back';

  @override
  String get a11yClose => 'Close';

  @override
  String get a11yScrapbookPage =>
      'Scrapbook page, tap to place the selected sticker';

  @override
  String a11yAddSticker(int n) {
    return 'Add sticker $n to the page';
  }

  @override
  String a11yPlacedSticker(int n) {
    return 'Sticker $n on the page, drag to move, double tap to remove';
  }

  @override
  String legalCommitLabel(String commit) {
    return 'Build commit $commit';
  }

  @override
  String get a11yIconButton => 'Button';

  @override
  String get arenaTitle => 'Arena';

  @override
  String get arenaTabOverall => 'Overall';

  @override
  String get arenaTabWeekly => 'Weekly';

  @override
  String get arenaTabByCharacter => 'Character';

  @override
  String arenaPointsValue(int points) {
    return '$points pts';
  }

  @override
  String arenaLevelValue(int level) {
    return 'Lv. $level';
  }

  @override
  String arenaBondValue(int bond) {
    return 'Bond $bond';
  }

  @override
  String get arenaRankedByPointsWeek => 'Ranked by points earned this week';

  @override
  String get arenaRankedByLevelBond => 'Ranked by level, then bond';

  @override
  String get arenaViewer => 'Viewer';

  @override
  String get arenaYou => 'You';

  @override
  String get arenaMyRank => 'My Rank';

  @override
  String get arenaStatRank => 'Rank';

  @override
  String get arenaStatLevel => 'Level';

  @override
  String get arenaStatBond => 'Bond';

  @override
  String arenaWatchGainToast(int gain, int views) {
    return '+$gain power · $views views this visit';
  }

  @override
  String get arenaLiveLabel => 'LIVE';

  @override
  String get gameCountingReward => 'Counting your reward…';

  @override
  String gameRewardNotCredited(int score, int ppc, int coins) {
    return '$score points ÷ $ppc = $coins coins (not credited)';
  }

  @override
  String get gameRewardCreditingUnavailable =>
      'Crediting is unavailable right now. Your score is kept on this device.';

  @override
  String gameRewardLimitUsedUp(
      int score, int ppc, int coins, int earned, int cap) {
    return '$score points ÷ $ppc = $coins coins, but today\'s limit is used up ($earned/$cap).';
  }

  @override
  String get gameRewardKeepPlaying =>
      'You can keep playing for fun. The limit resets tomorrow.';

  @override
  String gameRewardMaths(int score, int ppc, int raw) {
    return '$score points ÷ $ppc = $raw coins';
  }

  @override
  String gameRewardMathsLimited(int score, int ppc, int raw, int credited) {
    return '$score points ÷ $ppc = $raw coins (limit reached, $credited credited)';
  }

  @override
  String gameRewardEarned(int coins, int remaining, int cap) {
    return 'Earned: +$coins coins. Left today: $remaining of $cap.';
  }

  @override
  String snakeCoinRateLine(int points, int cap) {
    return '1 coin per $points points · daily limit $cap coins';
  }

  @override
  String snakeScoreLine(int score) {
    return 'Score $score';
  }

  @override
  String get match3HowToPlay => 'Tap two tiles to swap';

  @override
  String get match3Rules =>
      'Tap two tiles to swap · 4 in a row = rocket · corner = bomb · 5 = firecracker · swap a special to fire it';

  @override
  String get thiefOneMin => '1 min';

  @override
  String thiefMinutes(int count) {
    return '$count min';
  }

  @override
  String get thiefComingTitle => 'The Coin Thief is coming';

  @override
  String thiefArrivesIn(String mins) {
    return 'He arrives in $mins. Stay in the app.';
  }

  @override
  String get thiefLearningVisitFree =>
      'Learning visit: nothing is taken this time.';

  @override
  String thiefWatchEpisodesKeepCoins(int needed) {
    return 'Watch $needed episodes to keep your coins.';
  }

  @override
  String get thiefHereTitle => 'The Coin Thief is here';

  @override
  String get thiefWatchOneProtect =>
      'Watch 1 episode today to protect your coin box.';

  @override
  String thiefWatchManyProtect(int needed) {
    return 'Watch $needed episodes today to protect your coin box.';
  }

  @override
  String thiefProgressToday(int progress, int needed, int remaining) {
    return '$progress of $needed today. $remaining more to go.';
  }

  @override
  String thiefStrikesAt(String time, String left) {
    return 'He strikes at $time ($left left).';
  }

  @override
  String get thiefProtectedTitle => 'Coin box protected';

  @override
  String thiefBeatThief(int amount) {
    return 'You beat the thief: +$amount coins.';
  }

  @override
  String get thiefBackTomorrow => 'He is back tomorrow evening.';

  @override
  String get thiefGotAwayTitle => 'The thief got away';

  @override
  String thiefTookCoins(int amount) {
    return 'He took $amount coins.';
  }

  @override
  String thiefWinTomorrowRefund(String day, int amount) {
    return 'Win tomorrow ($day) and get $amount back.';
  }

  @override
  String get thiefFoundNothingTitle => 'The thief found nothing';

  @override
  String get thiefLearningVisitFreePast => 'Learning visit: nothing was taken.';

  @override
  String get thiefNothingToTake => 'Nothing to take today.';

  @override
  String thiefWinMiss(int reward, int percent) {
    return 'Win: +$reward coins. Miss: he takes $percent%.';
  }

  @override
  String thiefWinMissCapped(int reward, int percent, int cap) {
    return 'Win: +$reward coins. Miss: he takes $percent% (max $cap).';
  }

  @override
  String get thiefCoinLog => 'Coin log';

  @override
  String get thiefLogTitle => 'Coin Thief log';

  @override
  String thiefLogWon(int coins, int balance) {
    return '$coins coins protected. Balance $balance.';
  }

  @override
  String thiefLogWonRefund(int coins, int refund, int balance) {
    return '$coins coins protected, $refund won back. Balance $balance.';
  }

  @override
  String thiefLogRobbed(int coins, int balance) {
    return 'The thief took $coins coins. Balance $balance.';
  }

  @override
  String thiefLogSpared(int balance) {
    return 'The thief found nothing to take. Balance $balance.';
  }

  @override
  String get thiefLogEmpty => 'No entries yet.';

  @override
  String get thiefNothingYet => 'Nothing yet.';

  @override
  String get thiefBannerLeadWarning => 'Coin Thief arrives in';

  @override
  String thiefBannerArrives(String mins) {
    return 'The Coin Thief arrives in $mins. Stay in the app.';
  }

  @override
  String thiefBannerActiveLead(Object progress, Object needed) {
    return 'Coin Thief: $progress of $needed today.';
  }

  @override
  String thiefBannerActiveLine(int progress, int needed, String time) {
    return 'Coin Thief: $progress of $needed today. Strikes at $time.';
  }

  @override
  String thiefBannerActive(int progress, int needed, String time, String left) {
    return 'Coin Thief: $progress of $needed today. Strikes at $time ($left).';
  }

  @override
  String watchpartyRoomCodeCopied(String code) {
    return 'Room code $code copied';
  }

  @override
  String get watchpartyInviteCompanion => 'Invite a companion';

  @override
  String get watchpartyLobbyReady =>
      'Lobby is ready on this device. Real-time sync needs the party server, so friends cannot join yet.';

  @override
  String get watchpartyTitle => 'Watch party';

  @override
  String get watchpartyVideoPlaysHere =>
      'Video plays here — nothing is drawn over it';

  @override
  String get watchpartyVideoArea => 'Video area (open sky)';

  @override
  String get watchpartyYou => 'You';

  @override
  String get watchpartyEmptySeat => 'Empty';

  @override
  String get watchpartyPartyStarted => 'Party started';

  @override
  String get watchpartyStartTogether => 'Start watching together';

  @override
  String watchpartyLocalLobbyNote(int taken) {
    return 'Local lobby: the room code and the seats are kept on this device. Real-time sync needs the party server, so friends cannot join from their phones yet. $taken of 4 seats taken.';
  }

  @override
  String get tabDiscover => 'Discover';

  @override
  String get tabShorts => 'Shorts';

  @override
  String get tabRewards => 'Rewards';

  @override
  String get tabMyList => 'My List';

  @override
  String get tabProfile => 'Profile';

  @override
  String get tabGames => 'Games';

  @override
  String get discoverGenreAll => 'All';

  @override
  String discoverBecauseYouWatched(String title) {
    return 'Because you watched $title';
  }

  @override
  String get discoverArenaRank => 'ARENA  ·  see your rank';

  @override
  String get discoverPlayNow => 'Play now';

  @override
  String discoverContinueLabel(String title, int episode) {
    return 'Continue: $title · Ep $episode';
  }

  @override
  String get discoverNothingToPlay =>
      'Nothing to play yet. Pick a drama from Discover.';

  @override
  String get discoverEpisodesLoadFailed =>
      'Could not load episodes. Check your connection.';

  @override
  String get discoverPickedForYou => 'Picked for you';

  @override
  String get discoverFilterPopular => 'Popular';

  @override
  String get discoverFilterNew => 'New';

  @override
  String get discoverFilterRanking => 'Ranking';

  @override
  String get discoverFilterCategories => 'Categories';

  @override
  String get detailLoadFailed => 'Could not load this series';

  @override
  String get detailCompanionMessage =>
      'Pick an episode below. I will watch with you.';

  @override
  String detailContinueEpisode(int episode) {
    return 'Continue  ·  EP $episode';
  }

  @override
  String detailPlayEpisodes(int count) {
    return 'Play  ·  $count EP';
  }

  @override
  String get detailMyListUpdateFailed => 'Could not update My List';

  @override
  String get detailAddedToMyList => 'Added to My List';

  @override
  String get detailRemovedFromMyList => 'Removed from My List';

  @override
  String get detailLike => 'Like';

  @override
  String get detailFollow => 'Follow';

  @override
  String get detailFollowing => 'Following';

  @override
  String get detailFollowUpdateFailed => 'Could not update follow';

  @override
  String get detailFollowingSeries => 'Following this series';

  @override
  String get detailUnfollowed => 'Unfollowed';

  @override
  String get detailLikeUpdateFailed => 'Could not update like';

  @override
  String get detailShareFailed => 'Could not open share';

  @override
  String detailShareText(String title) {
    return 'Watch \"$title\" on HERO DRAMA';
  }

  @override
  String get detailShowLess => 'Show less';

  @override
  String get detailShowMore => 'Show more';

  @override
  String get detailEpisodes => 'Episodes';

  @override
  String detailSeasonsEpisodes(int seasons, int episodes) {
    return '$seasons seasons · $episodes episodes';
  }

  @override
  String detailEpisodesCount(int count) {
    return '$count episodes';
  }

  @override
  String get detailMoreLikeThis => 'More Like This';

  @override
  String get detailCast => 'Cast';

  @override
  String get searchBrowseGenres => 'Browse genres';

  @override
  String get searchTryTitle => 'Try a title';

  @override
  String get searchHint => 'Search dramas…';

  @override
  String get searchSurpriseMe => 'Surprise me';

  @override
  String get searchRecent => 'Recent searches';

  @override
  String get searchClear => 'Clear';

  @override
  String get searchFindNextBinge => 'Find your next binge';

  @override
  String searchNoResults(String query) {
    return 'No results for \"$query\"';
  }

  @override
  String get shortsLoading => 'Loading shorts…';

  @override
  String get shortsUnavailable => 'Shorts are unavailable right now';

  @override
  String get shortsTrialBody =>
      'Trial mode: the short feed is not loaded. This build carries the trial set only - four series, ten local episodes.';

  @override
  String get shortsVipEpisode => 'VIP episode';

  @override
  String get shortsLockedEpisode => 'Locked episode';

  @override
  String shortsEpisodeSeries(int episode, String title) {
    return 'EP $episode · $title';
  }

  @override
  String shortsUnlockFor(int coins) {
    return 'Unlock for $coins coins';
  }

  @override
  String get shortsWatchFullEpisode => 'Watch full episode';

  @override
  String shortsEpisodeNumber(int episode) {
    return 'Episode $episode';
  }

  @override
  String shortsCaptionEpisode(String caption, int episode) {
    return '$caption · Episode $episode';
  }

  @override
  String dailyQuestFinish(String genre, int progress) {
    return 'Finish 3 series in \"$genre\" this week  ($progress/3)';
  }

  @override
  String get dailyQuestXpBonus => '  +60 XP';

  @override
  String dailyPeakHour(int start, int end) {
    return 'Peak hour today: $start:00 to $end:00, watch points x2';
  }

  @override
  String get myListRecentlyWatched => 'Recently Watched';

  @override
  String get myListCollection => 'My Collection';

  @override
  String get myListNothingWatched => 'Nothing watched yet';

  @override
  String get myListBrowseDramas => 'Browse dramas';

  @override
  String get myListStartDramaHint => 'Start a drama to see it here';

  @override
  String get myListCollectionEmpty => 'Your collection is empty';

  @override
  String get myListSaveHint => 'Tap \"My List\" on any drama to save it';

  @override
  String get categoryNoDramas => 'No dramas here yet';

  @override
  String chestCoins(int coins) {
    return '+$coins coins';
  }

  @override
  String chestWatchEpisodes(int count) {
    return 'Watch $count episodes';
  }

  @override
  String get coinYourCoins => 'Your coins';

  @override
  String levelNumber(int n) {
    return 'Level $n';
  }

  @override
  String snakeFestiveLevel(String level) {
    return 'FESTIVE · Lv $level';
  }

  @override
  String get checkinTitle => 'Daily check-in';

  @override
  String checkinBonusCoins(int coins) {
    return '+$coins Bonus Coins';
  }

  @override
  String checkinDay(int day) {
    return 'Day $day';
  }

  @override
  String episodeCoinsToUnlock(String duration, int coins) {
    return '$duration · $coins coins to unlock';
  }

  @override
  String get featuredWatchNow => 'Watch Now';

  @override
  String seriesViewsCount(String label) {
    return '$label views';
  }

  @override
  String posterEpisodeCount(int count) {
    return '$count EP';
  }

  @override
  String get promoAdLabel => 'Ad';

  @override
  String get rewardTaskDone => 'Done';

  @override
  String get premiumMember => 'Premium Member';

  @override
  String get premiumUnlockFull => 'Unlock the full drama experience';

  @override
  String premiumPerYear(String price) {
    return '$price/year';
  }

  @override
  String get feedbackRatingSaveFailed =>
      'Could not save your rating. Please sign in and try again.';

  @override
  String get feedbackRateThisSeries => 'Rate this series';

  @override
  String feedbackRatingSummary(String rating, int count) {
    return 'Rating $rating ($count)';
  }

  @override
  String get feedbackComments => 'Comments';

  @override
  String get feedbackCommentsLoadFailed => 'Could not load comments';

  @override
  String get feedbackCommentPostFailed =>
      'Could not post your comment. Please sign in and try again.';

  @override
  String get feedbackNoComments => 'No comments yet. Be the first.';

  @override
  String get feedbackViewer => 'Viewer';

  @override
  String get feedbackWriteComment => 'Write a comment';

  @override
  String get sponsorSponsoredBy => 'Sponsored by';

  @override
  String get streakDay => 'day';

  @override
  String get streakDays => 'days';

  @override
  String get streakLevel => 'LEVEL';

  @override
  String streakXpProgress(int xp, int next) {
    return '$xp / $next XP';
  }

  @override
  String streakXpToLevel(int remaining, int level) {
    return '$remaining XP to level $level';
  }

  @override
  String get streakLevelUpReady => 'Level up ready!';

  @override
  String badgesLevel(int level) {
    return 'Level $level';
  }

  @override
  String badgesStats(int episodes, int series, int minutes) {
    return '$episodes episodes · $series series · $minutes min';
  }

  @override
  String badgesMoreToLevel(int count, int level) {
    return '$count more episodes to reach level $level';
  }

  @override
  String badgesLocked(String title) {
    return '$title · Locked';
  }

  @override
  String get badgeFirstEpisode => 'First episode';

  @override
  String get badgeBingeWatcher => 'Binge watcher (10 eps)';

  @override
  String get badgeMarathoner => 'Marathoner (50 eps)';

  @override
  String get badgeCollector => 'Collector (5 in My List)';

  @override
  String get badgeExplorer => 'Explorer (5 series)';

  @override
  String get achievementWarmUp => 'Warm-up: 10 min watched';

  @override
  String get achievementHooked => 'Hooked: 1 hour watched';

  @override
  String get achievementNightOwl => 'Night owl: 5 hours watched';

  @override
  String get achievementDramaKing => 'Drama king: 24 hours watched';

  @override
  String get weeklyOfferCoins => 'coins';

  @override
  String weeklyOfferDaysLeft(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days left',
      one: '1 day left',
    );
    return '$_temp0';
  }

  @override
  String weeklyOfferDiscount(int percent) {
    return '$percent% off the normal price';
  }

  @override
  String weeklyOfferNeedMoreCoins(int coins) {
    return 'You need $coins more coins';
  }

  @override
  String get weeklyOfferNotEnoughCoins => 'Not enough coins';

  @override
  String get weeklyOfferPurchaseFailed =>
      'Couldn\'t finish the purchase, try again';

  @override
  String get weeklyOfferTitle => 'This week\'s offer';

  @override
  String get weeklyOfferUnlock => 'Unlock';

  @override
  String get weeklyOfferUnlocked => 'Unlocked';

  @override
  String weeklyOfferUnlockedForCoins(int coins) {
    return 'Unlocked for $coins coins';
  }

  @override
  String get wheelNoSpins => 'No spins available right now';

  @override
  String get wheelSpinning => 'Spinning…';

  @override
  String wheelSpinFree(int count) {
    return 'Spin ($count free)';
  }

  @override
  String wheelSpinCoins(int cost) {
    return 'Spin ($cost coins)';
  }

  @override
  String wheelShortCoins(int count) {
    return 'You need $count more coins for an extra spin';
  }

  @override
  String wheelFreeSpinsDaily(int count) {
    return '$count free spins every day';
  }

  @override
  String bubbleSemanticsLabel(String title) {
    return 'Bubble $title';
  }

  @override
  String bubbleWatchTitle(String title) {
    return 'Watch $title ›';
  }

  @override
  String coinBubbleFinishToCollect(int coins) {
    return 'Finish the episode to collect $coins coins';
  }

  @override
  String coinBubblePill(int coins) {
    return '$coins coins · finish the episode';
  }

  @override
  String coinBubbleSemantics(int coins) {
    return '$coins coin bubble, collect by finishing this episode';
  }

  @override
  String get coinBubbleUnavailable =>
      'Episode unavailable right now, try again';

  @override
  String get danmakuYouPrefix => 'You  ';

  @override
  String get goVip => 'Go VIP';

  @override
  String get imageAdLearnMore => 'Learn more';

  @override
  String imageAdSkipIn(int seconds) {
    return 'Skip in $seconds s';
  }

  @override
  String get musicOff => 'Music off';

  @override
  String get musicOn => 'Music on';

  @override
  String get optionsDescribeSubtitle => 'Describe what you want to do';

  @override
  String get optionsDescriptionHint => 'Enter your description...';

  @override
  String get optionsEnterDescription => 'Please enter a description';

  @override
  String get optionsSelectSubtitle => 'Select the options you want to apply';

  @override
  String get playerActivate => 'Activate';

  @override
  String get playerActivateVipBanner => 'Activate VIP to unlock all episodes';

  @override
  String get playerAudioDubbing => 'Audio & Dubbing';

  @override
  String get playerBackgroundAudio => 'Background audio';

  @override
  String get playerBackgroundAudioSubtitle =>
      'Keep playing when the app is in background';

  @override
  String get playerBingeMode => 'Binge mode';

  @override
  String get playerBingeModeSubtitle => 'Play the next episode immediately';

  @override
  String get playerCaptionSize => 'Caption size';

  @override
  String get playerCaptions => 'Captions';

  @override
  String get playerConnectionBody => 'Check your connection and try again.';

  @override
  String get playerContentHiddenRecording =>
      'Content hidden while screen is being recorded';

  @override
  String get playerCouldNotUnlock => 'Could not unlock episode';

  @override
  String get playerDub => 'Dub';

  @override
  String get playerEarnCoins => 'Earn coins';

  @override
  String get playerEarnMoreCoinsBody =>
      'Earn more coins with daily check-ins, missions and the lucky wheel, then try again.';

  @override
  String get playerEndOfEpisode => 'End of episode';

  @override
  String playerEpisodeNumber(int number) {
    return 'Episode $number';
  }

  @override
  String playerEpisodeTitleLabel(int number, String title) {
    return 'EP $number · $title';
  }

  @override
  String get playerEpisodeUnlocked => 'Episode unlocked';

  @override
  String get playerFreeCoinsAds => 'Free: coins + ads';

  @override
  String playerGoToEpisode(int episode) {
    return 'Go to episode $episode';
  }

  @override
  String playerInsufficientCoinsBody(
      Object shortfall, Object cost, Object balance) {
    return 'You need $shortfall more coins to unlock this episode (cost: $cost · your balance: $balance). Daily check-ins, missions and the lucky wheel all pay out coins.';
  }

  @override
  String get rewardsEarnCoinsLine =>
      'Daily check-ins, missions and the lucky wheel all pay out coins.';

  @override
  String get playerLater => 'Later';

  @override
  String get playerLeaveAnyway => 'Leave anyway';

  @override
  String get playerLoadFailed => 'Couldn\'t load this episode';

  @override
  String playerMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String get playerNext => 'Next';

  @override
  String get playerNoEpisodes => 'No episodes available';

  @override
  String get playerNoSubtitles => 'No subtitles uploaded for this episode yet.';

  @override
  String get playerNotEnoughCoinsTitle => 'Not enough coins';

  @override
  String get playerNotNow => 'Not now';

  @override
  String get playerOriginalQuality => 'Original quality';

  @override
  String get playerOriginal => 'Original';

  @override
  String get playerPerkBonusCoins => 'Bonus coins';

  @override
  String get playerPerkNoAds => 'No ads';

  @override
  String get playerPerkUnlockAll => 'Every episode unlocked';

  @override
  String get playerPipNotSupported => 'PiP not supported here';

  @override
  String get playerPlayNext => 'Play next';

  @override
  String get playerPlaybackSettings => 'Playback settings';

  @override
  String get playerPurchaseInProgressBody =>
      'An unlock is still being processed. Leaving now may lose its result — wait a moment, or leave anyway.';

  @override
  String get playerPurchaseInProgressTitle => 'Purchase in progress';

  @override
  String get playerQuality => 'Quality';

  @override
  String get playerReplay => 'Replay';

  @override
  String get playerRestart => 'Restart';

  @override
  String playerResumeFrom(String time) {
    return 'Resume from $time';
  }

  @override
  String get playerScreenLockedHint =>
      'Screen is locked — long-press the lock icon to unlock';

  @override
  String get playerScreenshotsDisabled =>
      'Screenshots are disabled for protected content';

  @override
  String get playerSeeVip => 'See VIP';

  @override
  String get playerSeriesFinished => 'Series finished';

  @override
  String get playerSignInBody =>
      'You need to sign in before this episode can play.';

  @override
  String get playerSignInToWatch => 'Sign in to watch';

  @override
  String get playerSkipIntro => 'Skip Intro';

  @override
  String get playerSleepEndLabel => 'Sleep: end of episode';

  @override
  String playerSleepRemaining(String time) {
    return 'Sleep: $time';
  }

  @override
  String get playerSleepTimer => 'Sleep timer';

  @override
  String get playerSleepTimerEndToast => 'Sleep timer: end of episode';

  @override
  String get playerSleepTimerPaused => 'Sleep timer: playback paused';

  @override
  String get playerSpeed => 'Speed';

  @override
  String playerSpendCoinsBody(int coins) {
    return 'Spend $coins coins to unlock this episode, or go VIP for unlimited access.';
  }

  @override
  String get playerStay => 'Stay';

  @override
  String get playerSubtitleBackground => 'Subtitle background';

  @override
  String get playerSubtitleBackgroundOff =>
      'Off shows the words over the picture, with a shadow';

  @override
  String get playerSubtitlesRail => 'Subtitles';

  @override
  String playerTotalEpisodes(int total) {
    return 'Total $total Episodes';
  }

  @override
  String playerUnlockForCoins(int coins) {
    return 'Unlock for $coins';
  }

  @override
  String playerUnlockInOrderBody(
      Object current, Object previous, Object previousAgain, Object coins) {
    return 'Episode $current opens after episode $previous. Unlock episode $previousAgain first ($coins coins). VIP unlocks everything at once.';
  }

  @override
  String get playerUnlockInOrderTitle => 'Unlock in order';

  @override
  String get playerUnlockThisEpisode => 'Unlock this episode';

  @override
  String get playerUpNext => 'Up next';

  @override
  String get playerVipSubscribeBody =>
      'Subscribe to VIP to watch this and every episode.';

  @override
  String get playerWatch => 'Watch';

  @override
  String get profileAccountLinked => 'Account linked';

  @override
  String get profileAccountPrivacy => 'Account & privacy';

  @override
  String get profileAppleLinkFailed => 'Apple sign-in cancelled or failed';

  @override
  String get profileAppleOnlyIos => 'Apple sign-in is only available on iOS';

  @override
  String get profileArenaCardOff => 'Arena card on Home: off';

  @override
  String get profileArenaCardOn => 'Arena card on Home: on';

  @override
  String get profileChangeWorld => 'Change world';

  @override
  String get profileCoins => 'Coins';

  @override
  String get profileCollection => 'Collection';

  @override
  String get profileCompanionBannerOff => 'Companion banner: off';

  @override
  String get profileCompanionBannerOn => 'Companion banner: on';

  @override
  String profileCompanionName(String name) {
    return 'Companion: $name';
  }

  @override
  String get profileEditProfile => 'Edit profile';

  @override
  String get profileExitWorldClassic => 'Exit world (Classic)';

  @override
  String get profileFreeMember => 'Free member';

  @override
  String get profileFreeTrial => 'Free trial';

  @override
  String get profileGoogleLinkFailed => 'Google sign-in cancelled or failed';

  @override
  String get profileGuest => 'Guest';

  @override
  String get profileGuestAccount => 'Guest account';

  @override
  String get profileLegal => 'Legal';

  @override
  String get profileLevelProgress => 'Level & progress';

  @override
  String get profileLinkAccount => 'Link account';

  @override
  String get profileLogout => 'Log out';

  @override
  String get profileLogoutBody => 'You will need to sign in again to continue.';

  @override
  String get profileLogoutTitle => 'Log out?';

  @override
  String get profileMember => 'Member';

  @override
  String profileMyCoins(int coins) {
    return 'My coins ($coins)';
  }

  @override
  String get profilePurchaseHistory => 'Purchase history';

  @override
  String get profileRewardsCoins => 'Rewards & coins';

  @override
  String get profileScrapbook => 'Scrapbook';

  @override
  String get profileSound => 'Sound';

  @override
  String get profileSubscription => 'Subscription';

  @override
  String get profileSubscriptionsManaged =>
      'Subscriptions are managed in the App Store / Google Play';

  @override
  String get profileUpgradeSubtitle => 'Unlimited episodes, ad-free';

  @override
  String get profileVipMember => 'VIP MEMBER';

  @override
  String profileVipUntil(String date) {
    return 'VIP until $date';
  }

  @override
  String get rewardsAdUnavailable => 'Ad not available, try again later';

  @override
  String get rewardsAdCreditFailed => 'The coins did not arrive. Try again.';

  @override
  String get rewardsAdFinishToEarn =>
      'Watch the ad to the end to get the coins';

  @override
  String get rewardsAlreadyClaimed => 'Already claimed';

  @override
  String get rewardsAlreadyCompleted => 'Already completed';

  @override
  String get rewardsApply => 'Apply';

  @override
  String rewardsBonusCoins(int coins) {
    return '+$coins bonus coins!';
  }

  @override
  String get rewardsChestNotReady => 'Chest not ready yet';

  @override
  String rewardsClaimCoins(int coins) {
    return 'Claim $coins coins';
  }

  @override
  String rewardsCoinsEarned(int coins) {
    return '+$coins coins!';
  }

  @override
  String get rewardsDailyBonusLimit => 'Daily bonus limit reached';

  @override
  String get rewardsEnterCode => 'Enter code';

  @override
  String rewardsEventBanner(Object name, Object multiplier) {
    return '$name — rewards ×$multiplier!';
  }

  @override
  String get rewardsHaveFriendCode => 'Have a friend\'s code?';

  @override
  String get rewardsInvalidReferral => 'Invalid referral code';

  @override
  String get rewardsInviteFriends => 'Invite Friends';

  @override
  String get rewardsInviteFriendsSubtitle =>
      'Share your code, both of you earn coins';

  @override
  String get rewardsLuckyWheel => 'Lucky Wheel';

  @override
  String get rewardsLuckyWheelSubtitle => 'Spin daily for bonus coins';

  @override
  String rewardsMinWatchedToday(int minutes) {
    return '$minutes min watched today';
  }

  @override
  String get rewardsNoCoinsToClaim => 'No coins to claim yet';

  @override
  String get rewardsNothingToClaim => 'Nothing to claim yet';

  @override
  String rewardsReferralBonus(int coins) {
    return '+$coins referral bonus coins!';
  }

  @override
  String get rewardsReferralAlreadyApplied =>
      'A referral code is already applied to this account.';

  @override
  String get rewardsReferralCopied => 'Referral code copied';

  @override
  String get rewardsReferralWindowClosed =>
      'The 24-hour window to apply a code has closed.';

  @override
  String rewardsReferralWindowOpen(String deadline) {
    return 'Codes can be applied within 24 hours of sign-up — until $deadline.';
  }

  @override
  String get rewardsSeriesRewards => 'Series Rewards';

  @override
  String get rewardsSeriesRewardsSubtitle => 'Keep watching to earn more coins';

  @override
  String get rewardTaskConnectEmail => 'Connect your email';

  @override
  String get rewardTaskConnectEmailSub =>
      'Link an email to secure your account';

  @override
  String get rewardTaskRateApp => 'Rate HERO DRAMA';

  @override
  String get rewardTaskRateAppSub => 'Leave a rating in the store';

  @override
  String get rewardTaskInviteFriend => 'Invite a friend';

  @override
  String get rewardTaskInviteFriendSub => 'Share HERO DRAMA with a friend';

  @override
  String get rewardTaskEnableNotifications => 'Turn on notifications';

  @override
  String get rewardTaskEnableNotificationsSub => 'Never miss a new episode';

  @override
  String get rewardTaskWatch3 => 'Watch 3 dramas';

  @override
  String get rewardTaskWatch3Sub => 'Start 3 different series';

  @override
  String get rewardTaskWatch10 => 'Watch 10 dramas';

  @override
  String get rewardTaskWatch10Sub => 'Start 10 different series';

  @override
  String get rewardTaskWatch25 => 'Watch 25 dramas';

  @override
  String get rewardTaskWatch25Sub => 'Start 25 different series';

  @override
  String get rewardTaskCollect5 => 'Collect 5 dramas';

  @override
  String get rewardTaskCollect5Sub => 'Add 5 series to My List';

  @override
  String get rewardsStarterTasks => 'Starter tasks';

  @override
  String get rewardsStarterTasksSubtitle => 'Complete once for bonus coins';

  @override
  String get rewardsStreakChestMessage =>
      'Keep your streak going to open the chest.';

  @override
  String get rewardsStreakRisk =>
      'Your streak ends today — check in below to keep it alive!';

  @override
  String rewardsTodayProgress(Object claimed, Object cap) {
    return '$claimed/$cap today';
  }

  @override
  String get rewardsTreasureChests => 'Treasure Chests';

  @override
  String get rewardsTreasureChestsSubtitle => 'Watch episodes to unlock chests';

  @override
  String rewardsWatchProgress(Object into, Object block, Object coins) {
    return '$into/$block min toward the next +$coins coins';
  }

  @override
  String get rewardsWatchTime => 'Watch Time Rewards';

  @override
  String get rewardsWatchTimeSubtitle => 'Earn coins just for watching';

  @override
  String rewardsWheelCoins(int coins) {
    return '+$coins coins from the wheel!';
  }

  @override
  String get rewardsYourReferralCode => 'Your referral code';

  @override
  String get tasteQuizChooseWorld => 'Choose this world';

  @override
  String get tasteQuizKeepWorld => 'Keep my current world';

  @override
  String get worldClassic => 'Classic';

  @override
  String get worldCup26Badge => 'Cup \'26';

  @override
  String get worldJustWatch => 'Just watch';

  @override
  String get worldJustWatchShort => 'Just watch.';

  @override
  String get worldPickerOrPick => 'Or pick a companion world';

  @override
  String get worldPureWatching => 'The pure watching experience. Just watch.';

  @override
  String get coinHistoryTitle => 'My coins';

  @override
  String get coinBalanceLabel => 'Coin balance';

  @override
  String get coinHistoryLoadError => 'Could not load your coin history.';

  @override
  String get coinHistoryEmpty =>
      'No transactions yet.\nEarn coins by watching and completing rewards!';

  @override
  String get loadMore => 'Load more';

  @override
  String coinHistoryBalanceLine(String date, int balance) {
    return '$date • Balance: $balance';
  }

  @override
  String coinHistoryBalanceAmountLine(String date, String amount) {
    return '$date • Balance: $amount';
  }

  @override
  String get deleteAccountDialogTitle => 'Delete account?';

  @override
  String get deleteAccountWarningText =>
      'This permanently deletes your account, coins, watch history and subscription data. This cannot be undone.\n\nType DELETE to confirm.';

  @override
  String get deleteAccountTypeDelete => 'Type DELETE';

  @override
  String get deleteAccountPasswordLabel => 'Password (email accounts)';

  @override
  String get deleteAccountConfirmButton => 'Delete account';

  @override
  String get editProfileNameLengthError => 'Name must be 1–60 characters.';

  @override
  String get editProfileSaved => 'Profile saved';

  @override
  String editProfileSaveError(String error) {
    return 'Could not save: $error';
  }

  @override
  String get editProfileDisplayName => 'Display name';

  @override
  String get editProfileChooseAvatar => 'Choose an avatar';

  @override
  String get editProfileSignInProvider => 'Sign-in provider';

  @override
  String get save => 'Save';

  @override
  String get appLockIncorrectPin => 'Incorrect PIN — try again';

  @override
  String get appLockLockedTitle => 'HERO DRAMA is locked';

  @override
  String get appLockEnterPin => 'Enter your PIN to continue';

  @override
  String get appLockUseBiometrics => 'Use biometrics';

  @override
  String get appLockForgotPin => 'Forgot PIN?';

  @override
  String get appLockResetTitle => 'Reset app lock?';

  @override
  String get appLockResetBody =>
      'This signs you out and removes the app lock. After signing back in you can set a new PIN in Settings.';

  @override
  String get appLockSignOutReset => 'Sign out & reset lock';

  @override
  String get soundNotAvailable => 'Sound is not available';

  @override
  String get soundMusic => 'Music';

  @override
  String get soundMusicSubtitle => 'Plays while browsing, never during video';

  @override
  String get soundEffects => 'Sound effects';

  @override
  String get soundEffectsSubtitle => 'Taps, tabs, equip and level-up sounds';

  @override
  String get soundNightSubtitle => 'Larger, calmer subtitles for late evening';

  @override
  String get soundCinemaSubtitle =>
      'Open episodes with controls hidden and no flying comments';

  @override
  String get soundDanmakuSubtitle =>
      'A few preset emoji and phrases drift over the video. No typing, no chat';

  @override
  String get soundWeatherEvents => 'Weather events';

  @override
  String get soundWeatherSubtitle =>
      'Rain, clouds and more, your character reacts. Never over video';

  @override
  String get soundCalmMode => 'Calm mode';

  @override
  String get soundCalmSubtitle => 'Ambient sound only, no animation';

  @override
  String get soundFrequency => 'Frequency';

  @override
  String get soundFreqRare => 'Rare';

  @override
  String get soundFreqNormal => 'Normal';

  @override
  String get soundFreqOften => 'Often';

  @override
  String soundPreviewKind(String name) {
    return 'Preview $name';
  }

  @override
  String get pleaseConfirmYourPassword => 'Please confirm your password';

  @override
  String get emailAuthTermsAgreement =>
      'By creating an account, you agree to our Terms of Service and Privacy Policy';

  @override
  String get emailAuthAccountCreated => 'Account created successfully';

  @override
  String get legalHubSubtitle =>
      'Legal documents and information about the app.';

  @override
  String get legalPrivacySubtitle => 'What data we collect and how we use it';

  @override
  String get legalTermsSubtitle => 'The rules for using HERO DRAMA';

  @override
  String get legalSubscriptionTitle => 'Subscription & Purchases';

  @override
  String get legalSubscriptionSubtitle =>
      'Billing, renewal, cancellation and refunds';

  @override
  String get legalLicensesTitle => 'Licenses & About';

  @override
  String get legalLicensesSubtitle =>
      'Open source licenses and app information';

  @override
  String legalEffectiveDate(String date) {
    return 'Effective date: $date';
  }

  @override
  String legalVersionLabel(String version) {
    return 'Version $version';
  }

  @override
  String get legalOpenSourceLicenses => 'Open source licenses';

  @override
  String get legalOpenSourceLicensesSubtitle =>
      'Licenses for the open source software used in this app';

  @override
  String get missionsTitle => 'Missions';

  @override
  String get missionsLoadFailed => 'Missions could not load. Retry';

  @override
  String get sectionToday => 'Today';

  @override
  String get sectionThisWeek => 'This week';

  @override
  String get sectionEarlier => 'Earlier';

  @override
  String missionsResetsIn(String label) {
    return 'Resets in $label';
  }

  @override
  String get missionsLongGame => 'Long game';

  @override
  String get missionsNeverResets => 'Never resets. Pays once.';

  @override
  String get missionsCountingNote =>
      'Every mission counts watching only: an episode counts once it has played to its end, and minutes come from time actually played, never from the scrubber.';

  @override
  String missionsCoinsReadyHeader(int coins, String label) {
    return '$coins coins ready to claim · today resets in $label';
  }

  @override
  String missionsCoinsEarnedHeader(int coins, String label) {
    return '$coins coins from missions today · today resets in $label';
  }

  @override
  String missionsCoinsReady(int coins) {
    return '$coins coins ready to claim';
  }

  @override
  String get missionsAllDoneToday => 'All done today · back tomorrow';

  @override
  String missionsNextLine(String unit, String when, int coins) {
    return 'Next: $unit $when · +$coins coins';
  }

  @override
  String get missionsWhenToday => 'today';

  @override
  String get missionsWhenThisWeek => 'this week';

  @override
  String get missionsWhenInTotal => 'in total';

  @override
  String missionsUnitEpisodes(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n more episodes',
      one: '1 more episode',
    );
    return '$_temp0';
  }

  @override
  String missionsUnitMinutes(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n more minutes',
      one: '1 more minute',
    );
    return '$_temp0';
  }

  @override
  String missionsUnitSeries(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n more series',
      one: '1 more series',
    );
    return '$_temp0';
  }

  @override
  String missionsUnitWorlds(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n more worlds',
      one: '1 more world',
    );
    return '$_temp0';
  }

  @override
  String missionsUnitPeakHour(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n episodes in the peak hour',
      one: '1 episode in the peak hour',
    );
    return '$_temp0';
  }

  @override
  String missionsUnitDays(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n more days',
      one: '1 more day',
    );
    return '$_temp0';
  }

  @override
  String missionsUnitSeriesFinished(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n more series finished',
      one: '1 more series finished',
    );
    return '$_temp0';
  }

  @override
  String missionsProgressMin(int progress, int target) {
    return '$progress/$target min';
  }

  @override
  String missionsProgressDays(int progress, int target) {
    return '$progress/$target days';
  }

  @override
  String missionsEntryStart(int coins) {
    return 'Watch an episode to start · up to $coins coins today';
  }

  @override
  String missionsEntryProgressWaiting(int done, int total, int coins) {
    return '$done of $total done today · $coins coins waiting';
  }

  @override
  String missionsEntryProgress(int done, int total) {
    return '$done of $total done today';
  }

  @override
  String get mission_d_peak_title => 'Peak hour';

  @override
  String get mission_d_peak_desc =>
      'Finish an episode between 20:00 and 23:00.';

  @override
  String get mission_d_min20_title => 'Twenty minutes in';

  @override
  String get mission_d_min20_desc => 'Watch 20 minutes today.';

  @override
  String get mission_d_series3_title => 'Sampler';

  @override
  String get mission_d_series3_desc =>
      'Finish an episode in 3 different series today.';

  @override
  String get mission_d_worlds2_title => 'Two worlds';

  @override
  String get mission_d_worlds2_desc =>
      'Finish an episode in 2 different worlds today.';

  @override
  String get mission_d_ep3_title => 'Three tonight';

  @override
  String get mission_d_ep3_desc => 'Finish 3 episodes today.';

  @override
  String get mission_w_min180_title => 'Three hours';

  @override
  String get mission_w_min180_desc => 'Watch 3 hours this week.';

  @override
  String get mission_w_ep15_title => 'Fifteen this week';

  @override
  String get mission_w_ep15_desc => 'Finish 15 episodes this week.';

  @override
  String get mission_w_days5_title => 'Five days running';

  @override
  String get mission_w_days5_desc =>
      'Finish an episode on 5 different days this week.';

  @override
  String get mission_w_series2_title => 'Two whole series';

  @override
  String get mission_w_series2_desc =>
      'Watch 2 series through to their last episode this week.';

  @override
  String get mission_l_min600_title => 'Ten-hour marathon';

  @override
  String get mission_l_min600_desc => 'Watch 10 hours in total.';

  @override
  String get mission_l_ep100_title => 'Hundred-episode club';

  @override
  String get mission_l_ep100_desc => 'Finish 100 episodes in total.';

  @override
  String get mission_l_series10_title => 'Ten series done';

  @override
  String get mission_l_series10_desc =>
      'Watch 10 series through to their last episode.';

  @override
  String get notificationsScreenTitle => 'Alerts';

  @override
  String get notificationsMarkAllRead => 'Mark all read';

  @override
  String get notificationsEmptyTitle => 'No notifications yet';

  @override
  String get notificationsEmptyBody =>
      'We\'ll let you know when something new happens.';

  @override
  String get notificationsJustNow => 'just now';

  @override
  String get notificationsYesterday => 'yesterday';

  @override
  String notificationsWeeksAgo(int weeks) {
    return '${weeks}w ago';
  }

  @override
  String get purchaseHistoryTitle => 'Purchase History';

  @override
  String purchaseHistoryLoadError(String error) {
    return 'Error loading purchase history: $error';
  }

  @override
  String get purchaseHistoryUnavailable =>
      'Purchase history is unavailable right now. Please try again.';

  @override
  String get purchaseHistoryEmptyTitle => 'No Purchase History';

  @override
  String get purchaseHistoryEmptyBody =>
      'Your purchase history will appear here';

  @override
  String get purchaseHistoryTxnCopied => 'Transaction ID copied';

  @override
  String get scrapbookChooseMemory => 'Choose a memory';

  @override
  String get scrapbookCompanionPoses => 'Companion poses';

  @override
  String get scrapbookPosters => 'Posters';

  @override
  String get scrapbookLeaveEmpty => 'Leave the frame empty';

  @override
  String get scrapbookTapToAdd => 'Tap to add';

  @override
  String get scrapbookPickSticker => 'Pick a sticker, then tap the page';

  @override
  String get scrapbookTapToPlace => 'Tap the page to place it';

  @override
  String get scrapbookClearStickers => 'Clear stickers';

  @override
  String get trialStarted => 'Trial started on this device.';

  @override
  String get trialIntro =>
      'Seven days with the full companion experience, on this device.';

  @override
  String get trialActiveOneDay => 'Trial active — 1 day left';

  @override
  String trialActiveDays(int days) {
    return 'Trial active — $days days left';
  }

  @override
  String get trialManageSubscription => 'Manage subscription';

  @override
  String get trialStart => 'Start the 7-day trial';

  @override
  String get trialSeePlans => 'See subscription plans';

  @override
  String get trialCoversTitle => 'What the trial covers';

  @override
  String get trialBenefitWorldsTitle => 'Every world and companion';

  @override
  String get trialBenefitWorldsBody =>
      'All five worlds with their night scenes, weather and poses.';

  @override
  String get trialBenefitCinemaTitle => 'Cinema mode, danmaku, share cards';

  @override
  String get trialBenefitCinemaBody =>
      'Watch with the comment layer and export a share card.';

  @override
  String get trialBenefitBondTitle => 'Bond diary, watch party, scrapbook';

  @override
  String get trialBenefitBondBody =>
      'The companion screens: constellation card, party lobby, album.';

  @override
  String get trialBillingNote =>
      'The trial window is kept on this device. Billing is not started from this screen: subscription state still comes from Google Play or the App Store.';

  @override
  String get maintenanceTitle => 'We\'ll be right back';

  @override
  String get maintenanceDefaultMessage =>
      'HERO DRAMA is temporarily down for maintenance. Please try again soon!';

  @override
  String get maintenanceStillDown =>
      'Still under maintenance — please try again in a little while.';

  @override
  String get progressMaxLevel => 'Max level';

  @override
  String progressXpToLevel(int xp, int next, int level) {
    return '$xp / $next XP to level $level';
  }

  @override
  String get progressStreak => 'Streak';

  @override
  String get progressStreakHow =>
      'Open the app on consecutive days. Miss a day and it restarts.';

  @override
  String get progressOneDay => '1 day';

  @override
  String progressDays(int count) {
    return '$count days';
  }

  @override
  String progressBondWith(String name) {
    return 'Bond with $name';
  }

  @override
  String get progressBondHow =>
      'Grows each day you open the app. Unlocks looks at day 3 and 7.';

  @override
  String get progressWatching => 'Watching';

  @override
  String progressXpAmount(int xp) {
    return '$xp XP';
  }

  @override
  String get progressWatchingHow =>
      'Each episode you finish, each series you complete, each daily visit.';

  @override
  String get progressAccessories => 'Accessories';

  @override
  String get progressAccessoriesHow =>
      'Accessories you buy or gift for your companion.';

  @override
  String get progressSupportHow =>
      'Store purchases. Optional, never needed to progress.';

  @override
  String get paywallPurchaseSuccess =>
      'Purchase successful! VIP features unlocked.';

  @override
  String paywallPurchaseSaveError(String error) {
    return 'Purchase completed but error saving data: $error';
  }

  @override
  String get paywallContinueToApp => 'Continue to the app';

  @override
  String get discountYearlyProPlan => 'YEARLY VIP PLAN';

  @override
  String get discountNoThanks => 'No thanks';

  @override
  String get discountSpecialOffer => 'SPECIAL OFFER';

  @override
  String discountOffLabel(String discount) {
    return '$discount OFF';
  }

  @override
  String discountClaimOff(String discount) {
    return 'CLAIM $discount OFF';
  }

  @override
  String get interestPickerTitle => 'What do you like?';

  @override
  String get interestPickerSkip => 'Skip';

  @override
  String get interestPickerSubtitle =>
      'Pick a few genres and your shows come first on Discover.';

  @override
  String get interestPickerGenres => 'Genres';

  @override
  String get interestPickerCountry => 'Country';

  @override
  String interestPickerContinueWithCount(int count) {
    return 'Continue with $count';
  }

  @override
  String get privacySettingsTitle => 'Privacy Settings';

  @override
  String get privacySettingsIntro =>
      'With your consent, we and our third-party partners will use the following in-app tracking technologies. You can choose which non-technical tracking technologies we use.';

  @override
  String get privacySettingsTechnical => 'Technical';

  @override
  String get privacySettingsTechnicalDesc =>
      'Essential for the app to function correctly or used only by us to perform aggregated statistical analysis.';

  @override
  String get privacySettingsAnalytics => 'Analytics';

  @override
  String get privacySettingsAnalyticsDesc =>
      'Used to track the app\'s traffic and performance, the most and least popular features, and how you navigate the app. These trackers may be set by us or our third-party partners.';

  @override
  String get privacySettingsAnalyticsDetail =>
      'Analytics trackers help us understand how users interact with our app, identify popular features, and improve the overall user experience.';

  @override
  String get privacySettingsProfiling => 'Profiling';

  @override
  String get privacySettingsProfilingDesc =>
      'Used to provide customized services and advertising based on the data you share and your in-app behavior, and to measure the effectiveness of our ads. These trackers may be set by us or our third-party partners.';

  @override
  String get privacySettingsProfilingDetail =>
      'Profiling trackers allow us to personalize your experience and show you relevant content and advertisements based on your interests and behavior.';

  @override
  String get privacySettingsDenyNonEssential => 'Deny Non-Essential';

  @override
  String get privacySettingsAcceptAll => 'Accept All';

  @override
  String get onboardingLegalPrefix => 'By continuing, you agree to our ';

  @override
  String get onboardingLegalMiddle => ' and confirm you\'ve read our ';

  @override
  String onboardingWelcomeTo(String appName) {
    return 'Welcome to $appName';
  }

  @override
  String get onboardingWelcomeToLabel => 'Welcome to';

  @override
  String get onboardingPageWelcomeDesc =>
      'Thousands of short dramas, ready to binge anytime.';

  @override
  String get onboardingPageBiteSizedTitle => 'Bite-Sized Drama';

  @override
  String get onboardingPageBiteSizedDesc =>
      'Addictive stories told in fast, vertical episodes.';

  @override
  String get onboardingPageNeverMissTitle => 'Never Miss an Episode';

  @override
  String get onboardingPageNeverMissDesc =>
      'Follow your favorites and pick up right where you left off.';

  @override
  String get onboardingPageEarnTitle => 'Earn & Unlock';

  @override
  String get onboardingPageEarnDesc =>
      'Collect daily coins and unlock premium episodes.';

  @override
  String get onboardingHeroThousandsOfDramas => 'Thousands of dramas';

  @override
  String get welcomeToHeroDrama => 'Welcome to HERO DRAMA!';

  @override
  String get paywallFeatureUnlockAll => 'Unlimited episodes';

  @override
  String get paywallFeatureAdFree => 'Ad-free watching';

  @override
  String get paywallFeatureBonusCoins => 'Bonus coins';

  @override
  String get guestServerUnreachable =>
      'Could not reach the server. Check your connection and try again.';

  @override
  String get guestSignInFailedRetry =>
      'Guest sign-in failed. Please try again.';

  @override
  String get guestSignInFailedConnection =>
      'Guest sign-in failed. Check your connection and try again.';

  @override
  String get discoverSearchHint => 'Search dramas';

  @override
  String get moodShelfFinishInAnHour => 'Finish in an hour';

  @override
  String get moodShelfStartHere => 'Start here';

  @override
  String get moodShelfTopTen => 'Top ten';

  @override
  String get genreFilterNoMatch => 'No series match these filters';

  @override
  String get genreFilterLengthAny => 'Length: any';

  @override
  String get genreFilterLength1h => '≤ 1 hour';

  @override
  String get genreFilterLength2h => '≤ 2 hours';

  @override
  String get genreFilterLanguageAny => 'Language: any';

  @override
  String get genreFilterStatusAny => 'Status: any';

  @override
  String get genreFilterComplete => 'Complete';

  @override
  String get genreFilterReleasing => 'Releasing';

  @override
  String get discoverEmpty => 'Nothing here yet';

  @override
  String get discoverGenreEmpty => 'Nothing in this genre yet';

  @override
  String get continueWatchingTitle => 'Continue watching';

  @override
  String continueWatchingMinLeft(int minutes) {
    return '$minutes min left';
  }

  @override
  String continueWatchingSecLeft(int seconds) {
    return '$seconds s left';
  }

  @override
  String get sortCatalogue => 'Catalogue';

  @override
  String get sortMostWatched => 'Most watched';

  @override
  String get sortNewest => 'Newest';

  @override
  String get sortShortest => 'Shortest';

  @override
  String shortsLikeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count likes',
      one: '1 like',
      zero: 'No likes',
    );
    return '$_temp0';
  }

  @override
  String get shortsMute => 'Mute';

  @override
  String get shortsUnmute => 'Unmute';

  @override
  String get myListRemoveFromHistoryTitle => 'Remove from history?';

  @override
  String myListRemoveFromHistoryBody(String title) {
    return '“$title” and its watch progress will be removed from your history.';
  }

  @override
  String get myListRemoveConfirm => 'Remove';

  @override
  String get myListRemoveFailed => 'Could not remove — check your connection';

  @override
  String get myListClearHistoryTitle => 'Clear watch history?';

  @override
  String get myListClearHistoryBody =>
      'Everything in Recently Watched will be removed, including resume positions. This cannot be undone.';

  @override
  String get myListClearAll => 'Clear all';

  @override
  String get myListHistoryCleared => 'Watch history cleared';

  @override
  String get myListClearFailed => 'Could not clear — check your connection';

  @override
  String get appLockBiometricReason => 'Unlock HERO DRAMA';

  @override
  String get appLockSignInCancelled => 'Sign-in was cancelled or failed';

  @override
  String get appLockGuestSignOutWarning =>
      'You are browsing as a guest. Your My List, watch history, progress and coins are stored on this guest account only — if you sign out now they are lost for good, because a guest account cannot be signed back into.\n\nLink an account first to keep everything.';

  @override
  String get appLockLinkWithGoogle => 'Link an account with Google';

  @override
  String get appLockLinkWithApple => 'Link an account with Apple';

  @override
  String get appLockSignOutResetAnyway => 'Sign out & reset lock anyway';

  @override
  String get seriesStatusCompleted => 'Completed';

  @override
  String get seriesStatusOngoing => 'Ongoing';

  @override
  String get playerBuffering => 'Buffering…';

  @override
  String get discoverLoadMoreRetry => 'Could not load more — retry';

  @override
  String get seriesBadgeNew => 'NEW';

  @override
  String get seriesBadgeHot => 'HOT';

  @override
  String get seriesBadgeExclusive => 'EXCLUSIVE';

  @override
  String get seriesBadgeDubbed => 'DUBBED';

  @override
  String get loading => 'Loading';

  @override
  String get authErrorInvalidEmail => 'That email address does not look right.';

  @override
  String get authErrorUserDisabled => 'This account has been disabled.';

  @override
  String get authErrorUserNotFound => 'No account found for this email.';

  @override
  String get authErrorWrongPassword => 'Incorrect email or password.';

  @override
  String get authErrorEmailInUse => 'An account already exists for this email.';

  @override
  String get authErrorWeakPassword =>
      'That password is too short or too simple.';

  @override
  String get authErrorTooManyRequests =>
      'Too many attempts. Try again in a little while.';

  @override
  String get authErrorNetwork =>
      'No connection. Check your network and try again.';

  @override
  String get authErrorRecentLogin => 'Please sign in again to continue.';

  @override
  String get authErrorGeneric =>
      'Sign-in did not work. Try again, or continue as Guest.';

  @override
  String get authErrorGoogleFailed =>
      'Google sign-in did not work. Continue as Guest meanwhile.';

  @override
  String get authErrorGoogleNotSetUp =>
      'Google sign-in is not available in this build. Continue as Guest meanwhile.';

  @override
  String get authErrorGoogleMisconfigured =>
      'Google sign-in is not available right now. Continue as Guest meanwhile.';

  @override
  String get authErrorAppleUnavailable =>
      'Apple sign-in is not available on this device. Use Google or continue as Guest.';

  @override
  String get authErrorAppleFailed =>
      'Apple sign-in did not work. Try Google, or continue as Guest.';

  @override
  String get arenaSocialTitle => 'Arena · Social';

  @override
  String get arenaSocialFriends => 'Friends';

  @override
  String get arenaSocialArena => 'Arena';

  @override
  String get arenaSocialTeaHouse => 'Tea house';

  @override
  String get arenaSocialFame => 'Fame';

  @override
  String arenaSocialFriendLine(String name, int days, int power) {
    return '$name · $days-day streak · power $power';
  }

  @override
  String get arenaSocialFollowing => 'Following';

  @override
  String get arenaSocialFollow => 'Follow';

  @override
  String get arenaSocialLiked => 'Liked';

  @override
  String get arenaSocialLike => 'Like';

  @override
  String arenaSocialEmoteSent(String emote) {
    return 'Sent: $emote';
  }

  @override
  String get arenaSocialEmoteUsed => 'Sent today';

  @override
  String arenaSocialGiftSent(String gift) {
    return 'Gift sent: $gift';
  }

  @override
  String arenaSocialSendGift(String gift) {
    return 'Send $gift';
  }

  @override
  String get arenaSocialGiftUsed => 'Sent today';

  @override
  String arenaSocialDuoDone(int xp) {
    return 'Duo quest done, XP +$xp';
  }

  @override
  String get arenaSocialClaimed => 'Claimed';

  @override
  String get arenaSocialClaim => 'Claim';

  @override
  String arenaSocialDuoQuest(String name, int watched) {
    return 'Duo quest today: each watch 1 episode with $name ($watched watched today)';
  }

  @override
  String arenaSocialRoundLine(int round, int perDay) {
    return 'Round $round of $perDay today';
  }

  @override
  String get arenaSocialVs => 'VS';

  @override
  String get arenaSocialOpponent => 'Opponent';

  @override
  String get arenaSocialJoinRound => 'Join this round';

  @override
  String get arenaSocialWinXp => 'You win! XP +20';

  @override
  String get arenaSocialKeepGoing => 'Keep going';

  @override
  String get arenaSocialSettleRound => 'Settle this round';

  @override
  String get arenaSocialVictory => 'Victory';

  @override
  String get arenaSocialDefeat => 'Defeat';

  @override
  String get arenaSocialWonRound => 'You won this round';

  @override
  String get arenaSocialLostRound => 'You lost this round, try the next one';

  @override
  String arenaSocialPowerScore(int mine, int opp) {
    return 'Power $mine : $opp';
  }

  @override
  String arenaSocialSeasonRank(String tier, int points) {
    return 'Season rank: $tier ($points pts)';
  }

  @override
  String get arenaSocialLeave => 'Leave';

  @override
  String get arenaSocialFull => 'Full';

  @override
  String get arenaSocialJoin => 'Join';

  @override
  String arenaSocialTeaWeek(int eps, int goal, String milestone) {
    return 'This week $eps / $goal eps · $milestone';
  }

  @override
  String get arenaSocialTeaLantern =>
      'Every episode you watch lights a lantern 🏮';

  @override
  String get arenaSocialFameNote =>
      'Hall of fame · names only, rewards are cosmetic';

  @override
  String get arenaSocialRanksSixToTen => 'Ranks 6-10';

  @override
  String get arenaSocialFameFooter => 'Resets weekly · names and honours only';

  @override
  String arenaSocialPowerExplainer(int streak) {
    String _temp0 = intl.Intl.pluralLogic(
      streak,
      locale: localeName,
      other:
          'Power = minutes watched + episodes finished + streak bonus, capped daily. Current streak: $streak days.',
      one:
          'Power = minutes watched + episodes finished + streak bonus, capped daily. Current streak: 1 day.',
    );
    return '$_temp0';
  }

  @override
  String arenaMatchRoundOf(int round, int total) {
    return 'Round $round of $total';
  }

  @override
  String get arenaMatchRoundOver => 'Round over';

  @override
  String arenaMatchEpisodesWatched(String clock) {
    return '$clock episodes';
  }

  @override
  String get arenaMatchSettled => 'Settled';

  @override
  String get arenaMatchSettle => 'Settle this round';

  @override
  String get arenaMatchWatchToPower => 'Watch to power up';

  @override
  String arenaMatchWatchFactor(String factor) {
    return 'watching ×$factor today';
  }

  @override
  String get arenaMatchMoreWatching => 'More watching, more power';

  @override
  String get arenaMatchSimulatedOpponent =>
      'The opponent is simulated, not a live player.';

  @override
  String get arenaMatchDrawUpper => 'DRAW';

  @override
  String get arenaMatchVictoryUpper => 'VICTORY';

  @override
  String get arenaMatchDefeatUpper => 'DEFEAT';

  @override
  String arenaMatchCoinsWon(int coins) {
    return '+$coins coins';
  }

  @override
  String get arenaMatchDraw => 'Draw';

  @override
  String get arenaMatchYouWon => 'You won';

  @override
  String get arenaMatchYouLost => 'You lost';

  @override
  String get arenaMatchVsLower => 'vs';

  @override
  String get arenaMatchMyPower => 'My power';

  @override
  String get arenaMatchOpponentPower => 'Opponent power';

  @override
  String arenaMatchRoundPoints(int points) {
    return 'Round $points points';
  }

  @override
  String arenaMatchSharedPot(int left) {
    return 'Shared pot: $left left';
  }

  @override
  String get arenaMatchLive => 'LIVE';

  @override
  String get arenaMatchTopOfLadder => 'Top of the ladder';

  @override
  String arenaMatchCheers(int cheers, int max) {
    return 'Cheers $cheers/$max';
  }

  @override
  String get arenaMatchEpisodeNotCounted =>
      'That episode did not count. Play it through to count it.';

  @override
  String arenaMatchSessionPower(int power) {
    return '+$power power this visit';
  }

  @override
  String get arenaMatchPowerFromWatching =>
      'Power comes from watching: every minute and every finished episode raise it';

  @override
  String arenaMatchRungTierPoints(int rung, String tier, int points) {
    return 'Rung $rung · $tier · $points pts';
  }

  @override
  String arenaMatchToNextRungSeason(int episodes, int days) {
    return '$episodes episodes to the next rung · season ends in $days days';
  }

  @override
  String arenaMatchGroupGoal(int goal, int mine) {
    return 'Group goal $goal episodes · you added $mine';
  }

  @override
  String get arenaMatchRoundIsOver => 'This round is over';

  @override
  String get arenaMatchCheerLimit => 'Cheer limit reached';

  @override
  String arenaMatchToNextRung(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n episodes to the next rung',
      one: '1 episode to the next rung',
    );
    return '$_temp0';
  }

  @override
  String get snakePowerDouble => 'POWER x2';

  @override
  String get snakeSlow => 'SLOW';

  @override
  String get snakeTrap => 'TRAP!';

  @override
  String get snakeControlsReversed => 'CONTROLS REVERSED!';

  @override
  String get snakePowerTenSeconds => 'POWER 10s';

  @override
  String get snakeSlowDown => 'SLOW DOWN';

  @override
  String get snakeMissed => 'missed';

  @override
  String get snakeEffectOver => 'effect over';

  @override
  String get snakeCloseGame => 'Close game';

  @override
  String get snakeTitle => 'Snake';

  @override
  String snakeLevel(int level) {
    return 'Lv $level';
  }

  @override
  String get snakeFestive => 'FESTIVE';

  @override
  String get snakeResume => 'Resume';

  @override
  String get snakePause => 'Pause';

  @override
  String get snakeScoreLabel => 'SCORE';

  @override
  String get snakeBestLabel => 'BEST';

  @override
  String get snakeCoinsLabel => 'COINS';

  @override
  String get snakeBoardSemantics => 'Game board, swipe to steer';

  @override
  String get snakePaused => 'Paused';

  @override
  String get snakeTapToResume => 'Tap to resume';

  @override
  String get snakeToday => 'Today';

  @override
  String get snakeSwipeToStart => 'Swipe to start';

  @override
  String get snakeHowToPlay => 'How to play';

  @override
  String get snakeGoldLantern =>
      'Gold lantern: 10s power-up, double points, smash pillars';

  @override
  String get snakeIceLantern => 'Ice: slows the dragon';

  @override
  String get snakePurpleLantern => 'Purple: trap, faster and reversed';

  @override
  String get snakeGotIt => 'Got it';

  @override
  String get snakeGameOver => 'Game over';

  @override
  String get snakePlayAgain => 'Play again';

  @override
  String get snakePadSemantics => 'Direction pad, drag to steer';

  @override
  String match3Chain(int n) {
    return 'CHAIN x$n!';
  }

  @override
  String match3GoalBanner(int bonus) {
    return 'GOAL +$bonus';
  }

  @override
  String match3LevelBanner(int level) {
    return 'LEVEL $level ';
  }

  @override
  String match3BestLine(int best) {
    return 'Best $best';
  }

  @override
  String match3TodayLine(int earned, int cap) {
    return 'Today $earned / $cap';
  }

  @override
  String get match3Reshuffle => 'RESHUFFLE!';

  @override
  String get match3ScoreLabel => 'SCORE';

  @override
  String get match3MovesLabel => 'MOVES';

  @override
  String get match3LevelLabel => 'LEVEL';

  @override
  String get match3CoinsLabel => 'COINS';

  @override
  String get match3GoalLabel => 'Goal';

  @override
  String get match3GoalReached => 'GOAL REACHED!';

  @override
  String get match3Title => 'Match-3';

  @override
  String get match3HowToPlayTitle => 'How to play';

  @override
  String get match3GotIt => 'Got it';

  @override
  String get match3OutOfMoves => 'Out of moves';

  @override
  String get match3ReachedLevel => 'Level';

  @override
  String get match3Score => 'Score';

  @override
  String get match3PlayAgain => 'Play again';

  @override
  String arenaFxPowerGain(int gain) {
    return '+$gain POWER';
  }

  @override
  String arenaFxRoundBanner(int round) {
    return 'ROUND $round';
  }

  @override
  String get arenaFxFight => 'FIGHT';

  @override
  String get arenaNotOpenYet => 'The arena is not open yet';

  @override
  String get arenaTabCompete => 'Compete';

  @override
  String get arenaEnter => 'Enter the arena';

  @override
  String get arenaRankingsByCountry => 'Rankings by country';

  @override
  String get arenaSoundOn => 'Sound on';

  @override
  String get arenaMute => 'Mute';

  @override
  String get sealTheEnd => 'The End';

  @override
  String sealTitleEarned(String title) {
    return 'Title earned: $title';
  }

  @override
  String get sealRank1 => 'Rookie';

  @override
  String get sealRank2 => 'Rising star';

  @override
  String get sealRank3 => 'Drama regular';

  @override
  String get sealRank4 => 'Binge master';

  @override
  String get sealRank5 => 'Drama legend';

  @override
  String get bubbleCoinEarned => '+1 coin';

  @override
  String get bubbleCoinsUsed => 'Daily bubble coins used';

  @override
  String bondStarMap(String name) {
    return '$name\'s star map';
  }

  @override
  String bondStarsLine(int stars, int total, String title) {
    return '$stars / $total stars · $title';
  }

  @override
  String get shareImage => 'Share image';

  @override
  String get recapNoStamps =>
      'No stamps yet. Finish a drama and your mood is recorded here.';

  @override
  String recapStampLine(int seals) {
    String _temp0 = intl.Intl.pluralLogic(
      seals,
      locale: localeName,
      other: 'You have $seals stamps.',
      one: 'You have 1 stamp.',
    );
    return '$_temp0';
  }

  @override
  String recapStampLineTop(int seals, String top) {
    String _temp0 = intl.Intl.pluralLogic(
      seals,
      locale: localeName,
      other: 'You have $seals stamps, most often feeling \"$top\".',
      one: 'You have 1 stamp, most often feeling \"$top\".',
    );
    return '$_temp0';
  }

  @override
  String get progressRecapOpen => 'Spoiler-free recap · Scene gallery';

  @override
  String get progressYearTitle => 'My year in drama';

  @override
  String progressYearLine(int eps, int series, int streak, int stamps) {
    return '$eps episodes · $series series · $streak-day streak · $stamps stamps';
  }

  @override
  String get progressYearButton => 'Create my year card';

  @override
  String progressTotalXp(int total) {
    return '$total XP total';
  }

  @override
  String progressStarsLine(int stars, int total, String title) {
    return '$stars / $total stars · $title';
  }

  @override
  String progressLevel(int level) {
    return 'Lv $level';
  }

  @override
  String get progressLevelUp => 'Level up!';

  @override
  String get choiceTitle => 'Choose your companion';

  @override
  String get choiceSubtitle =>
      'Same app, same dramas. You can change this anytime in Profile.';

  @override
  String get choiceQuiz => 'Not sure? Take the 5-question quiz';

  @override
  String get choiceEnterClassic => 'Enter Classic mode';

  @override
  String choiceWalkWith(String name) {
    return 'Walk with $name';
  }

  @override
  String get choiceClassicNoCompanion => 'Classic mode (no companion)';

  @override
  String get choiceClassicBanner => 'Classic';

  @override
  String get choiceClassicJustWatch => 'Just watch. Every feature stays.';

  @override
  String get choiceOrCompanion => 'Or choose a companion (optional)';

  @override
  String get choiceClassicMode => 'Classic mode';

  @override
  String get choiceClassicNote => 'No companion, every feature stays';

  @override
  String get recapTitle => 'Recap · Gallery';

  @override
  String get recapTabRecap => 'Spoiler-free recap';

  @override
  String get recapTabGallery => 'Scene gallery';

  @override
  String get recapMoodsOnly => 'Moods only, no spoilers.';

  @override
  String get recapGalleryEmpty =>
      'Finish a drama and its poster joins the gallery';

  @override
  String get sceneUnlocksTitle => 'Scenes';

  @override
  String sceneUnlocksLevel(int level) {
    return 'Level $level';
  }

  @override
  String sceneUnlocksNext(int levels, String title) {
    String _temp0 = intl.Intl.pluralLogic(
      levels,
      locale: localeName,
      other: 'Next: $title, $levels levels to go',
      one: 'Next: $title, 1 level to go',
    );
    return '$_temp0';
  }

  @override
  String get sceneUnlocksOpen => 'Open';

  @override
  String get peekBackHome => 'Back to home';

  @override
  String get peekChangeWorld => 'Change world';

  @override
  String get companionEquipped => 'Equipped';

  @override
  String get companionOwned => 'Owned';

  @override
  String companionCoins(int coins) {
    return '$coins coins';
  }

  @override
  String companionAccessories(String name) {
    return '$name\'s accessories';
  }

  @override
  String get onbHeroEpisode12 => 'EP 12';

  @override
  String get onbHeroContinue => 'Continue Watching';

  @override
  String get onbHeroEpisode7 => 'EP 7';

  @override
  String get onbHeroDailyCoins => 'Daily coins';

  @override
  String get onbHeroUnlock => 'Unlock episodes';

  @override
  String get splashTapToSkip => 'Tap to skip';

  @override
  String get soundNightReading => 'Night reading mode';

  @override
  String get soundCinema => 'Cinema mode';

  @override
  String get soundDanmaku => 'Flying comments';

  @override
  String get watchTogether => 'Watch together';

  @override
  String get watchNoDrama => 'No drama picked yet';

  @override
  String trialFreeDays(int days) {
    return 'Free trial · $days days';
  }

  @override
  String get scrapbookTitle => 'Scrapbook · your drama memories';

  @override
  String get coinHistoryNet => 'Net';
}
