// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get appTitle => 'HERO DRAMA';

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
  String get selectFromGallery => 'Select from gallery';

  @override
  String get uploadAndEdit => 'Upload and Edit';

  @override
  String get pleaseSelectImageFirst => 'Please select an image first';

  @override
  String get featured => 'Featured Stations';

  @override
  String get pro => 'Pro';

  @override
  String get darkMode => 'Dark mode';

  @override
  String get lightMode => 'Light mode';

  @override
  String get rewardDailyCheckIn => 'Daily Check-in';

  @override
  String rewardDailyCheckInToday(int amount) {
    return '✦ $amount today';
  }

  @override
  String rewardDailyCheckInTomorrowHint(int amount) {
    return 'Check in tomorrow for ✦ $amount';
  }

  @override
  String get rewardClaimed => 'Claimed';

  @override
  String get rewardClaim => 'Claim';

  @override
  String get rewardShare => 'Share';

  @override
  String rewardCreditsEarned(int count) {
    return '+$count perk';
  }

  @override
  String rewardCreditsEarnedPlural(int count) {
    return '+$count perks';
  }

  @override
  String get rewardAlreadyClaimedToday => 'Already claimed today';

  @override
  String get rewardLimitReached => 'Limit reached for today';

  @override
  String get rewardActionFailed => 'Could not complete reward. Try again.';

  @override
  String get rewardDailyShareCreation => 'Daily Share Creation';

  @override
  String rewardPerShareSuffix(int maxShares) {
    return ' / share, max $maxShares';
  }

  @override
  String rewardShareEarnedFooter(int maxPerDay, int earnedSoFar) {
    return 'You can earn up to ✦ $maxPerDay per day from sharing; you\'ve earned ✦ $earnedSoFar so far.';
  }

  @override
  String get rewardView => 'View';

  @override
  String get rewardInviteNewFriend => 'Invite New Friend';

  @override
  String get rewardPerFriendSuffix => ' / friend';

  @override
  String rewardInviteFriendsFooter(int maxFriends, int invitedCount) {
    return 'You can invite up to $maxFriends friends to earn Pro perks and have invited $invitedCount so far.';
  }

  @override
  String get rewardInvite => 'Invite';

  @override
  String settingsProfileFriendsPlaceholder(int count) {
    return '$count friends';
  }

  @override
  String get settingsProfileUpgradeSubtitle =>
      'Épisodes illimités, sans publicité et séries exclusives';

  @override
  String get settingsProfileProSubtitle =>
      'Unlimited radio & podcasts unlocked';

  @override
  String get settingsProfileUpgrade => 'Upgrade';

  @override
  String get settingsPromoBannerTitle => 'Go Pro';

  @override
  String get settingsProBannerTitle => 'VIP Member';

  @override
  String get settingsContactUs => 'Contact us';

  @override
  String get settingsProfileSignIn => 'Sign in';

  @override
  String get settingsProfileInvite => 'Invite';

  @override
  String get weeklyStreakSectionTitle => 'Weekly streak';

  @override
  String get weeklyStreakClaimGift => 'Claim';

  @override
  String get weeklyStreakClaimed => 'Claimed';

  @override
  String get weeklyStreakDayMon => 'Mon';

  @override
  String get weeklyStreakDayTue => 'Tue';

  @override
  String get weeklyStreakDayWed => 'Wed';

  @override
  String get weeklyStreakDayThu => 'Thu';

  @override
  String get weeklyStreakDayFri => 'Fri';

  @override
  String get weeklyStreakDaySat => 'Sat';

  @override
  String get weeklyStreakDaySun => 'Sun';

  @override
  String get weeklyStreakModalTitle => 'Weekly gift';

  @override
  String get weeklyStreakModalBody => 'You visited every day this week!';

  @override
  String weeklyStreakModalReward(int count) {
    return '+$count free perks';
  }

  @override
  String get weeklyStreakModalFootnote => 'Added to your Pro perk balance.';

  @override
  String get weeklyStreakCollect => 'Collect perks';

  @override
  String get weeklyStreakCollecting => 'Collecting…';

  @override
  String weeklyStreakSuccess(int count) {
    return '$count free perks added!';
  }

  @override
  String get weeklyStreakClaimFailed =>
      'Could not claim reward. Try again later.';

  @override
  String get weeklyStreakUnavailable => 'Weekly reward unavailable.';

  @override
  String get reminder => 'Reminder';

  @override
  String get notifications => 'Notifications';

  @override
  String get notificationsEnabled => 'Notifications enabled';

  @override
  String get notificationsDisabled =>
      'Notifications are disabled. You can enable them in your device settings.';

  @override
  String get notificationsDisabledShort => 'Disabled';

  @override
  String get notificationSettingsDescription =>
      'Manage your push notification preferences';

  @override
  String get pushNotifications => 'Push Notifications';

  @override
  String get redeemCode => 'Redeem Code';

  @override
  String get rateUs => 'Rate Us';

  @override
  String get support => 'Support';

  @override
  String get restorePurchase => 'Restore Purchase';

  @override
  String get chatHistory => 'Chat History';

  @override
  String get termsOfUse => 'Terms of Use';

  @override
  String get privacyPolicy => 'Privacy Policy';

  @override
  String get followUsOnInstagram => 'Follow us on Instagram';

  @override
  String get followUsOnFacebook => 'Follow us on Facebook';

  @override
  String get followUsOnX => 'Follow us on X';

  @override
  String get followUsOnTiktok => 'Follow us on TikTok';

  @override
  String get initializingServices => 'Initializing services...';

  @override
  String get loadingConfiguration => 'Loading configuration...';

  @override
  String get ready => 'Ready!';

  @override
  String get retry => 'Retry';

  @override
  String get selectPhoto => 'Select Photo';

  @override
  String get takeAPicture => 'Take a picture';

  @override
  String get recentlyUsed => 'Recently Used';

  @override
  String get uploadFromGallery => 'Upload from Gallery';

  @override
  String get continueButton => 'Continue';

  @override
  String get describeWhatYouWant => 'Describe what you want';

  @override
  String get inputPromptHintExample =>
      'e.g., \"Make it brighter\" or \"Remove the background\"';

  @override
  String get writeYourPromptToEditThisImage =>
      'Write your prompt to edit this image';

  @override
  String get uploadedImage => 'Uploaded Image';

  @override
  String errorLoadingChat(String error) {
    return 'Error loading chat: $error';
  }

  @override
  String get chatDeleted => 'Chat deleted';

  @override
  String errorDeletingChat(String error) {
    return 'Error deleting chat: $error';
  }

  @override
  String get noChatHistory => 'No chat history';

  @override
  String get yourChatConversationsWillAppearHere =>
      'Your chat conversations will appear here';

  @override
  String messages(num count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.compact(
      locale: localeName,
    );
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString messages',
      one: '1 message',
      zero: 'no messages',
    );
    return '$_temp0';
  }

  @override
  String get justNow => 'Just now';

  @override
  String minutesAgo(int minutes) {
    return '${minutes}m ago';
  }

  @override
  String hoursAgo(int hours) {
    return '${hours}h ago';
  }

  @override
  String get yesterday => 'Yesterday';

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
  String get userIdCopiedToClipboard => 'User ID copied to clipboard';

  @override
  String get deleteAccount => 'Delete Account';

  @override
  String get deleteAccountTitle => 'Delete Account?';

  @override
  String get deleteAccountWarning =>
      'This will permanently delete your account and all associated data, including saved stations, playlists, downloads, and subscriptions. This action cannot be undone.';

  @override
  String get deleteAccountConfirm => 'Delete My Account';

  @override
  String get deleteAccountCancel => 'Cancel';

  @override
  String get deleteAccountSuccess =>
      'Your account deletion request has been submitted';

  @override
  String get deleteAccountFailed =>
      'Could not submit account deletion. Please try again.';

  @override
  String get deleteAccountProcessing => 'Submitting deletion request…';

  @override
  String get signedOutSuccessfully => 'Signed out successfully';

  @override
  String get successfullySignedInWithGoogle =>
      'Successfully signed in with Google';

  @override
  String get googleSignInCancelledOrFailed =>
      'Google sign-in was cancelled or failed';

  @override
  String errorSigningInWithGoogle(String error) {
    return 'Error signing in with Google: $error';
  }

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
  String errorSigningInWithApple(String error) {
    return 'Error signing in with Apple: $error';
  }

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
  String get enterPasswordAgain => 'Enter password again';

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
  String get accountCreatedSuccessfully =>
      'Account created successfully! Please check your email for verification.';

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
  String get processingSubscription => 'Processing subscription...';

  @override
  String get userNotAuthenticated => 'User not authenticated';

  @override
  String errorLoadingChatHistory(String error) {
    return 'Error loading chat history: $error';
  }

  @override
  String get notSignedIn => 'Not signed in';

  @override
  String get user => 'User';

  @override
  String get userId => 'User ID';

  @override
  String get signOut => 'Sign Out';

  @override
  String get selectGenre => 'Select Genre';

  @override
  String get selectMood => 'Select Mood';

  @override
  String get moodHappy => 'Happy';

  @override
  String get moodSad => 'Sad';

  @override
  String get moodEnergetic => 'Energetic';

  @override
  String get moodRomantic => 'Romantic';

  @override
  String get moodChill => 'Chill';

  @override
  String get moodMelancholic => 'Melancholic';

  @override
  String get moodUplifting => 'Uplifting';

  @override
  String get moodDark => 'Dark';

  @override
  String get moodPeaceful => 'Peaceful';

  @override
  String get moodIntense => 'Intense';

  @override
  String get moodDreamy => 'Dreamy';

  @override
  String get moodNostalgic => 'Nostalgic';

  @override
  String get tabHome => 'Home';

  @override
  String get tabSearch => 'Search';

  @override
  String get tabPlaylist => 'Playlist';

  @override
  String get settingsStreamingQuality => 'Streaming quality';

  @override
  String get settingsQualityStandard => 'Standard';

  @override
  String get settingsQualityHigh => 'High';

  @override
  String get settingsCarModeDefault => 'Car mode by default';

  @override
  String get tabCreate => 'Create';

  @override
  String get tabExplore => 'Explore';

  @override
  String get tabLibrary => 'Library';

  @override
  String get pressAgainToExit => 'Press back again to exit';

  @override
  String get exploreRecentPublicTitle => 'New Shows';

  @override
  String get hotPlaylists => 'Hot Playlists';

  @override
  String get topArtists => 'Top Podcasters';

  @override
  String get newReleases => 'New Episodes';

  @override
  String explorePlaysCount(int count) {
    return '$count plays';
  }

  @override
  String get readyToStartHeadline => 'Live radio & podcasts worldwide';

  @override
  String readyToStartLegalText(String appName) {
    return 'By tapping next, you are agreeing to $appName Terms of Use & Privacy Policy.';
  }

  @override
  String get communityCollections => 'Community Collections';

  @override
  String get communityCollectionsDesc => 'Created by our community';

  @override
  String get trending => 'Trending';

  @override
  String get popularThisWeek => 'Popular This Week';

  @override
  String get paywallUnlockLine1 => 'Débloquer';

  @override
  String get paywallUnlockLine2 => 'Accès VIP';

  @override
  String paywallHeadline(String appName) {
    return 'Watch without limits with $appName';
  }

  @override
  String get paywallSocialProof => 'Over 80% of viewers choose this plan';

  @override
  String get paywallContinue => 'Continue';

  @override
  String paywallPerWeek(String price) {
    return '$price per week';
  }

  @override
  String get paywallPerWeekLabel => 'per week';

  @override
  String get paywallFeatureCreateMusic => 'Épisodes illimités';

  @override
  String get paywallFeatureIdeasToSongs => 'Sans publicité';

  @override
  String get paywallFeatureYourLyrics => 'Séries réservées aux VIP';

  @override
  String get paywallFeatureNoAds => 'Streaming HD';

  @override
  String get paywallWhatAreSongs => 'Help?';

  @override
  String get paywallHelpTitle => 'What\'s in VIP';

  @override
  String get paywallHelpFeature1 => 'Watch every episode, no coins needed';

  @override
  String get paywallHelpFeature2 => 'Exclusive VIP-only series and premieres';

  @override
  String get paywallHelpFeature3 => 'Ad-free, HD streaming';

  @override
  String get paywallHelpFeature4 => 'Ad-free streaming in HD quality';

  @override
  String get paywallHelpGotIt => 'Got it';

  @override
  String get paywallPlanYearly => 'Yearly';

  @override
  String get paywallPlanMonthly => 'Monthly';

  @override
  String get paywallPlanWeekly => 'Weekly';

  @override
  String paywallBillingYear(String price) {
    return '$price/Year';
  }

  @override
  String paywallBillingJustYear(String price) {
    return 'just $price/year';
  }

  @override
  String paywallBillingJustMonth(String price) {
    return 'just $price/month';
  }

  @override
  String paywallBillingWeek(String price) {
    return '$price/Week';
  }

  @override
  String paywallSavePercent(int percent) {
    return 'Save $percent%';
  }

  @override
  String get paywallCancelAnytime => 'Cancel Anytime, Auto Renewable';

  @override
  String get paywallSubscribe => 'Subscribe';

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
  String get paywallEmptyTitle => 'No plans available right now';

  @override
  String get paywallEmptyBody => 'Nothing is for sale at the moment.';

  @override
  String get paywallPurchaseFailed =>
      'Purchase didn\'t complete. Please try again.';

  @override
  String get paywallRestoreSuccess => 'Purchases restored. Pro is active.';

  @override
  String get paywallRestoreNone => 'No active subscription found to restore.';

  @override
  String get paywallRestoreFailed =>
      'Restore didn\'t complete. Please try again.';

  @override
  String get paywallClose => 'Close';

  @override
  String get topUpBuy => 'Buy';

  @override
  String get paywallRetry => 'Retry';

  @override
  String get addCoverNameLabel => 'Preset name';

  @override
  String get addCoverNameHint => 'My morning news';

  @override
  String get addCoverUploadAudio => 'Paste stream URL';

  @override
  String get addCoverUploadImage => 'Upload logo';

  @override
  String get addCoverSave => 'Save preset';

  @override
  String get addCoverTermsLink => 'Terms of Use';

  @override
  String get cancel => 'Cancel';

  @override
  String get tabMyVideos => 'My Episodes';

  @override
  String get tabMyVoices => 'My Presets';

  @override
  String get noGeneratedVideos => 'Your downloaded episodes will appear here';

  @override
  String get createYourOwnVoice => 'Create Your Preset';

  @override
  String get noSavedVoices => 'Your saved presets will appear here';

  @override
  String get settingsFaqDialogTitle => 'Frequently asked questions';

  @override
  String get playerTutorialRow => 'Player tutorial';

  @override
  String get playerTutorialReplayHint =>
      'The gesture tutorial will play next time you open the player.';

  @override
  String get settingsFaqQ1 => 'What\'s included in the Free plan?';

  @override
  String get settingsFaqA1 =>
      'Le plan gratuit vous permet de parcourir des dramas courts, d\'enregistrer des favoris et de regarder en qualité standard. Passez à Pro pour un visionnage sans publicité, des téléchargements hors ligne et des séries exclusives VIP.';

  @override
  String get settingsFaqQ2 => 'What does Pro include?';

  @override
  String get settingsFaqA2 =>
      'Pro débloque le visionnage sans publicité, le téléchargement d\'épisodes hors ligne, les séries exclusives VIP, les flux en haute qualité et un espace illimité pour votre liste.';

  @override
  String get settingsFaqQ3 => 'Can I download podcasts for offline listening?';

  @override
  String get settingsFaqA3 =>
      'Yes. Pro subscribers can download podcast episodes for offline listening on Wi‑Fi or mobile data, depending on your settings.';

  @override
  String get settingsFaqQ4 => 'Can I listen to live radio worldwide?';

  @override
  String get settingsFaqA4 =>
      'Yes. Browse 100,000+ live radio stations by genre, country, and language. Save presets and jump back to your favorites anytime.';

  @override
  String get settingsFaqQ5 => 'What audio quality is available?';

  @override
  String get settingsFaqA5 =>
      'Free users get standard streaming quality. Pro includes high-quality streams for supported stations and podcasts.';

  @override
  String get settingsFaqQ6 => 'Can I cancel anytime?';

  @override
  String get settingsFaqA6 =>
      'Yes. You can cancel your subscription whenever you want. You\'ll keep Pro access until the end of your current billing period.';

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
  String get settingsFaqQ9 => 'How do podcast subscriptions work?';

  @override
  String get settingsFaqA9 =>
      'Subscribe to any podcast in one tap. New episodes appear in your library, and you can resume playback exactly where you left off.';

  @override
  String get settingsFaqQ10 => 'How do playlists and presets work?';

  @override
  String get settingsFaqA10 =>
      'Save radio stations as presets, build playlists, and keep your listening history synced across sessions so you can continue where you stopped.';

  @override
  String get settingsFaqQ11 => 'Which content is Pro-only?';

  @override
  String get settingsFaqA11 =>
      'Certaines séries exclusives VIP, les téléchargements hors ligne, le visionnage sans publicité et les flux en haute qualité nécessitent Pro. Les utilisateurs gratuits peuvent toujours explorer la plupart des dramas et épisodes.';

  @override
  String get proBudgetHelpTitle => 'Comment fonctionne Pro';

  @override
  String get proBudgetHelpBullet1 =>
      'Pro supprime les publicités de la lecture des épisodes et débloque les fonctions drama premium.';

  @override
  String get proBudgetHelpBullet2 =>
      'Votre liste, vos favoris et votre historique restent synchronisés dans l\'app.';

  @override
  String get proBudgetHelpBullet3 =>
      'Les téléchargements hors ligne vous permettent d\'enregistrer des épisodes et de les regarder sans connexion.';

  @override
  String get proBudgetHelpBullet4 =>
      'Tap the Pro badge anytime to view plans or restore your subscription.';

  @override
  String get proBudgetHelpGotIt => 'Got it';

  @override
  String get headerHelpChip => 'Help?';

  @override
  String get splashTagline => 'Microdrama';

  @override
  String get splashInitErrorTitle => 'Initialization Error';

  @override
  String get splashInitErrorMessage =>
      'Failed to initialize the app. Please check your permissions and try again.';

  @override
  String get searchVoicesHint => 'Search presets…';

  @override
  String get yourVoices => 'Your presets';

  @override
  String get noVoicesYet => 'No presets yet';

  @override
  String get categoryOther => 'Other';

  @override
  String get signInToAddCoverVoice => 'Please sign in to save a preset';

  @override
  String get noVideoCreditsRemaining =>
      'No download credits remaining. Upgrade to Pro to continue.';

  @override
  String get notAuthenticated => 'Not authenticated';

  @override
  String get noPreviewForVoice => 'No preview available for this preset';

  @override
  String get genderMale => 'Male';

  @override
  String get genderFemale => 'Female';

  @override
  String get videoStatusCompleted => 'Completed';

  @override
  String get videoStatusGenerating => 'Downloading';

  @override
  String get videoStatusFailed => 'Failed';

  @override
  String get recordVoiceTitle => 'Name Preset';

  @override
  String get recordVoiceRerecord => 'Re-record';

  @override
  String get recordVoiceUseThis => 'Use This';

  @override
  String get recordVoiceMicRequired => 'Microphone access required';

  @override
  String get recordVoiceMicSettingsHint =>
      'Please enable microphone access\nin your device settings.';

  @override
  String get recordVoiceOpenSettings => 'Open Settings';

  @override
  String get recordVoiceRecording => 'Recording...';

  @override
  String get recordVoiceComplete => 'Recording complete';

  @override
  String get recordVoiceTapToStart => 'Tap to name your preset';

  @override
  String get recordVoicePlaying => 'Playing...';

  @override
  String get recordVoiceTapPreview => 'Tap to preview';

  @override
  String get recordVoiceTip1 => 'Speak clearly when naming';

  @override
  String get recordVoiceTip2 => 'Keep it short and memorable';

  @override
  String get recordVoiceTip3 => 'Use a quiet environment';

  @override
  String get uploadFile => 'Upload File';

  @override
  String get recordVoiceButton => 'Record Name';

  @override
  String get coverVoiceAdded => 'Preset saved';

  @override
  String audioFileMaxSize(int size) {
    return 'Audio file must be less than ${size}MB';
  }

  @override
  String imageFileMaxSize(int size) {
    return 'Image file must be less than ${size}MB';
  }

  @override
  String get addYourOwnVoice => 'Add your\nown preset';

  @override
  String maxFileSizeHint(int size) {
    return 'Max ${size}MB';
  }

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
  String get topUpSheetTitle => 'Top-ups';

  @override
  String topUpBalanceHint(int count) {
    return 'Solde : $count pièces';
  }

  @override
  String topUpPerCredit(String price) {
    return '$price / credit';
  }

  @override
  String get topUpTierSmall => 'Small';

  @override
  String get topUpTierMedium => 'Medium';

  @override
  String get topUpTierLarge => 'Large';

  @override
  String get topUpRecommended => 'RECOMMENDED';

  @override
  String get topUpBestValue => 'BEST VALUE';

  @override
  String get topUpCreditsLabel => 'credits';

  @override
  String topUpExtraCredits(int count) {
    return '$count credits';
  }

  @override
  String get topUpSelectPack => 'Select a pack';

  @override
  String get topUpNoPacksInSize => 'No packs in this size';

  @override
  String get topUpProductsNotConfigured =>
      'Top-up products are not configured. Add topup_product_ids in Remote Config.';

  @override
  String get topUpProductsLoadFailed =>
      'Could not load top-up products. Check RevenueCat + store IDs match Remote Config.';

  @override
  String get topUpPurchaseSetupFailed =>
      'Purchase setup failed. Please try again.';

  @override
  String topUpPurchaseSuccess(int count) {
    return 'Top-up added! You now have $count credits.';
  }

  @override
  String topUpPurchaseFailed(String error) {
    return 'Purchase failed: $error';
  }

  @override
  String get topUpSignInRequired => 'Please sign in to purchase top-ups.';

  @override
  String proBudgetLongPressToast(int dailyLeft, int topUpLeft) {
    String _temp0 = intl.Intl.pluralLogic(
      dailyLeft,
      locale: localeName,
      other: '$dailyLeft free listens',
      one: '1 free listen',
    );
    String _temp1 = intl.Intl.pluralLogic(
      topUpLeft,
      locale: localeName,
      other: '$topUpLeft bonus listens',
      one: '1 bonus listen',
    );
    return 'You still have $_temp0 left today, and $_temp1 ready when you need them.';
  }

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
  String get languageSheetHint =>
      'The app text is in English and 中文. Other languages are saved for subtitles and dubbing.';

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
  String get loginGuestNote =>
      'Guest progress is saved on this device — link an account later to keep it.';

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
  String settingsAboutVersion(String build, String version) {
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
  String get settingsAutoplaySaveFailed => 'Could not save autoplay setting';

  @override
  String get settingsCacheClearFailed => 'Could not clear cache';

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
      'Could not open email. Please contact support@domain.com';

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
  String get arenaTitle => 'Arena';

  @override
  String get arenaTabOverall => 'Overall';

  @override
  String get arenaTabByCharacter => 'By Character';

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
  String get match3HowToPlay =>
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
  String get thiefNothingYet => 'Nothing yet.';

  @override
  String thiefBannerArrives(String mins) {
    return 'The Coin Thief arrives in $mins. Stay in the app.';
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
  String get discoverSearchDramas => 'Search dramas';

  @override
  String get discoverNothingHereYet => 'Nothing here yet';

  @override
  String get discoverGenreAll => 'All';

  @override
  String get discoverSortCatalogue => 'Catalogue';

  @override
  String get discoverSortMostWatched => 'Most watched';

  @override
  String get discoverSortNewest => 'Newest';

  @override
  String get discoverSortShortest => 'Shortest';

  @override
  String get discoverNothingInGenre => 'Nothing in this genre yet';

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
  String get discoverContinueWatching => 'Continue watching';

  @override
  String discoverMinutesLeft(int count) {
    return '$count min left';
  }

  @override
  String discoverSecondsLeft(int count) {
    return '$count s left';
  }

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
  String get playerCaptionBackground => 'Background';

  @override
  String get captionBgNone => 'None';

  @override
  String get captionBgLight => 'Light';

  @override
  String get captionBgDark => 'Dark';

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
  String playerInsufficientCoinsBody(int balance, int cost, int shortfall) {
    return 'You need $shortfall more coins to unlock this episode (cost: $cost · your balance: $balance). Daily check-ins, missions and the lucky wheel all pay out coins.';
  }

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
  String get playerOriginal => 'Original';

  @override
  String get playerPerkBonusCoins => 'Bonus coins';

  @override
  String get playerPerkHdQuality => 'Higher video quality';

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
  String get playerSubtitlesRail => 'CC';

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
      int coins, int current, int previous, int previousAgain) {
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
  String get profileUpgradeSubtitle => 'Unlimited episodes, ad-free, HD';

  @override
  String get profileVipMember => 'VIP MEMBER';

  @override
  String profileVipUntil(String date) {
    return 'VIP until $date';
  }

  @override
  String get rewardsAdUnavailable => 'Ad not available, try again later';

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
  String rewardsEventBanner(String multiplier, String name) {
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
  String rewardsTodayProgress(int cap, int claimed) {
    return '$claimed/$cap today';
  }

  @override
  String get rewardsTreasureChests => 'Treasure Chests';

  @override
  String get rewardsTreasureChestsSubtitle => 'Watch episodes to unlock chests';

  @override
  String rewardsWatchProgress(int block, int coins, int into) {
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
  String coinHistoryBalanceOnly(String balance) {
    return '• Balance: $balance';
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
  String missionsCoinsEarnedLine(int coins) {
    return '$coins coins from missions today';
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
  String get mission_d_worlds2_desc => 'Finish 1 episode in 2 worlds today.';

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
      'Purchase successful! Pro features unlocked.';

  @override
  String paywallPurchaseSaveError(String error) {
    return 'Purchase completed but error saving data: $error';
  }

  @override
  String get paywallContinueToApp => 'Continue to the app';

  @override
  String get featureListTitle => 'Pro Features';

  @override
  String get featureUnlimitedRecordingsTitle => 'Unlimited Recordings';

  @override
  String get featureUnlimitedRecordingsDesc =>
      'Record as much as you want without any time limits';

  @override
  String get featureCloudSyncTitle => 'Cloud Synchronization';

  @override
  String get featureCloudSyncDesc =>
      'Automatic backup and sync across all your devices';

  @override
  String get featureAudioProcessingTitle => 'Advanced Audio Processing';

  @override
  String get featureAudioProcessingDesc =>
      'Noise reduction, echo cancellation, and audio enhancement';

  @override
  String get featureExportFormatsTitle => 'Multiple Export Formats';

  @override
  String get featureExportFormatsDesc =>
      'Export to MP3, WAV, FLAC, and more professional formats';

  @override
  String get featureCustomCategoriesTitle => 'Custom Categories';

  @override
  String get featureCustomCategoriesDesc =>
      'Organize your recordings with unlimited custom categories';

  @override
  String get featureAutoBackupTitle => 'Auto-Backup';

  @override
  String get featureAutoBackupDesc => 'Automatic backup to prevent data loss';

  @override
  String get featurePrioritySupportTitle => 'Priority Support';

  @override
  String get featurePrioritySupportDesc =>
      'Get help faster with priority customer support';

  @override
  String get featureAdvancedAnalyticsTitle => 'Advanced Analytics';

  @override
  String get featureAdvancedAnalyticsDesc =>
      'Detailed insights about your recording patterns and usage';

  @override
  String get benefitsTitle => 'Why Choose Pro?';

  @override
  String get benefitProQualityTitle => 'Professional Quality';

  @override
  String get benefitProQualityDesc =>
      'Record studio-quality audio with advanced processing and noise reduction';

  @override
  String get benefitNeverLoseTitle => 'Never Lose Your Work';

  @override
  String get benefitNeverLoseDesc =>
      'Automatic cloud backup ensures your recordings are always safe';

  @override
  String get benefitWorkAnywhereTitle => 'Work Anywhere';

  @override
  String get benefitWorkAnywhereDesc =>
      'Access your recordings from any device with seamless synchronization';

  @override
  String get benefitSaveTimeTitle => 'Save Time & Money';

  @override
  String get benefitSaveTimeDesc =>
      'Professional features that would cost hundreds in separate tools';

  @override
  String get discountYearlyProPlan => 'YEARLY PRO PLAN';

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
  String get discountFeatureUnlimited => 'Unlimited music creation';

  @override
  String get discountFeatureVoices => 'All AI voices & styles';

  @override
  String get discountFeatureNoAds => 'No ads · Priority support';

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
  String get onboardingStartWatching => 'Start Watching';

  @override
  String get onboardingHeroThousandsOfDramas => 'Thousands of dramas';

  @override
  String get welcomeToHeroDrama => 'Welcome to HERO DRAMA!';

  @override
  String get paywallFeatureUnlockAll => 'Épisodes illimités';

  @override
  String get paywallFeatureAdFree => 'Sans publicité';

  @override
  String get paywallFeatureHdQuality => 'Streaming HD';

  @override
  String get paywallFeatureBonusCoins => 'Pièces bonus';

  @override
  String get paywallFeatureVipOnly => 'Séries réservées aux VIP';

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
}
