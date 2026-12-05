import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_it.dart';
import 'app_localizations_ja.dart';
import 'app_localizations_ko.dart';
import 'app_localizations_pt.dart';
import 'app_localizations_ru.dart';
import 'app_localizations_tr.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('de'),
    Locale('en'),
    Locale('es'),
    Locale('fr'),
    Locale('it'),
    Locale('ja'),
    Locale('ko'),
    Locale('pt'),
    Locale('ru'),
    Locale('tr'),
    Locale('zh')
  ];

  /// The title of the application
  ///
  /// In en, this message translates to:
  /// **'HERO DRAMA'**
  String get appTitle;

  /// Settings screen title
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// Language selection label
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// Language selection dialog title
  ///
  /// In en, this message translates to:
  /// **'Select Language'**
  String get selectLanguage;

  /// Success message when language is changed
  ///
  /// In en, this message translates to:
  /// **'Language changed to {languageName}'**
  String languageChanged(String languageName);

  /// Error message when language change fails
  ///
  /// In en, this message translates to:
  /// **'Failed to change language: {error}'**
  String failedToChangeLanguage(String error);

  /// Gallery selection label
  ///
  /// In en, this message translates to:
  /// **'Select from gallery'**
  String get selectFromGallery;

  /// Upload and edit button text
  ///
  /// In en, this message translates to:
  /// **'Upload and Edit'**
  String get uploadAndEdit;

  /// Error message when no image is selected
  ///
  /// In en, this message translates to:
  /// **'Please select an image first'**
  String get pleaseSelectImageFirst;

  /// Featured stations category title
  ///
  /// In en, this message translates to:
  /// **'Featured Stations'**
  String get featured;

  /// Pro subscription label
  ///
  /// In en, this message translates to:
  /// **'Pro'**
  String get pro;

  /// Switch to dark appearance; settings row label
  ///
  /// In en, this message translates to:
  /// **'Dark mode'**
  String get darkMode;

  /// Switch to light appearance; settings row label
  ///
  /// In en, this message translates to:
  /// **'Light mode'**
  String get lightMode;

  /// Reward task title: daily check-in
  ///
  /// In en, this message translates to:
  /// **'Daily Check-in'**
  String get rewardDailyCheckIn;

  /// Daily check-in reward amount line
  ///
  /// In en, this message translates to:
  /// **'✦ {amount} today'**
  String rewardDailyCheckInToday(int amount);

  /// Hint for next check-in reward
  ///
  /// In en, this message translates to:
  /// **'Check in tomorrow for ✦ {amount}'**
  String rewardDailyCheckInTomorrowHint(int amount);

  /// Reward task already completed state
  ///
  /// In en, this message translates to:
  /// **'Claimed'**
  String get rewardClaimed;

  /// Button to claim a daily check-in reward
  ///
  /// In en, this message translates to:
  /// **'Claim'**
  String get rewardClaim;

  /// Button to open the share sheet for share rewards
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get rewardShare;

  /// Toast when free reward credits are granted
  ///
  /// In en, this message translates to:
  /// **'+{count} perk'**
  String rewardCreditsEarned(int count);

  /// Toast when multiple free reward credits are granted
  ///
  /// In en, this message translates to:
  /// **'+{count} perks'**
  String rewardCreditsEarnedPlural(int count);

  /// Daily check-in already completed
  ///
  /// In en, this message translates to:
  /// **'Already claimed today'**
  String get rewardAlreadyClaimedToday;

  /// Share or invite reward limit reached
  ///
  /// In en, this message translates to:
  /// **'Limit reached for today'**
  String get rewardLimitReached;

  /// Generic Pro perks reward failure
  ///
  /// In en, this message translates to:
  /// **'Could not complete reward. Try again.'**
  String get rewardActionFailed;

  /// Reward task title: share to earn
  ///
  /// In en, this message translates to:
  /// **'Daily Share Creation'**
  String get rewardDailyShareCreation;

  /// Suffix for per-share reward line after gold amount
  ///
  /// In en, this message translates to:
  /// **' / share, max {maxShares}'**
  String rewardPerShareSuffix(int maxShares);

  /// Footer explaining share rewards progress
  ///
  /// In en, this message translates to:
  /// **'You can earn up to ✦ {maxPerDay} per day from sharing; you\'ve earned ✦ {earnedSoFar} so far.'**
  String rewardShareEarnedFooter(int maxPerDay, int earnedSoFar);

  /// Reward sheet button to open share flow
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get rewardView;

  /// Reward task title: invite friends
  ///
  /// In en, this message translates to:
  /// **'Invite New Friend'**
  String get rewardInviteNewFriend;

  /// Suffix after gold amount for invite rewards
  ///
  /// In en, this message translates to:
  /// **' / friend'**
  String get rewardPerFriendSuffix;

  /// Footer explaining invite limits and progress
  ///
  /// In en, this message translates to:
  /// **'You can invite up to {maxFriends} friends to earn Pro perks and have invited {invitedCount} so far.'**
  String rewardInviteFriendsFooter(int maxFriends, int invitedCount);

  /// Reward sheet button to invite friends
  ///
  /// In en, this message translates to:
  /// **'Invite'**
  String get rewardInvite;

  /// Profile card friends line until invites exist
  ///
  /// In en, this message translates to:
  /// **'{count} friends'**
  String settingsProfileFriendsPlaceholder(int count);

  /// Profile card subtitle encouraging upgrade
  ///
  /// In en, this message translates to:
  /// **'Unlimited episodes, ad-free & exclusive dramas'**
  String get settingsProfileUpgradeSubtitle;

  /// Profile card subtitle for Pro users
  ///
  /// In en, this message translates to:
  /// **'Unlimited episodes & ad-free unlocked'**
  String get settingsProfileProSubtitle;

  /// Profile card upgrade button
  ///
  /// In en, this message translates to:
  /// **'Upgrade'**
  String get settingsProfileUpgrade;

  /// Settings promo banner headline for free users
  ///
  /// In en, this message translates to:
  /// **'Go Pro'**
  String get settingsPromoBannerTitle;

  /// Settings promo banner headline for Pro users
  ///
  /// In en, this message translates to:
  /// **'VIP Member'**
  String get settingsProBannerTitle;

  /// Settings social links card header
  ///
  /// In en, this message translates to:
  /// **'Contact us'**
  String get settingsContactUs;

  /// Profile card sign-in CTA for guests
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get settingsProfileSignIn;

  /// Profile card invite button placeholder
  ///
  /// In en, this message translates to:
  /// **'Invite'**
  String get settingsProfileInvite;

  /// Label above weekly visit dots
  ///
  /// In en, this message translates to:
  /// **'Weekly streak'**
  String get weeklyStreakSectionTitle;

  /// Weekly streak gift button when week is complete
  ///
  /// In en, this message translates to:
  /// **'Claim'**
  String get weeklyStreakClaimGift;

  /// Weekly streak after gift collected
  ///
  /// In en, this message translates to:
  /// **'Claimed'**
  String get weeklyStreakClaimed;

  /// No description provided for @weeklyStreakDayMon.
  ///
  /// In en, this message translates to:
  /// **'Mon'**
  String get weeklyStreakDayMon;

  /// No description provided for @weeklyStreakDayTue.
  ///
  /// In en, this message translates to:
  /// **'Tue'**
  String get weeklyStreakDayTue;

  /// No description provided for @weeklyStreakDayWed.
  ///
  /// In en, this message translates to:
  /// **'Wed'**
  String get weeklyStreakDayWed;

  /// No description provided for @weeklyStreakDayThu.
  ///
  /// In en, this message translates to:
  /// **'Thu'**
  String get weeklyStreakDayThu;

  /// No description provided for @weeklyStreakDayFri.
  ///
  /// In en, this message translates to:
  /// **'Fri'**
  String get weeklyStreakDayFri;

  /// No description provided for @weeklyStreakDaySat.
  ///
  /// In en, this message translates to:
  /// **'Sat'**
  String get weeklyStreakDaySat;

  /// No description provided for @weeklyStreakDaySun.
  ///
  /// In en, this message translates to:
  /// **'Sun'**
  String get weeklyStreakDaySun;

  /// Dialog title for 7-day reward
  ///
  /// In en, this message translates to:
  /// **'Weekly gift'**
  String get weeklyStreakModalTitle;

  /// Dialog body when streak complete
  ///
  /// In en, this message translates to:
  /// **'You visited every day this week!'**
  String get weeklyStreakModalBody;

  /// Dialog reward line
  ///
  /// In en, this message translates to:
  /// **'+{count} free perks'**
  String weeklyStreakModalReward(int count);

  /// Dialog footnote for weekly gift
  ///
  /// In en, this message translates to:
  /// **'Added to your Pro perk balance.'**
  String get weeklyStreakModalFootnote;

  /// Confirm claim button
  ///
  /// In en, this message translates to:
  /// **'Collect perks'**
  String get weeklyStreakCollect;

  /// Claim in progress
  ///
  /// In en, this message translates to:
  /// **'Collecting…'**
  String get weeklyStreakCollecting;

  /// Toast after successful claim
  ///
  /// In en, this message translates to:
  /// **'{count} free perks added!'**
  String weeklyStreakSuccess(int count);

  /// Claim error toast
  ///
  /// In en, this message translates to:
  /// **'Could not claim reward. Try again later.'**
  String get weeklyStreakClaimFailed;

  /// When RPC fails or is not deployed
  ///
  /// In en, this message translates to:
  /// **'Weekly reward unavailable.'**
  String get weeklyStreakUnavailable;

  /// Notification reminder label
  ///
  /// In en, this message translates to:
  /// **'Reminder'**
  String get reminder;

  /// Notifications toggle label
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// Toast when notifications are enabled
  ///
  /// In en, this message translates to:
  /// **'Notifications enabled'**
  String get notificationsEnabled;

  /// Toast when notifications are disabled
  ///
  /// In en, this message translates to:
  /// **'Notifications are disabled. You can enable them in your device settings.'**
  String get notificationsDisabled;

  /// Short label when notifications are disabled
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get notificationsDisabledShort;

  /// Subtitle in notification settings bottom sheet
  ///
  /// In en, this message translates to:
  /// **'Manage your push notification preferences'**
  String get notificationSettingsDescription;

  /// Label for push notifications toggle
  ///
  /// In en, this message translates to:
  /// **'Push Notifications'**
  String get pushNotifications;

  /// Redeem code menu item
  ///
  /// In en, this message translates to:
  /// **'Redeem Code'**
  String get redeemCode;

  /// Rate us menu item
  ///
  /// In en, this message translates to:
  /// **'Rate Us'**
  String get rateUs;

  /// Support menu item
  ///
  /// In en, this message translates to:
  /// **'Support'**
  String get support;

  /// Restore purchase menu item
  ///
  /// In en, this message translates to:
  /// **'Restore Purchase'**
  String get restorePurchase;

  /// Chat history menu item
  ///
  /// In en, this message translates to:
  /// **'Chat History'**
  String get chatHistory;

  /// Terms of use menu item
  ///
  /// In en, this message translates to:
  /// **'Terms of Use'**
  String get termsOfUse;

  /// Privacy policy menu item
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get privacyPolicy;

  /// Settings link label for Instagram
  ///
  /// In en, this message translates to:
  /// **'Follow us on Instagram'**
  String get followUsOnInstagram;

  /// Settings link label for Facebook
  ///
  /// In en, this message translates to:
  /// **'Follow us on Facebook'**
  String get followUsOnFacebook;

  /// Settings link label for X (Twitter)
  ///
  /// In en, this message translates to:
  /// **'Follow us on X'**
  String get followUsOnX;

  /// Settings link label for TikTok
  ///
  /// In en, this message translates to:
  /// **'Follow us on TikTok'**
  String get followUsOnTiktok;

  /// Splash screen initialization message
  ///
  /// In en, this message translates to:
  /// **'Initializing services...'**
  String get initializingServices;

  /// Splash screen configuration loading message
  ///
  /// In en, this message translates to:
  /// **'Loading configuration...'**
  String get loadingConfiguration;

  /// Splash screen ready message
  ///
  /// In en, this message translates to:
  /// **'Ready!'**
  String get ready;

  /// Retry button text
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// Photo selection screen title
  ///
  /// In en, this message translates to:
  /// **'Select Photo'**
  String get selectPhoto;

  /// Take photo button label
  ///
  /// In en, this message translates to:
  /// **'Take a picture'**
  String get takeAPicture;

  /// Recently used photos section title
  ///
  /// In en, this message translates to:
  /// **'Recently Used'**
  String get recentlyUsed;

  /// Upload from gallery section title
  ///
  /// In en, this message translates to:
  /// **'Upload from Gallery'**
  String get uploadFromGallery;

  /// Continue button text
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueButton;

  /// Input prompt hint text
  ///
  /// In en, this message translates to:
  /// **'Describe what you want'**
  String get describeWhatYouWant;

  /// Example hint text for input prompt field
  ///
  /// In en, this message translates to:
  /// **'e.g., \"Make it brighter\" or \"Remove the background\"'**
  String get inputPromptHintExample;

  /// Help message for manual prompt mode
  ///
  /// In en, this message translates to:
  /// **'Write your prompt to edit this image'**
  String get writeYourPromptToEditThisImage;

  /// User message text when image is uploaded
  ///
  /// In en, this message translates to:
  /// **'Uploaded Image'**
  String get uploadedImage;

  /// Error message when loading chat fails
  ///
  /// In en, this message translates to:
  /// **'Error loading chat: {error}'**
  String errorLoadingChat(String error);

  /// Success message when chat is deleted
  ///
  /// In en, this message translates to:
  /// **'Chat deleted'**
  String get chatDeleted;

  /// Error message when deleting chat fails
  ///
  /// In en, this message translates to:
  /// **'Error deleting chat: {error}'**
  String errorDeletingChat(String error);

  /// Empty state message when no chat history
  ///
  /// In en, this message translates to:
  /// **'No chat history'**
  String get noChatHistory;

  /// Empty state subtitle for chat history
  ///
  /// In en, this message translates to:
  /// **'Your chat conversations will appear here'**
  String get yourChatConversationsWillAppearHere;

  /// Message count text
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{no messages} =1{1 message} other{{count} messages}}'**
  String messages(num count);

  /// Time ago text for just now
  ///
  /// In en, this message translates to:
  /// **'Just now'**
  String get justNow;

  /// Time ago text for minutes
  ///
  /// In en, this message translates to:
  /// **'{minutes}m ago'**
  String minutesAgo(int minutes);

  /// Time ago text for hours
  ///
  /// In en, this message translates to:
  /// **'{hours}h ago'**
  String hoursAgo(int hours);

  /// Time ago text for yesterday
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get yesterday;

  /// Time ago text for days
  ///
  /// In en, this message translates to:
  /// **'{days}d ago'**
  String daysAgo(int days);

  /// Auth card title
  ///
  /// In en, this message translates to:
  /// **'Sign In / Sign Up'**
  String get signInSignUp;

  /// Settings sign-in bottom sheet primary button
  ///
  /// In en, this message translates to:
  /// **'Continue with Google'**
  String get continueWithGoogle;

  /// Settings sign-in bottom sheet Apple button
  ///
  /// In en, this message translates to:
  /// **'Continue with Apple'**
  String get continueWithApple;

  /// Settings sign-in bottom sheet email button
  ///
  /// In en, this message translates to:
  /// **'Continue with Email'**
  String get continueWithEmail;

  /// Auth card subtitle
  ///
  /// In en, this message translates to:
  /// **'Save your edits and sync across devices'**
  String get saveYourEditsAndSyncAcrossDevices;

  /// Success message when user ID is copied
  ///
  /// In en, this message translates to:
  /// **'User ID copied to clipboard'**
  String get userIdCopiedToClipboard;

  /// Delete account button label
  ///
  /// In en, this message translates to:
  /// **'Delete Account'**
  String get deleteAccount;

  /// Delete account confirmation dialog title
  ///
  /// In en, this message translates to:
  /// **'Delete Account?'**
  String get deleteAccountTitle;

  /// Delete account confirmation warning message
  ///
  /// In en, this message translates to:
  /// **'This will permanently delete your account and all associated data, including your watch history, favorites, progress, coins and profile. An active store subscription is not cancelled automatically. This action cannot be undone.'**
  String get deleteAccountWarning;

  /// Confirm delete account button
  ///
  /// In en, this message translates to:
  /// **'Delete My Account'**
  String get deleteAccountConfirm;

  /// Cancel delete account button
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get deleteAccountCancel;

  /// Success message after account deletion request
  ///
  /// In en, this message translates to:
  /// **'Your account deletion request has been submitted'**
  String get deleteAccountSuccess;

  /// Error message when account deletion fails
  ///
  /// In en, this message translates to:
  /// **'Could not submit account deletion. Please try again.'**
  String get deleteAccountFailed;

  /// Loading message while deleting account
  ///
  /// In en, this message translates to:
  /// **'Submitting deletion request…'**
  String get deleteAccountProcessing;

  /// Success message when user signs out
  ///
  /// In en, this message translates to:
  /// **'Signed out successfully'**
  String get signedOutSuccessfully;

  /// Success message for Google sign in
  ///
  /// In en, this message translates to:
  /// **'Successfully signed in with Google'**
  String get successfullySignedInWithGoogle;

  /// Error message for Google sign in failure
  ///
  /// In en, this message translates to:
  /// **'Google sign-in was cancelled or failed'**
  String get googleSignInCancelledOrFailed;

  /// Error message for Google sign in error
  ///
  /// In en, this message translates to:
  /// **'Error signing in with Google: {error}'**
  String errorSigningInWithGoogle(String error);

  /// Error message when Apple sign in is not available
  ///
  /// In en, this message translates to:
  /// **'Apple Sign-In is only available on iOS and macOS'**
  String get appleSignInOnlyAvailableOnIOS;

  /// Success message for Apple sign in
  ///
  /// In en, this message translates to:
  /// **'Successfully signed in with Apple'**
  String get successfullySignedInWithApple;

  /// Error message for Apple sign in failure
  ///
  /// In en, this message translates to:
  /// **'Apple sign-in was cancelled or failed'**
  String get appleSignInCancelledOrFailed;

  /// Error message for Apple sign in error
  ///
  /// In en, this message translates to:
  /// **'Error signing in with Apple: {error}'**
  String errorSigningInWithApple(String error);

  /// Email auth bottom sheet title
  ///
  /// In en, this message translates to:
  /// **'Email Authentication'**
  String get emailAuthentication;

  /// Email auth bottom sheet subtitle
  ///
  /// In en, this message translates to:
  /// **'Sign in or create a new account'**
  String get signInOrCreateNewAccount;

  /// Sign in tab label
  ///
  /// In en, this message translates to:
  /// **'Sign In'**
  String get signIn;

  /// Register tab label
  ///
  /// In en, this message translates to:
  /// **'Register'**
  String get register;

  /// Email field label
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// Email field hint
  ///
  /// In en, this message translates to:
  /// **'Enter your email'**
  String get enterYourEmail;

  /// Email validation error
  ///
  /// In en, this message translates to:
  /// **'Please enter your email'**
  String get pleaseEnterYourEmail;

  /// Email format validation error
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid email'**
  String get pleaseEnterValidEmail;

  /// Password field label
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// Password field hint
  ///
  /// In en, this message translates to:
  /// **'Enter your password'**
  String get enterYourPassword;

  /// Password validation error
  ///
  /// In en, this message translates to:
  /// **'Please enter your password'**
  String get pleaseEnterYourPassword;

  /// Password length validation error
  ///
  /// In en, this message translates to:
  /// **'Password must be at least 6 characters'**
  String get passwordMustBeAtLeast6Characters;

  /// Confirm password field label
  ///
  /// In en, this message translates to:
  /// **'Confirm Password'**
  String get confirmPassword;

  /// Confirm password field hint
  ///
  /// In en, this message translates to:
  /// **'Enter password again'**
  String get enterPasswordAgain;

  /// Password field hint for registration
  ///
  /// In en, this message translates to:
  /// **'Create a password'**
  String get createAPassword;

  /// Confirm password field hint for registration
  ///
  /// In en, this message translates to:
  /// **'Re-enter your password'**
  String get reEnterYourPassword;

  /// Password validation error for registration
  ///
  /// In en, this message translates to:
  /// **'Please enter a password'**
  String get pleaseEnterAPassword;

  /// Password mismatch validation error
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match'**
  String get passwordsDoNotMatch;

  /// Forgot password link text
  ///
  /// In en, this message translates to:
  /// **'Forgot Password?'**
  String get forgotPassword;

  /// Success message for email sign in
  ///
  /// In en, this message translates to:
  /// **'Successfully signed in'**
  String get successfullySignedIn;

  /// Error message for sign in failure
  ///
  /// In en, this message translates to:
  /// **'Sign in failed. Please check your email and password.'**
  String get signInFailed;

  /// Generic error message
  ///
  /// In en, this message translates to:
  /// **'Error: {error}'**
  String error(String error);

  /// Success message for account creation
  ///
  /// In en, this message translates to:
  /// **'Account created successfully! Please check your email for verification.'**
  String get accountCreatedSuccessfully;

  /// Error message for registration failure
  ///
  /// In en, this message translates to:
  /// **'Registration failed. Please try again.'**
  String get registrationFailed;

  /// Email validation error for password reset
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid email address'**
  String get pleaseEnterValidEmailAddress;

  /// Success message for password reset email
  ///
  /// In en, this message translates to:
  /// **'Password reset email sent! Please check your inbox.'**
  String get passwordResetEmailSent;

  /// Error message for password reset email failure
  ///
  /// In en, this message translates to:
  /// **'Failed to send password reset email. Please try again.'**
  String get failedToSendPasswordResetEmail;

  /// Get started button text
  ///
  /// In en, this message translates to:
  /// **'Get Started'**
  String get getStarted;

  /// Terms acceptance text prefix
  ///
  /// In en, this message translates to:
  /// **'By continuing, you accept our '**
  String get byContinuingYouAcceptOur;

  /// Terms of service link text
  ///
  /// In en, this message translates to:
  /// **'Terms of Service'**
  String get termsOfService;

  /// Terms acceptance text middle
  ///
  /// In en, this message translates to:
  /// **' and acknowledge\nreceipt of our '**
  String get andAcknowledgeReceiptOfOur;

  /// Privacy consent screen title
  ///
  /// In en, this message translates to:
  /// **'Customize your experience'**
  String get customizeYourExperience;

  /// Privacy consent screen main description
  ///
  /// In en, this message translates to:
  /// **'We use tracking technologies that either are essential for the app to function correctly or are used to produce aggregated statistics. With your consent, we and our third-party partners will also use tracking technologies to improve the in-app experience, and to provide you with personalized services and targeted advertising. To give your consent, tap Accept All and Continue.'**
  String get privacyConsentDescription;

  /// Privacy consent screen alternative description
  ///
  /// In en, this message translates to:
  /// **'Alternatively, you can customize your privacy settings by tapping Customize Preferences, or by going to Privacy Settings at any time. If you don\'t want us to use non-technical tracking technologies, tap Refuse.'**
  String get privacyConsentAlternative;

  /// Privacy policy link prefix
  ///
  /// In en, this message translates to:
  /// **'For more information about how we process your personal data through tracking technologies, take a look at our '**
  String get forMoreInformationAboutHowWeProcess;

  /// Accept all button text
  ///
  /// In en, this message translates to:
  /// **'Accept All and Continue'**
  String get acceptAllAndContinue;

  /// Refuse button text
  ///
  /// In en, this message translates to:
  /// **'Refuse'**
  String get refuse;

  /// Customize preferences link text
  ///
  /// In en, this message translates to:
  /// **'Customize Preferences'**
  String get customizePreferences;

  /// Subscription processing message
  ///
  /// In en, this message translates to:
  /// **'Processing subscription...'**
  String get processingSubscription;

  /// Error message when user is not authenticated
  ///
  /// In en, this message translates to:
  /// **'User not authenticated'**
  String get userNotAuthenticated;

  /// Error message when loading chat history fails
  ///
  /// In en, this message translates to:
  /// **'Error loading chat history: {error}'**
  String errorLoadingChatHistory(String error);

  /// Text shown when user is not signed in
  ///
  /// In en, this message translates to:
  /// **'Not signed in'**
  String get notSignedIn;

  /// Default user display name
  ///
  /// In en, this message translates to:
  /// **'User'**
  String get user;

  /// User ID label
  ///
  /// In en, this message translates to:
  /// **'User ID'**
  String get userId;

  /// Sign out button text
  ///
  /// In en, this message translates to:
  /// **'Sign Out'**
  String get signOut;

  /// Label for genre selection section
  ///
  /// In en, this message translates to:
  /// **'Select Genre'**
  String get selectGenre;

  /// Label for mood selection section
  ///
  /// In en, this message translates to:
  /// **'Select Mood'**
  String get selectMood;

  /// Happy mood label
  ///
  /// In en, this message translates to:
  /// **'Happy'**
  String get moodHappy;

  /// Sad mood label
  ///
  /// In en, this message translates to:
  /// **'Sad'**
  String get moodSad;

  /// Energetic mood label
  ///
  /// In en, this message translates to:
  /// **'Energetic'**
  String get moodEnergetic;

  /// Romantic mood label
  ///
  /// In en, this message translates to:
  /// **'Romantic'**
  String get moodRomantic;

  /// Chill mood label
  ///
  /// In en, this message translates to:
  /// **'Chill'**
  String get moodChill;

  /// Melancholic mood label
  ///
  /// In en, this message translates to:
  /// **'Melancholic'**
  String get moodMelancholic;

  /// Uplifting mood label
  ///
  /// In en, this message translates to:
  /// **'Uplifting'**
  String get moodUplifting;

  /// Dark mood label
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get moodDark;

  /// Peaceful mood label
  ///
  /// In en, this message translates to:
  /// **'Peaceful'**
  String get moodPeaceful;

  /// Intense mood label
  ///
  /// In en, this message translates to:
  /// **'Intense'**
  String get moodIntense;

  /// Dreamy mood label
  ///
  /// In en, this message translates to:
  /// **'Dreamy'**
  String get moodDreamy;

  /// Nostalgic mood label
  ///
  /// In en, this message translates to:
  /// **'Nostalgic'**
  String get moodNostalgic;

  /// Home tab label
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get tabHome;

  /// Search tab label
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get tabSearch;

  /// Playlist tab label
  ///
  /// In en, this message translates to:
  /// **'Playlist'**
  String get tabPlaylist;

  /// Settings row for audio stream quality
  ///
  /// In en, this message translates to:
  /// **'Streaming quality'**
  String get settingsStreamingQuality;

  /// Standard streaming quality label
  ///
  /// In en, this message translates to:
  /// **'Standard'**
  String get settingsQualityStandard;

  /// High streaming quality label (Pro)
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get settingsQualityHigh;

  /// Settings toggle for default car mode
  ///
  /// In en, this message translates to:
  /// **'Car mode by default'**
  String get settingsCarModeDefault;

  /// Main tab label for Create
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get tabCreate;

  /// Main tab label for Explore
  ///
  /// In en, this message translates to:
  /// **'Explore'**
  String get tabExplore;

  /// Main tab label for Library
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get tabLibrary;

  /// Android back hint on Create tab before closing the app
  ///
  /// In en, this message translates to:
  /// **'Press back again to exit'**
  String get pressAgainToExit;

  /// Section title above public recent dramas on Explore
  ///
  /// In en, this message translates to:
  /// **'New Shows'**
  String get exploreRecentPublicTitle;

  /// Section title for explore category carousel
  ///
  /// In en, this message translates to:
  /// **'Hot Playlists'**
  String get hotPlaylists;

  /// Section title for top creators on Explore
  ///
  /// In en, this message translates to:
  /// **'Top Podcasters'**
  String get topArtists;

  /// Section title for newest public dramas on Explore
  ///
  /// In en, this message translates to:
  /// **'New Episodes'**
  String get newReleases;

  /// Play count label on Explore lists
  ///
  /// In en, this message translates to:
  /// **'{count} plays'**
  String explorePlaysCount(int count);

  /// Ready to Start screen headline
  ///
  /// In en, this message translates to:
  /// **'Live radio & podcasts worldwide'**
  String get readyToStartHeadline;

  /// Legal disclaimer on Ready to Start screen
  ///
  /// In en, this message translates to:
  /// **'By tapping next, you are agreeing to {appName} Terms of Use & Privacy Policy.'**
  String readyToStartLegalText(String appName);

  /// Section title for community playlist cards
  ///
  /// In en, this message translates to:
  /// **'Community Collections'**
  String get communityCollections;

  /// Subtitle for community playlist section
  ///
  /// In en, this message translates to:
  /// **'Created by our community'**
  String get communityCollectionsDesc;

  /// Section title for trending dramas
  ///
  /// In en, this message translates to:
  /// **'Trending'**
  String get trending;

  /// Section title for popular dramas column
  ///
  /// In en, this message translates to:
  /// **'Popular This Week'**
  String get popularThisWeek;

  /// Paywall headline first line
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get paywallUnlockLine1;

  /// Paywall headline second line
  ///
  /// In en, this message translates to:
  /// **'VIP Access'**
  String get paywallUnlockLine2;

  /// Paywall main headline with app name
  ///
  /// In en, this message translates to:
  /// **'Watch without limits with {appName}'**
  String paywallHeadline(String appName);

  /// Social proof pill above annual plan on paywall
  ///
  /// In en, this message translates to:
  /// **'Over 80% of viewers choose this plan'**
  String get paywallSocialProof;

  /// Primary paywall CTA button label
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get paywallContinue;

  /// Annual plan per-week price breakdown
  ///
  /// In en, this message translates to:
  /// **'{price} per week'**
  String paywallPerWeek(String price);

  /// Second line under weekly price on plan cards
  ///
  /// In en, this message translates to:
  /// **'per week'**
  String get paywallPerWeekLabel;

  /// No description provided for @paywallFeatureCreateMusic.
  ///
  /// In en, this message translates to:
  /// **'Unlimited episodes'**
  String get paywallFeatureCreateMusic;

  /// No description provided for @paywallFeatureIdeasToSongs.
  ///
  /// In en, this message translates to:
  /// **'Ad-free watching'**
  String get paywallFeatureIdeasToSongs;

  /// No description provided for @paywallFeatureYourLyrics.
  ///
  /// In en, this message translates to:
  /// **'VIP-only dramas'**
  String get paywallFeatureYourLyrics;

  /// No description provided for @paywallFeatureNoAds.
  ///
  /// In en, this message translates to:
  /// **'HD streaming'**
  String get paywallFeatureNoAds;

  /// Chip that opens Pro help dialog on paywall
  ///
  /// In en, this message translates to:
  /// **'Help?'**
  String get paywallWhatAreSongs;

  /// Title for Pro help dialog on paywall
  ///
  /// In en, this message translates to:
  /// **'What\'s in VIP'**
  String get paywallHelpTitle;

  /// No description provided for @paywallHelpFeature1.
  ///
  /// In en, this message translates to:
  /// **'Watch every episode, no coins needed'**
  String get paywallHelpFeature1;

  /// No description provided for @paywallHelpFeature2.
  ///
  /// In en, this message translates to:
  /// **'Exclusive VIP-only series and premieres'**
  String get paywallHelpFeature2;

  /// No description provided for @paywallHelpFeature3.
  ///
  /// In en, this message translates to:
  /// **'Ad-free, HD streaming'**
  String get paywallHelpFeature3;

  /// No description provided for @paywallHelpFeature4.
  ///
  /// In en, this message translates to:
  /// **'Ad-free streaming in HD quality'**
  String get paywallHelpFeature4;

  /// Dismiss button for Pro help dialog
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get paywallHelpGotIt;

  /// No description provided for @paywallPlanYearly.
  ///
  /// In en, this message translates to:
  /// **'Yearly'**
  String get paywallPlanYearly;

  /// No description provided for @paywallPlanMonthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get paywallPlanMonthly;

  /// No description provided for @paywallPlanWeekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get paywallPlanWeekly;

  /// No description provided for @paywallBillingYear.
  ///
  /// In en, this message translates to:
  /// **'{price}/Year'**
  String paywallBillingYear(String price);

  /// Annual plan subtitle on left side of plan card
  ///
  /// In en, this message translates to:
  /// **'just {price}/year'**
  String paywallBillingJustYear(String price);

  /// Monthly plan subtitle on left side of plan card
  ///
  /// In en, this message translates to:
  /// **'just {price}/month'**
  String paywallBillingJustMonth(String price);

  /// No description provided for @paywallBillingWeek.
  ///
  /// In en, this message translates to:
  /// **'{price}/Week'**
  String paywallBillingWeek(String price);

  /// No description provided for @paywallSavePercent.
  ///
  /// In en, this message translates to:
  /// **'Save {percent}%'**
  String paywallSavePercent(int percent);

  /// No description provided for @paywallCancelAnytime.
  ///
  /// In en, this message translates to:
  /// **'Cancel Anytime, Auto Renewable'**
  String get paywallCancelAnytime;

  /// No description provided for @paywallSubscribe.
  ///
  /// In en, this message translates to:
  /// **'Subscribe'**
  String get paywallSubscribe;

  /// No description provided for @paywallTerms.
  ///
  /// In en, this message translates to:
  /// **'Terms of Use'**
  String get paywallTerms;

  /// No description provided for @paywallPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get paywallPrivacy;

  /// No description provided for @paywallRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore Purchase'**
  String get paywallRestore;

  /// No description provided for @paywallGotIt.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get paywallGotIt;

  /// No description provided for @paywallNoPackages.
  ///
  /// In en, this message translates to:
  /// **'No subscription packages available.'**
  String get paywallNoPackages;

  /// No description provided for @paywallEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No plans available right now'**
  String get paywallEmptyTitle;

  /// No description provided for @paywallEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Nothing is for sale at the moment.'**
  String get paywallEmptyBody;

  /// No description provided for @paywallPurchaseFailed.
  ///
  /// In en, this message translates to:
  /// **'Purchase didn\'t complete. Please try again.'**
  String get paywallPurchaseFailed;

  /// No description provided for @paywallRestoreSuccess.
  ///
  /// In en, this message translates to:
  /// **'Purchases restored. Pro is active.'**
  String get paywallRestoreSuccess;

  /// No description provided for @paywallRestoreNone.
  ///
  /// In en, this message translates to:
  /// **'No active subscription found to restore.'**
  String get paywallRestoreNone;

  /// No description provided for @paywallRestoreFailed.
  ///
  /// In en, this message translates to:
  /// **'Restore didn\'t complete. Please try again.'**
  String get paywallRestoreFailed;

  /// No description provided for @paywallClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get paywallClose;

  /// Top-up paywall primary purchase button
  ///
  /// In en, this message translates to:
  /// **'Buy'**
  String get topUpBuy;

  /// No description provided for @paywallRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get paywallRetry;

  /// No description provided for @addCoverNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Preset name'**
  String get addCoverNameLabel;

  /// No description provided for @addCoverNameHint.
  ///
  /// In en, this message translates to:
  /// **'My morning news'**
  String get addCoverNameHint;

  /// No description provided for @addCoverUploadAudio.
  ///
  /// In en, this message translates to:
  /// **'Paste stream URL'**
  String get addCoverUploadAudio;

  /// No description provided for @addCoverUploadImage.
  ///
  /// In en, this message translates to:
  /// **'Upload logo'**
  String get addCoverUploadImage;

  /// No description provided for @addCoverSave.
  ///
  /// In en, this message translates to:
  /// **'Save preset'**
  String get addCoverSave;

  /// No description provided for @addCoverTermsLink.
  ///
  /// In en, this message translates to:
  /// **'Terms of Use'**
  String get addCoverTermsLink;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @tabMyVideos.
  ///
  /// In en, this message translates to:
  /// **'My Episodes'**
  String get tabMyVideos;

  /// No description provided for @tabMyVoices.
  ///
  /// In en, this message translates to:
  /// **'My Presets'**
  String get tabMyVoices;

  /// No description provided for @noGeneratedVideos.
  ///
  /// In en, this message translates to:
  /// **'Your downloaded episodes will appear here'**
  String get noGeneratedVideos;

  /// No description provided for @createYourOwnVoice.
  ///
  /// In en, this message translates to:
  /// **'Create Your Preset'**
  String get createYourOwnVoice;

  /// No description provided for @noSavedVoices.
  ///
  /// In en, this message translates to:
  /// **'Your saved presets will appear here'**
  String get noSavedVoices;

  /// No description provided for @settingsFaqDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Frequently asked questions'**
  String get settingsFaqDialogTitle;

  /// Settings row that replays the one-time player gesture tutorial
  ///
  /// In en, this message translates to:
  /// **'Player tutorial'**
  String get playerTutorialRow;

  /// Toast after tapping the Player tutorial settings row
  ///
  /// In en, this message translates to:
  /// **'The gesture tutorial will play next time you open the player.'**
  String get playerTutorialReplayHint;

  /// No description provided for @settingsFaqQ1.
  ///
  /// In en, this message translates to:
  /// **'What\'s included in the Free plan?'**
  String get settingsFaqQ1;

  /// No description provided for @settingsFaqA1.
  ///
  /// In en, this message translates to:
  /// **'The Free plan lets you browse short dramas, save favorites, and watch with standard streaming quality. Upgrade to Pro for ad-free watching and VIP-only series.'**
  String get settingsFaqA1;

  /// No description provided for @settingsFaqQ2.
  ///
  /// In en, this message translates to:
  /// **'What does Pro include?'**
  String get settingsFaqQ2;

  /// No description provided for @settingsFaqA2.
  ///
  /// In en, this message translates to:
  /// **'Pro unlocks ad-free watching, VIP-only series, high-quality streams, and unlimited watchlist space.'**
  String get settingsFaqA2;

  /// No description provided for @settingsFaqQ3.
  ///
  /// In en, this message translates to:
  /// **'Can I download episodes to watch offline?'**
  String get settingsFaqQ3;

  /// No description provided for @settingsFaqA3.
  ///
  /// In en, this message translates to:
  /// **'No. Episodes are streamed and cannot be downloaded.'**
  String get settingsFaqA3;

  /// No description provided for @settingsFaqQ4.
  ///
  /// In en, this message translates to:
  /// **'Can I watch dramas from anywhere?'**
  String get settingsFaqQ4;

  /// No description provided for @settingsFaqA4.
  ///
  /// In en, this message translates to:
  /// **'Yes. Browse short dramas by genre and language, save your favorites, and jump back in anytime.'**
  String get settingsFaqA4;

  /// No description provided for @settingsFaqQ5.
  ///
  /// In en, this message translates to:
  /// **'What audio quality is available?'**
  String get settingsFaqQ5;

  /// No description provided for @settingsFaqA5.
  ///
  /// In en, this message translates to:
  /// **'Free users get standard streaming quality. Pro includes high-quality streams for supported series and episodes.'**
  String get settingsFaqA5;

  /// No description provided for @settingsFaqQ6.
  ///
  /// In en, this message translates to:
  /// **'Can I cancel anytime?'**
  String get settingsFaqQ6;

  /// No description provided for @settingsFaqA6.
  ///
  /// In en, this message translates to:
  /// **'Yes. You can cancel your subscription whenever you want. You\'ll keep Pro access until the end of your current billing period.'**
  String get settingsFaqA6;

  /// No description provided for @settingsFaqQ7.
  ///
  /// In en, this message translates to:
  /// **'Do you offer refunds?'**
  String get settingsFaqQ7;

  /// No description provided for @settingsFaqA7.
  ///
  /// In en, this message translates to:
  /// **'If you run into an issue, contact us and we\'ll help. Refund eligibility can vary depending on usage and billing; we\'ll review requests case-by-case.'**
  String get settingsFaqA7;

  /// No description provided for @settingsFaqQ8.
  ///
  /// In en, this message translates to:
  /// **'Can I switch plans later?'**
  String get settingsFaqQ8;

  /// No description provided for @settingsFaqA8.
  ///
  /// In en, this message translates to:
  /// **'Yes. You can upgrade or downgrade at any time. Changes take effect immediately or at the next billing cycle depending on the plan change.'**
  String get settingsFaqA8;

  /// No description provided for @settingsFaqQ9.
  ///
  /// In en, this message translates to:
  /// **'How does VIP work?'**
  String get settingsFaqQ9;

  /// No description provided for @settingsFaqA9.
  ///
  /// In en, this message translates to:
  /// **'VIP unlocks every VIP-only series and episode while your subscription is active. New episodes appear in your library, and you can resume exactly where you left off.'**
  String get settingsFaqA9;

  /// No description provided for @settingsFaqQ10.
  ///
  /// In en, this message translates to:
  /// **'How do playlists and presets work?'**
  String get settingsFaqQ10;

  /// No description provided for @settingsFaqA10.
  ///
  /// In en, this message translates to:
  /// **'Save series to your list, keep your favorites close, and keep your viewing history synced across sessions so you can continue where you stopped.'**
  String get settingsFaqA10;

  /// No description provided for @settingsFaqQ11.
  ///
  /// In en, this message translates to:
  /// **'Which content is Pro-only?'**
  String get settingsFaqQ11;

  /// No description provided for @settingsFaqA11.
  ///
  /// In en, this message translates to:
  /// **'Some VIP-only series, ad-free watching, and high-quality streams require Pro. Free users can still explore most dramas and episodes.'**
  String get settingsFaqA11;

  /// Title for Pro reward credits help dialog
  ///
  /// In en, this message translates to:
  /// **'How Pro works'**
  String get proBudgetHelpTitle;

  /// Pro budget help dialog bullet 1
  ///
  /// In en, this message translates to:
  /// **'Pro removes ads from episode playback and unlocks premium drama features.'**
  String get proBudgetHelpBullet1;

  /// Pro budget help dialog bullet 2
  ///
  /// In en, this message translates to:
  /// **'Your watchlist, favorites, and viewing history stay synced across the app.'**
  String get proBudgetHelpBullet2;

  /// Pro budget help dialog bullet 3
  ///
  /// In en, this message translates to:
  /// **'Episodes are streamed and are not available offline.'**
  String get proBudgetHelpBullet3;

  /// Pro budget help dialog bullet 4
  ///
  /// In en, this message translates to:
  /// **'Tap the Pro badge anytime to view plans or restore your subscription.'**
  String get proBudgetHelpBullet4;

  /// Dismiss Pro budget help dialog
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get proBudgetHelpGotIt;

  /// Small help chip next to Pro badge
  ///
  /// In en, this message translates to:
  /// **'Help?'**
  String get headerHelpChip;

  /// Splash screen tagline under app name
  ///
  /// In en, this message translates to:
  /// **'Microdrama'**
  String get splashTagline;

  /// No description provided for @splashInitErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Initialization Error'**
  String get splashInitErrorTitle;

  /// No description provided for @splashInitErrorMessage.
  ///
  /// In en, this message translates to:
  /// **'Failed to initialize the app. Please check your permissions and try again.'**
  String get splashInitErrorMessage;

  /// No description provided for @searchVoicesHint.
  ///
  /// In en, this message translates to:
  /// **'Search presets…'**
  String get searchVoicesHint;

  /// No description provided for @yourVoices.
  ///
  /// In en, this message translates to:
  /// **'Your presets'**
  String get yourVoices;

  /// No description provided for @noVoicesYet.
  ///
  /// In en, this message translates to:
  /// **'No presets yet'**
  String get noVoicesYet;

  /// No description provided for @categoryOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get categoryOther;

  /// No description provided for @signInToAddCoverVoice.
  ///
  /// In en, this message translates to:
  /// **'Please sign in to save a preset'**
  String get signInToAddCoverVoice;

  /// No description provided for @noVideoCreditsRemaining.
  ///
  /// In en, this message translates to:
  /// **'No download credits remaining. Upgrade to Pro to continue.'**
  String get noVideoCreditsRemaining;

  /// No description provided for @notAuthenticated.
  ///
  /// In en, this message translates to:
  /// **'Not authenticated'**
  String get notAuthenticated;

  /// No description provided for @noPreviewForVoice.
  ///
  /// In en, this message translates to:
  /// **'No preview available for this preset'**
  String get noPreviewForVoice;

  /// No description provided for @genderMale.
  ///
  /// In en, this message translates to:
  /// **'Male'**
  String get genderMale;

  /// No description provided for @genderFemale.
  ///
  /// In en, this message translates to:
  /// **'Female'**
  String get genderFemale;

  /// No description provided for @videoStatusCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get videoStatusCompleted;

  /// No description provided for @videoStatusGenerating.
  ///
  /// In en, this message translates to:
  /// **'Downloading'**
  String get videoStatusGenerating;

  /// No description provided for @videoStatusFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get videoStatusFailed;

  /// No description provided for @recordVoiceTitle.
  ///
  /// In en, this message translates to:
  /// **'Name Preset'**
  String get recordVoiceTitle;

  /// No description provided for @recordVoiceRerecord.
  ///
  /// In en, this message translates to:
  /// **'Re-record'**
  String get recordVoiceRerecord;

  /// No description provided for @recordVoiceUseThis.
  ///
  /// In en, this message translates to:
  /// **'Use This'**
  String get recordVoiceUseThis;

  /// No description provided for @recordVoiceMicRequired.
  ///
  /// In en, this message translates to:
  /// **'Microphone access required'**
  String get recordVoiceMicRequired;

  /// No description provided for @recordVoiceMicSettingsHint.
  ///
  /// In en, this message translates to:
  /// **'Please enable microphone access\nin your device settings.'**
  String get recordVoiceMicSettingsHint;

  /// No description provided for @recordVoiceOpenSettings.
  ///
  /// In en, this message translates to:
  /// **'Open Settings'**
  String get recordVoiceOpenSettings;

  /// No description provided for @recordVoiceRecording.
  ///
  /// In en, this message translates to:
  /// **'Recording...'**
  String get recordVoiceRecording;

  /// No description provided for @recordVoiceComplete.
  ///
  /// In en, this message translates to:
  /// **'Recording complete'**
  String get recordVoiceComplete;

  /// No description provided for @recordVoiceTapToStart.
  ///
  /// In en, this message translates to:
  /// **'Tap to name your preset'**
  String get recordVoiceTapToStart;

  /// No description provided for @recordVoicePlaying.
  ///
  /// In en, this message translates to:
  /// **'Playing...'**
  String get recordVoicePlaying;

  /// No description provided for @recordVoiceTapPreview.
  ///
  /// In en, this message translates to:
  /// **'Tap to preview'**
  String get recordVoiceTapPreview;

  /// No description provided for @recordVoiceTip1.
  ///
  /// In en, this message translates to:
  /// **'Speak clearly when naming'**
  String get recordVoiceTip1;

  /// No description provided for @recordVoiceTip2.
  ///
  /// In en, this message translates to:
  /// **'Keep it short and memorable'**
  String get recordVoiceTip2;

  /// No description provided for @recordVoiceTip3.
  ///
  /// In en, this message translates to:
  /// **'Use a quiet environment'**
  String get recordVoiceTip3;

  /// No description provided for @uploadFile.
  ///
  /// In en, this message translates to:
  /// **'Upload File'**
  String get uploadFile;

  /// No description provided for @recordVoiceButton.
  ///
  /// In en, this message translates to:
  /// **'Record Name'**
  String get recordVoiceButton;

  /// No description provided for @coverVoiceAdded.
  ///
  /// In en, this message translates to:
  /// **'Preset saved'**
  String get coverVoiceAdded;

  /// No description provided for @audioFileMaxSize.
  ///
  /// In en, this message translates to:
  /// **'Audio file must be less than {size}MB'**
  String audioFileMaxSize(int size);

  /// No description provided for @imageFileMaxSize.
  ///
  /// In en, this message translates to:
  /// **'Image file must be less than {size}MB'**
  String imageFileMaxSize(int size);

  /// Label on dashed card to create a custom AI cover voice (sheet and AI Covers tab)
  ///
  /// In en, this message translates to:
  /// **'Add your\nown preset'**
  String get addYourOwnVoice;

  /// No description provided for @maxFileSizeHint.
  ///
  /// In en, this message translates to:
  /// **'Max {size}MB'**
  String maxFileSizeHint(int size);

  /// Settings row to open App Store / Play subscription management
  ///
  /// In en, this message translates to:
  /// **'Manage Subscriptions'**
  String get manageSubscriptions;

  /// Toast after successful restore from settings
  ///
  /// In en, this message translates to:
  /// **'Purchases restored successfully'**
  String get settingsPurchasesRestoredSuccess;

  /// Toast when restore purchases fails from settings
  ///
  /// In en, this message translates to:
  /// **'Error restoring purchases: {error}'**
  String settingsRestorePurchasesError(String error);

  /// Error when subscription management URL fails to open
  ///
  /// In en, this message translates to:
  /// **'Could not open subscription page. Please visit your device\'s app store settings.'**
  String get couldNotOpenSubscriptionPage;

  /// Generic error when a settings URL fails to open
  ///
  /// In en, this message translates to:
  /// **'Could not open link'**
  String get couldNotOpenLink;

  /// Unified top-up paywall sheet title
  ///
  /// In en, this message translates to:
  /// **'Top-ups'**
  String get topUpSheetTitle;

  /// Pro user unified credit balance on top-up sheet
  ///
  /// In en, this message translates to:
  /// **'Balance: {count} coins'**
  String topUpBalanceHint(int count);

  /// Per-credit price line on checkout bar
  ///
  /// In en, this message translates to:
  /// **'{price} / credit'**
  String topUpPerCredit(String price);

  /// No description provided for @topUpTierSmall.
  ///
  /// In en, this message translates to:
  /// **'Small'**
  String get topUpTierSmall;

  /// No description provided for @topUpTierMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get topUpTierMedium;

  /// No description provided for @topUpTierLarge.
  ///
  /// In en, this message translates to:
  /// **'Large'**
  String get topUpTierLarge;

  /// No description provided for @topUpRecommended.
  ///
  /// In en, this message translates to:
  /// **'RECOMMENDED'**
  String get topUpRecommended;

  /// No description provided for @topUpBestValue.
  ///
  /// In en, this message translates to:
  /// **'BEST VALUE'**
  String get topUpBestValue;

  /// No description provided for @topUpCreditsLabel.
  ///
  /// In en, this message translates to:
  /// **'credits'**
  String get topUpCreditsLabel;

  /// No description provided for @topUpExtraCredits.
  ///
  /// In en, this message translates to:
  /// **'{count} credits'**
  String topUpExtraCredits(int count);

  /// No description provided for @topUpSelectPack.
  ///
  /// In en, this message translates to:
  /// **'Select a pack'**
  String get topUpSelectPack;

  /// No description provided for @topUpNoPacksInSize.
  ///
  /// In en, this message translates to:
  /// **'No packs in this size'**
  String get topUpNoPacksInSize;

  /// No description provided for @topUpProductsNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'Top-up products are not configured. Add topup_product_ids in Remote Config.'**
  String get topUpProductsNotConfigured;

  /// No description provided for @topUpProductsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load top-up products. Check RevenueCat + store IDs match Remote Config.'**
  String get topUpProductsLoadFailed;

  /// No description provided for @topUpPurchaseSetupFailed.
  ///
  /// In en, this message translates to:
  /// **'Purchase setup failed. Please try again.'**
  String get topUpPurchaseSetupFailed;

  /// No description provided for @topUpPurchaseSuccess.
  ///
  /// In en, this message translates to:
  /// **'Top-up added! You now have {count} credits.'**
  String topUpPurchaseSuccess(int count);

  /// No description provided for @topUpPurchaseFailed.
  ///
  /// In en, this message translates to:
  /// **'Purchase failed: {error}'**
  String topUpPurchaseFailed(String error);

  /// No description provided for @topUpSignInRequired.
  ///
  /// In en, this message translates to:
  /// **'Please sign in to purchase top-ups.'**
  String get topUpSignInRequired;

  /// Toast when long-pressing Pro badge; daily and top-up counts
  ///
  /// In en, this message translates to:
  /// **'You still have {dailyLeft, plural, one{1 free episode} other{{dailyLeft} free episodes}} left today, and {topUpLeft, plural, one{1 bonus episode} other{{topUpLeft} bonus episodes}} ready when you need them.'**
  String proBudgetLongPressToast(int dailyLeft, int topUpLeft);

  /// Title for mandatory app update dialog
  ///
  /// In en, this message translates to:
  /// **'Update Required'**
  String get forceUpdateTitle;

  /// Message for mandatory app update dialog
  ///
  /// In en, this message translates to:
  /// **'A new version of the app is available. Please update to continue using the app.'**
  String get forceUpdateMessage;

  /// Title for optional app update dialog
  ///
  /// In en, this message translates to:
  /// **'Update Available'**
  String get optionalUpdateTitle;

  /// Message for optional app update dialog
  ///
  /// In en, this message translates to:
  /// **'A new version is available with improvements and bug fixes. Would you like to update?'**
  String get optionalUpdateMessage;

  /// Button to open the app store for an update
  ///
  /// In en, this message translates to:
  /// **'Update Now'**
  String get updateNow;

  /// Dismiss optional update dialog
  ///
  /// In en, this message translates to:
  /// **'Maybe Later'**
  String get maybeLater;

  /// Shown when the picked language is not an interface language
  ///
  /// In en, this message translates to:
  /// **'{languageName} saved for subtitles and dubbing. The app text stays unchanged.'**
  String subtitleOnlySaved(String languageName);

  /// Hint under the language picker title
  ///
  /// In en, this message translates to:
  /// **'The app text is in English and 中文. Other languages are saved for subtitles and dubbing.'**
  String get languageSheetHint;

  /// Headline on the Getting Started (first onboarding) screen
  ///
  /// In en, this message translates to:
  /// **'Short dramas,\nwatched your way'**
  String get gettingStartedHeadline;

  /// Login screen heading in sign-in mode
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get loginWelcomeBack;

  /// Login screen heading in register mode
  ///
  /// In en, this message translates to:
  /// **'Create your account'**
  String get loginCreateAccount;

  /// Login register form name field label
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get loginNameLabel;

  /// Login register form name field hint
  ///
  /// In en, this message translates to:
  /// **'Your name'**
  String get loginNameHint;

  /// Login error when email or password is empty
  ///
  /// In en, this message translates to:
  /// **'Enter your email and password.'**
  String get loginEnterEmailPassword;

  /// Login snackbar when Forgot password is tapped with an empty email field
  ///
  /// In en, this message translates to:
  /// **'Enter your email first, then tap Forgot password.'**
  String get loginForgotEmailFirst;

  /// Login mode switch link from register to sign-in
  ///
  /// In en, this message translates to:
  /// **'Already have an account? Sign in'**
  String get loginHaveAccount;

  /// Login mode switch link from sign-in to register
  ///
  /// In en, this message translates to:
  /// **'Don\'t have an account? Create one'**
  String get loginNoAccount;

  /// Divider label between email form and social sign-in options
  ///
  /// In en, this message translates to:
  /// **'or'**
  String get loginOrDivider;

  /// Guest sign-in button on the login screen
  ///
  /// In en, this message translates to:
  /// **'Continue as Guest'**
  String get loginContinueAsGuest;

  /// Note under the guest sign-in button
  ///
  /// In en, this message translates to:
  /// **'Guest progress is saved on this device — link an account later to keep it.'**
  String get loginGuestNote;

  /// Register terms agreement sentence, part before Terms of Service link
  ///
  /// In en, this message translates to:
  /// **'I agree to the '**
  String get loginAgreePrefix;

  /// Register terms agreement sentence, between the two legal links
  ///
  /// In en, this message translates to:
  /// **' and '**
  String get loginAgreeMiddle;

  /// Register terms agreement sentence, closing part
  ///
  /// In en, this message translates to:
  /// **' and confirm I am 13 or older.'**
  String get loginAgreeSuffix;

  /// Generic email sign-in failure shown on the login screen
  ///
  /// In en, this message translates to:
  /// **'Sign-in failed. Please try again.'**
  String get loginSignInFailedGeneric;

  /// Generic registration failure shown on the login screen
  ///
  /// In en, this message translates to:
  /// **'Could not create your account. Please try again.'**
  String get loginCreateAccountFailed;

  /// Toast shown after the hidden logo-tap onboarding reset on the splash screen
  ///
  /// In en, this message translates to:
  /// **'Onboarding reset! Restart the app to see onboarding.'**
  String get splashOnboardingResetToast;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get offLabel;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get onLabel;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsAbout;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Version {version} (build {build})\n\nShort dramas, anytime.'**
  String settingsAboutVersion(String build, String version);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'App lock'**
  String get settingsAppLock;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'App lock is on'**
  String get settingsAppLockOn;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Set up app lock'**
  String get settingsAppLockSetup;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Create a PIN to lock the app'**
  String get settingsAppLockSetupSubtitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Turn off app lock'**
  String get settingsAppLockTurnOff;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Turn on app lock'**
  String get settingsAppLockTurnOn;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Autoplay next episode'**
  String get settingsAutoplayNextEpisode;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Could not save autoplay setting'**
  String get settingsAutoplaySaveFailed;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Could not clear cache'**
  String get settingsCacheClearFailed;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Cache cleared'**
  String get settingsCacheCleared;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Cache cleared ({count} files)'**
  String settingsCacheClearedFiles(int count);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Clear cache'**
  String get settingsClearCache;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Could not open email. Please contact support@domain.com'**
  String get settingsContactSupportFailed;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Content protection'**
  String get settingsContentProtection;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Haptic feedback'**
  String get settingsHapticFeedback;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Keep screen on while watching'**
  String get settingsKeepScreenOn;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Change PIN'**
  String get settingsPinChange;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Enter the same PIN again.'**
  String get settingsPinConfirmSubtitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Confirm PIN'**
  String get settingsPinConfirmTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Choose a 4–6 digit PIN. Biometrics can also unlock when your device offers them.'**
  String get settingsPinCreateSubtitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Create app-lock PIN'**
  String get settingsPinCreateTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Enter current PIN'**
  String get settingsPinEnterCurrent;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Enter 4–6 digits'**
  String get settingsPinEnterError;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Enter PIN to remove it'**
  String get settingsPinEnterToRemove;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Enter PIN to turn off app lock'**
  String get settingsPinEnterToTurnOff;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'4–6 digits'**
  String get settingsPinHint;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Incorrect PIN'**
  String get settingsPinIncorrect;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'PINs did not match'**
  String get settingsPinMismatch;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Remove PIN'**
  String get settingsPinRemove;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Could not save the PIN on this device'**
  String get settingsPinSaveFailed;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Screenshots and screen recording are blocked to protect the content.'**
  String get settingsProtectionLockedNotice;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Screenshots and recording are allowed'**
  String get settingsProtectionOffDesc;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Player only'**
  String get settingsProtectionPlayerOnly;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Block screenshots/recording in the video player'**
  String get settingsProtectionPlayerOnlyDesc;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Whole app'**
  String get settingsProtectionWholeApp;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Block screenshots/recording across the whole app'**
  String get settingsProtectionWholeAppDesc;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'The arena is not open right now.'**
  String get arenaNotOpenMessage;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get backLabel;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Arena'**
  String get arenaTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Overall'**
  String get arenaTabOverall;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'By Character'**
  String get arenaTabByCharacter;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{points} pts'**
  String arenaPointsValue(int points);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Lv. {level}'**
  String arenaLevelValue(int level);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Bond {bond}'**
  String arenaBondValue(int bond);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Ranked by points earned this week'**
  String get arenaRankedByPointsWeek;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Ranked by level, then bond'**
  String get arenaRankedByLevelBond;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'My Rank'**
  String get arenaMyRank;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Rank'**
  String get arenaStatRank;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Level'**
  String get arenaStatLevel;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Bond'**
  String get arenaStatBond;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'+{gain} power · {views} views this visit'**
  String arenaWatchGainToast(int gain, int views);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'LIVE'**
  String get arenaLiveLabel;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Counting your reward…'**
  String get gameCountingReward;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{score} points ÷ {ppc} = {coins} coins (not credited)'**
  String gameRewardNotCredited(int score, int ppc, int coins);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Crediting is unavailable right now. Your score is kept on this device.'**
  String get gameRewardCreditingUnavailable;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{score} points ÷ {ppc} = {coins} coins, but today\'s limit is used up ({earned}/{cap}).'**
  String gameRewardLimitUsedUp(
      int score, int ppc, int coins, int earned, int cap);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'You can keep playing for fun. The limit resets tomorrow.'**
  String get gameRewardKeepPlaying;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{score} points ÷ {ppc} = {raw} coins'**
  String gameRewardMaths(int score, int ppc, int raw);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{score} points ÷ {ppc} = {raw} coins (limit reached, {credited} credited)'**
  String gameRewardMathsLimited(int score, int ppc, int raw, int credited);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Earned: +{coins} coins. Left today: {remaining} of {cap}.'**
  String gameRewardEarned(int coins, int remaining, int cap);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'1 coin per {points} points · daily limit {cap} coins'**
  String snakeCoinRateLine(int points, int cap);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Score {score}'**
  String snakeScoreLine(int score);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Tap two tiles to swap · 4 in a row = rocket · corner = bomb · 5 = firecracker · swap a special to fire it'**
  String get match3HowToPlay;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'1 min'**
  String get thiefOneMin;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{count} min'**
  String thiefMinutes(int count);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'The Coin Thief is coming'**
  String get thiefComingTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'He arrives in {mins}. Stay in the app.'**
  String thiefArrivesIn(String mins);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Learning visit: nothing is taken this time.'**
  String get thiefLearningVisitFree;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Watch {needed} episodes to keep your coins.'**
  String thiefWatchEpisodesKeepCoins(int needed);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'The Coin Thief is here'**
  String get thiefHereTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Watch 1 episode today to protect your coin box.'**
  String get thiefWatchOneProtect;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Watch {needed} episodes today to protect your coin box.'**
  String thiefWatchManyProtect(int needed);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{progress} of {needed} today. {remaining} more to go.'**
  String thiefProgressToday(int progress, int needed, int remaining);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'He strikes at {time} ({left} left).'**
  String thiefStrikesAt(String time, String left);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Coin box protected'**
  String get thiefProtectedTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'You beat the thief: +{amount} coins.'**
  String thiefBeatThief(int amount);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'He is back tomorrow evening.'**
  String get thiefBackTomorrow;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'The thief got away'**
  String get thiefGotAwayTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'He took {amount} coins.'**
  String thiefTookCoins(int amount);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Win tomorrow ({day}) and get {amount} back.'**
  String thiefWinTomorrowRefund(String day, int amount);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'The thief found nothing'**
  String get thiefFoundNothingTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Learning visit: nothing was taken.'**
  String get thiefLearningVisitFreePast;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Nothing to take today.'**
  String get thiefNothingToTake;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Win: +{reward} coins. Miss: he takes {percent}%.'**
  String thiefWinMiss(int reward, int percent);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Win: +{reward} coins. Miss: he takes {percent}% (max {cap}).'**
  String thiefWinMissCapped(int reward, int percent, int cap);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Coin log'**
  String get thiefCoinLog;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Coin Thief log'**
  String get thiefLogTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Nothing yet.'**
  String get thiefNothingYet;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'The Coin Thief arrives in {mins}. Stay in the app.'**
  String thiefBannerArrives(String mins);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Coin Thief: {progress} of {needed} today. Strikes at {time} ({left}).'**
  String thiefBannerActive(int progress, int needed, String time, String left);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Room code {code} copied'**
  String watchpartyRoomCodeCopied(String code);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Invite a companion'**
  String get watchpartyInviteCompanion;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Lobby is ready on this device. Real-time sync needs the party server, so friends cannot join yet.'**
  String get watchpartyLobbyReady;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Watch party'**
  String get watchpartyTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Video plays here — nothing is drawn over it'**
  String get watchpartyVideoPlaysHere;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Video area (open sky)'**
  String get watchpartyVideoArea;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get watchpartyYou;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Empty'**
  String get watchpartyEmptySeat;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Party started'**
  String get watchpartyPartyStarted;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Start watching together'**
  String get watchpartyStartTogether;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Local lobby: the room code and the seats are kept on this device. Real-time sync needs the party server, so friends cannot join from their phones yet. {taken} of 4 seats taken.'**
  String watchpartyLocalLobbyNote(int taken);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Discover'**
  String get tabDiscover;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Shorts'**
  String get tabShorts;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Rewards'**
  String get tabRewards;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'My List'**
  String get tabMyList;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get tabProfile;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Games'**
  String get tabGames;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Search dramas'**
  String get discoverSearchDramas;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet'**
  String get discoverNothingHereYet;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get discoverGenreAll;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Catalogue'**
  String get discoverSortCatalogue;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Most watched'**
  String get discoverSortMostWatched;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Newest'**
  String get discoverSortNewest;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Shortest'**
  String get discoverSortShortest;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Nothing in this genre yet'**
  String get discoverNothingInGenre;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Because you watched {title}'**
  String discoverBecauseYouWatched(String title);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'ARENA  ·  see your rank'**
  String get discoverArenaRank;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Play now'**
  String get discoverPlayNow;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Continue: {title} · Ep {episode}'**
  String discoverContinueLabel(String title, int episode);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Nothing to play yet. Pick a drama from Discover.'**
  String get discoverNothingToPlay;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Could not load episodes. Check your connection.'**
  String get discoverEpisodesLoadFailed;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Continue watching'**
  String get discoverContinueWatching;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{count} min left'**
  String discoverMinutesLeft(int count);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{count} s left'**
  String discoverSecondsLeft(int count);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Picked for you'**
  String get discoverPickedForYou;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Popular'**
  String get discoverFilterPopular;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get discoverFilterNew;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Ranking'**
  String get discoverFilterRanking;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get discoverFilterCategories;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Could not load this series'**
  String get detailLoadFailed;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Pick an episode below. I will watch with you.'**
  String get detailCompanionMessage;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Continue  ·  EP {episode}'**
  String detailContinueEpisode(int episode);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Play  ·  {count} EP'**
  String detailPlayEpisodes(int count);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Could not update My List'**
  String get detailMyListUpdateFailed;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Added to My List'**
  String get detailAddedToMyList;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Removed from My List'**
  String get detailRemovedFromMyList;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Like'**
  String get detailLike;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Follow'**
  String get detailFollow;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Following'**
  String get detailFollowing;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Could not update follow'**
  String get detailFollowUpdateFailed;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Following this series'**
  String get detailFollowingSeries;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Unfollowed'**
  String get detailUnfollowed;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Could not update like'**
  String get detailLikeUpdateFailed;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Could not open share'**
  String get detailShareFailed;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Watch \"{title}\" on HERO DRAMA'**
  String detailShareText(String title);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Show less'**
  String get detailShowLess;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Show more'**
  String get detailShowMore;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Episodes'**
  String get detailEpisodes;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{seasons} seasons · {episodes} episodes'**
  String detailSeasonsEpisodes(int seasons, int episodes);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{count} episodes'**
  String detailEpisodesCount(int count);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'More Like This'**
  String get detailMoreLikeThis;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Cast'**
  String get detailCast;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Browse genres'**
  String get searchBrowseGenres;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Try a title'**
  String get searchTryTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Search dramas…'**
  String get searchHint;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Surprise me'**
  String get searchSurpriseMe;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Recent searches'**
  String get searchRecent;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get searchClear;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Find your next binge'**
  String get searchFindNextBinge;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'No results for \"{query}\"'**
  String searchNoResults(String query);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Shorts are unavailable right now'**
  String get shortsUnavailable;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Trial mode: the short feed is not loaded. This build carries the trial set only - four series, ten local episodes.'**
  String get shortsTrialBody;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'VIP episode'**
  String get shortsVipEpisode;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Locked episode'**
  String get shortsLockedEpisode;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'EP {episode} · {title}'**
  String shortsEpisodeSeries(int episode, String title);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Unlock for {coins} coins'**
  String shortsUnlockFor(int coins);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Watch full episode'**
  String get shortsWatchFullEpisode;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Episode {episode}'**
  String shortsEpisodeNumber(int episode);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{caption} · Episode {episode}'**
  String shortsCaptionEpisode(String caption, int episode);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Finish 3 series in \"{genre}\" this week  ({progress}/3)'**
  String dailyQuestFinish(String genre, int progress);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'  +60 XP'**
  String get dailyQuestXpBonus;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Peak hour today: {start}:00 to {end}:00, watch points x2'**
  String dailyPeakHour(int start, int end);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Recently Watched'**
  String get myListRecentlyWatched;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'My Collection'**
  String get myListCollection;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Nothing watched yet'**
  String get myListNothingWatched;

  /// Button under the My List empty states; opens the Discover tab (audit 19)
  ///
  /// In en, this message translates to:
  /// **'Browse dramas'**
  String get myListBrowseDramas;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Start a drama to see it here'**
  String get myListStartDramaHint;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Your collection is empty'**
  String get myListCollectionEmpty;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Tap \"My List\" on any drama to save it'**
  String get myListSaveHint;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'No dramas here yet'**
  String get categoryNoDramas;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'+{coins} coins'**
  String chestCoins(int coins);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Watch {count} episodes'**
  String chestWatchEpisodes(int count);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Your coins'**
  String get coinYourCoins;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Daily check-in'**
  String get checkinTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'+{coins} Bonus Coins'**
  String checkinBonusCoins(int coins);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Day {day}'**
  String checkinDay(int day);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{duration} · {coins} coins to unlock'**
  String episodeCoinsToUnlock(String duration, int coins);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Watch Now'**
  String get featuredWatchNow;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{label} views'**
  String seriesViewsCount(String label);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{count} EP'**
  String posterEpisodeCount(int count);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Ad'**
  String get promoAdLabel;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get rewardTaskDone;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Premium Member'**
  String get premiumMember;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Unlock the full drama experience'**
  String get premiumUnlockFull;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{price}/year'**
  String premiumPerYear(String price);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Could not save your rating. Please sign in and try again.'**
  String get feedbackRatingSaveFailed;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Rate this series'**
  String get feedbackRateThisSeries;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Rating {rating} ({count})'**
  String feedbackRatingSummary(String rating, int count);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Comments'**
  String get feedbackComments;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Could not load comments'**
  String get feedbackCommentsLoadFailed;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Could not post your comment. Please sign in and try again.'**
  String get feedbackCommentPostFailed;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'No comments yet. Be the first.'**
  String get feedbackNoComments;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Viewer'**
  String get feedbackViewer;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Write a comment'**
  String get feedbackWriteComment;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Sponsored by'**
  String get sponsorSponsoredBy;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'day'**
  String get streakDay;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'days'**
  String get streakDays;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'LEVEL'**
  String get streakLevel;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{xp} / {next} XP'**
  String streakXpProgress(int xp, int next);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{remaining} XP to level {level}'**
  String streakXpToLevel(int remaining, int level);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Level up ready!'**
  String get streakLevelUpReady;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Level {level}'**
  String badgesLevel(int level);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{episodes} episodes · {series} series · {minutes} min'**
  String badgesStats(int episodes, int series, int minutes);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{count} more episodes to reach level {level}'**
  String badgesMoreToLevel(int count, int level);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{title} · Locked'**
  String badgesLocked(String title);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'First episode'**
  String get badgeFirstEpisode;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Binge watcher (10 eps)'**
  String get badgeBingeWatcher;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Marathoner (50 eps)'**
  String get badgeMarathoner;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Collector (5 in My List)'**
  String get badgeCollector;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Explorer (5 series)'**
  String get badgeExplorer;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Warm-up: 10 min watched'**
  String get achievementWarmUp;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Hooked: 1 hour watched'**
  String get achievementHooked;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Night owl: 5 hours watched'**
  String get achievementNightOwl;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Drama king: 24 hours watched'**
  String get achievementDramaKing;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'No spins available right now'**
  String get wheelNoSpins;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Spinning…'**
  String get wheelSpinning;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Spin ({count} free)'**
  String wheelSpinFree(int count);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Spin ({cost} coins)'**
  String wheelSpinCoins(int cost);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{count} free spins every day'**
  String wheelFreeSpinsDaily(int count);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Bubble {title}'**
  String bubbleSemanticsLabel(String title);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Watch {title} ›'**
  String bubbleWatchTitle(String title);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Finish the episode to collect {coins} coins'**
  String coinBubbleFinishToCollect(int coins);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{coins} coins · finish the episode'**
  String coinBubblePill(int coins);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{coins} coin bubble, collect by finishing this episode'**
  String coinBubbleSemantics(int coins);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Episode unavailable right now, try again'**
  String get coinBubbleUnavailable;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'You  '**
  String get danmakuYouPrefix;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Go VIP'**
  String get goVip;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Skip in {seconds} s'**
  String imageAdSkipIn(int seconds);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Music off'**
  String get musicOff;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Music on'**
  String get musicOn;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Describe what you want to do'**
  String get optionsDescribeSubtitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Enter your description...'**
  String get optionsDescriptionHint;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Please enter a description'**
  String get optionsEnterDescription;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Select the options you want to apply'**
  String get optionsSelectSubtitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Activate'**
  String get playerActivate;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Activate VIP to unlock all episodes'**
  String get playerActivateVipBanner;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Audio & Dubbing'**
  String get playerAudioDubbing;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Background audio'**
  String get playerBackgroundAudio;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Keep playing when the app is in background'**
  String get playerBackgroundAudioSubtitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Binge mode'**
  String get playerBingeMode;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Play the next episode immediately'**
  String get playerBingeModeSubtitle;

  /// Title of the caption background row in the caption sheet. Three steps: none, light, dark.
  ///
  /// In en, this message translates to:
  /// **'Background'**
  String get playerCaptionBackground;

  /// No description provided for @captionBgNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get captionBgNone;

  /// No description provided for @captionBgLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get captionBgLight;

  /// No description provided for @captionBgDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get captionBgDark;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Caption size'**
  String get playerCaptionSize;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Captions'**
  String get playerCaptions;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Check your connection and try again.'**
  String get playerConnectionBody;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Content hidden while screen is being recorded'**
  String get playerContentHiddenRecording;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Could not unlock episode'**
  String get playerCouldNotUnlock;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Dub'**
  String get playerDub;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Earn coins'**
  String get playerEarnCoins;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Earn more coins with daily check-ins, missions and the lucky wheel, then try again.'**
  String get playerEarnMoreCoinsBody;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'End of episode'**
  String get playerEndOfEpisode;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Episode {number}'**
  String playerEpisodeNumber(int number);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'EP {number} · {title}'**
  String playerEpisodeTitleLabel(int number, String title);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Episode unlocked'**
  String get playerEpisodeUnlocked;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Free: coins + ads'**
  String get playerFreeCoinsAds;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Go to episode {episode}'**
  String playerGoToEpisode(int episode);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'You need {shortfall} more coins to unlock this episode (cost: {cost} · your balance: {balance}). Daily check-ins, missions and the lucky wheel all pay out coins.'**
  String playerInsufficientCoinsBody(int balance, int cost, int shortfall);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get playerLater;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Leave anyway'**
  String get playerLeaveAnyway;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load this episode'**
  String get playerLoadFailed;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{minutes} min'**
  String playerMinutes(int minutes);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get playerNext;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'No episodes available'**
  String get playerNoEpisodes;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'No subtitles uploaded for this episode yet.'**
  String get playerNoSubtitles;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Not enough coins'**
  String get playerNotEnoughCoinsTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get playerNotNow;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Original'**
  String get playerOriginal;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Bonus coins'**
  String get playerPerkBonusCoins;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Higher video quality'**
  String get playerPerkHdQuality;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'No ads'**
  String get playerPerkNoAds;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Every episode unlocked'**
  String get playerPerkUnlockAll;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'PiP not supported here'**
  String get playerPipNotSupported;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Play next'**
  String get playerPlayNext;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Playback settings'**
  String get playerPlaybackSettings;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'An unlock is still being processed. Leaving now may lose its result — wait a moment, or leave anyway.'**
  String get playerPurchaseInProgressBody;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Purchase in progress'**
  String get playerPurchaseInProgressTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Quality'**
  String get playerQuality;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Replay'**
  String get playerReplay;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Restart'**
  String get playerRestart;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Resume from {time}'**
  String playerResumeFrom(String time);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Screen is locked — long-press the lock icon to unlock'**
  String get playerScreenLockedHint;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Screenshots are disabled for protected content'**
  String get playerScreenshotsDisabled;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'See VIP'**
  String get playerSeeVip;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Series finished'**
  String get playerSeriesFinished;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'You need to sign in before this episode can play.'**
  String get playerSignInBody;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Sign in to watch'**
  String get playerSignInToWatch;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Skip Intro'**
  String get playerSkipIntro;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Sleep: end of episode'**
  String get playerSleepEndLabel;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Sleep: {time}'**
  String playerSleepRemaining(String time);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Sleep timer'**
  String get playerSleepTimer;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Sleep timer: end of episode'**
  String get playerSleepTimerEndToast;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Sleep timer: playback paused'**
  String get playerSleepTimerPaused;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get playerSpeed;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Spend {coins} coins to unlock this episode, or go VIP for unlimited access.'**
  String playerSpendCoinsBody(int coins);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Stay'**
  String get playerStay;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'CC'**
  String get playerSubtitlesRail;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Total {total} Episodes'**
  String playerTotalEpisodes(int total);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Unlock for {coins}'**
  String playerUnlockForCoins(int coins);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Episode {current} opens after episode {previous}. Unlock episode {previousAgain} first ({coins} coins). VIP unlocks everything at once.'**
  String playerUnlockInOrderBody(
      int coins, int current, int previous, int previousAgain);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Unlock in order'**
  String get playerUnlockInOrderTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Unlock this episode'**
  String get playerUnlockThisEpisode;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Up next'**
  String get playerUpNext;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Subscribe to VIP to watch this and every episode.'**
  String get playerVipSubscribeBody;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Watch'**
  String get playerWatch;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Account linked'**
  String get profileAccountLinked;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Account & privacy'**
  String get profileAccountPrivacy;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Apple sign-in cancelled or failed'**
  String get profileAppleLinkFailed;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Apple sign-in is only available on iOS'**
  String get profileAppleOnlyIos;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Arena card on Home: off'**
  String get profileArenaCardOff;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Arena card on Home: on'**
  String get profileArenaCardOn;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Change world'**
  String get profileChangeWorld;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Coins'**
  String get profileCoins;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Collection'**
  String get profileCollection;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Companion banner: off'**
  String get profileCompanionBannerOff;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Companion banner: on'**
  String get profileCompanionBannerOn;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Companion: {name}'**
  String profileCompanionName(String name);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Edit profile'**
  String get profileEditProfile;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Exit world (Classic)'**
  String get profileExitWorldClassic;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Free member'**
  String get profileFreeMember;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Free trial'**
  String get profileFreeTrial;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Google sign-in cancelled or failed'**
  String get profileGoogleLinkFailed;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Guest'**
  String get profileGuest;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Guest account'**
  String get profileGuestAccount;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Legal'**
  String get profileLegal;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Level & progress'**
  String get profileLevelProgress;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Link account'**
  String get profileLinkAccount;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get profileLogout;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'You will need to sign in again to continue.'**
  String get profileLogoutBody;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Log out?'**
  String get profileLogoutTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Member'**
  String get profileMember;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'My coins ({coins})'**
  String profileMyCoins(int coins);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Purchase history'**
  String get profilePurchaseHistory;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Rewards & coins'**
  String get profileRewardsCoins;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Scrapbook'**
  String get profileScrapbook;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Sound'**
  String get profileSound;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Subscription'**
  String get profileSubscription;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Subscriptions are managed in the App Store / Google Play'**
  String get profileSubscriptionsManaged;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Unlimited episodes, ad-free, HD'**
  String get profileUpgradeSubtitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'VIP MEMBER'**
  String get profileVipMember;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'VIP until {date}'**
  String profileVipUntil(String date);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Ad not available, try again later'**
  String get rewardsAdUnavailable;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Already claimed'**
  String get rewardsAlreadyClaimed;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Already completed'**
  String get rewardsAlreadyCompleted;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get rewardsApply;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'+{coins} bonus coins!'**
  String rewardsBonusCoins(int coins);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Chest not ready yet'**
  String get rewardsChestNotReady;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Claim {coins} coins'**
  String rewardsClaimCoins(int coins);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'+{coins} coins!'**
  String rewardsCoinsEarned(int coins);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Daily bonus limit reached'**
  String get rewardsDailyBonusLimit;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Enter code'**
  String get rewardsEnterCode;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{name} — rewards ×{multiplier}!'**
  String rewardsEventBanner(String multiplier, String name);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Have a friend\'s code?'**
  String get rewardsHaveFriendCode;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Invalid referral code'**
  String get rewardsInvalidReferral;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Invite Friends'**
  String get rewardsInviteFriends;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Share your code, both of you earn coins'**
  String get rewardsInviteFriendsSubtitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Lucky Wheel'**
  String get rewardsLuckyWheel;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Spin daily for bonus coins'**
  String get rewardsLuckyWheelSubtitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{minutes} min watched today'**
  String rewardsMinWatchedToday(int minutes);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'No coins to claim yet'**
  String get rewardsNoCoinsToClaim;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Nothing to claim yet'**
  String get rewardsNothingToClaim;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'+{coins} referral bonus coins!'**
  String rewardsReferralBonus(int coins);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Referral code copied'**
  String get rewardsReferralCopied;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'The 24-hour window to apply a code has closed.'**
  String get rewardsReferralWindowClosed;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Codes can be applied within 24 hours of sign-up — until {deadline}.'**
  String rewardsReferralWindowOpen(String deadline);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Series Rewards'**
  String get rewardsSeriesRewards;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Keep watching to earn more coins'**
  String get rewardsSeriesRewardsSubtitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Starter tasks'**
  String get rewardsStarterTasks;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Complete once for bonus coins'**
  String get rewardsStarterTasksSubtitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Keep your streak going to open the chest.'**
  String get rewardsStreakChestMessage;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Your streak ends today — check in below to keep it alive!'**
  String get rewardsStreakRisk;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{claimed}/{cap} today'**
  String rewardsTodayProgress(int cap, int claimed);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Treasure Chests'**
  String get rewardsTreasureChests;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Watch episodes to unlock chests'**
  String get rewardsTreasureChestsSubtitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{into}/{block} min toward the next +{coins} coins'**
  String rewardsWatchProgress(int block, int coins, int into);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Watch Time Rewards'**
  String get rewardsWatchTime;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Earn coins just for watching'**
  String get rewardsWatchTimeSubtitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'+{coins} coins from the wheel!'**
  String rewardsWheelCoins(int coins);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Your referral code'**
  String get rewardsYourReferralCode;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Choose this world'**
  String get tasteQuizChooseWorld;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Keep my current world'**
  String get tasteQuizKeepWorld;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Classic'**
  String get worldClassic;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Cup \'26'**
  String get worldCup26Badge;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Just watch'**
  String get worldJustWatch;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Just watch.'**
  String get worldJustWatchShort;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Or pick a companion world'**
  String get worldPickerOrPick;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'The pure watching experience. Just watch.'**
  String get worldPureWatching;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'My coins'**
  String get coinHistoryTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Coin balance'**
  String get coinBalanceLabel;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Could not load your coin history.'**
  String get coinHistoryLoadError;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'No transactions yet.\nEarn coins by watching and completing rewards!'**
  String get coinHistoryEmpty;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get loadMore;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{date} • Balance: {balance}'**
  String coinHistoryBalanceLine(String date, int balance);

  /// Second half of the coin history meta line. The separator travels with the balance so a line break can never leave it at the end of a line.
  ///
  /// In en, this message translates to:
  /// **'• Balance: {balance}'**
  String coinHistoryBalanceOnly(String balance);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Delete account?'**
  String get deleteAccountDialogTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'This permanently deletes your account, coins, watch history and subscription data. This cannot be undone.\n\nType DELETE to confirm.'**
  String get deleteAccountWarningText;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Type DELETE'**
  String get deleteAccountTypeDelete;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Password (email accounts)'**
  String get deleteAccountPasswordLabel;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get deleteAccountConfirmButton;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Name must be 1–60 characters.'**
  String get editProfileNameLengthError;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Profile saved'**
  String get editProfileSaved;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Could not save: {error}'**
  String editProfileSaveError(String error);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Display name'**
  String get editProfileDisplayName;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Choose an avatar'**
  String get editProfileChooseAvatar;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Sign-in provider'**
  String get editProfileSignInProvider;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Incorrect PIN — try again'**
  String get appLockIncorrectPin;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'HERO DRAMA is locked'**
  String get appLockLockedTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Enter your PIN to continue'**
  String get appLockEnterPin;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Use biometrics'**
  String get appLockUseBiometrics;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Forgot PIN?'**
  String get appLockForgotPin;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Reset app lock?'**
  String get appLockResetTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'This signs you out and removes the app lock. After signing back in you can set a new PIN in Settings.'**
  String get appLockResetBody;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Sign out & reset lock'**
  String get appLockSignOutReset;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Sound is not available'**
  String get soundNotAvailable;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Music'**
  String get soundMusic;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Plays while browsing, never during video'**
  String get soundMusicSubtitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Sound effects'**
  String get soundEffects;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Taps, tabs, equip and level-up sounds'**
  String get soundEffectsSubtitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Larger, calmer subtitles for late evening'**
  String get soundNightSubtitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Open episodes with controls hidden and no flying comments'**
  String get soundCinemaSubtitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'A few preset emoji and phrases drift over the video. No typing, no chat'**
  String get soundDanmakuSubtitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Weather events'**
  String get soundWeatherEvents;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Rain, clouds and more, your character reacts. Never over video'**
  String get soundWeatherSubtitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Calm mode'**
  String get soundCalmMode;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Ambient sound only, no animation'**
  String get soundCalmSubtitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Frequency'**
  String get soundFrequency;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Rare'**
  String get soundFreqRare;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get soundFreqNormal;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Often'**
  String get soundFreqOften;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Preview {name}'**
  String soundPreviewKind(String name);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Please confirm your password'**
  String get pleaseConfirmYourPassword;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'By creating an account, you agree to our Terms of Service and Privacy Policy'**
  String get emailAuthTermsAgreement;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Account created successfully'**
  String get emailAuthAccountCreated;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Legal documents and information about the app.'**
  String get legalHubSubtitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'What data we collect and how we use it'**
  String get legalPrivacySubtitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'The rules for using HERO DRAMA'**
  String get legalTermsSubtitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Subscription & Purchases'**
  String get legalSubscriptionTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Billing, renewal, cancellation and refunds'**
  String get legalSubscriptionSubtitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Licenses & About'**
  String get legalLicensesTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Open source licenses and app information'**
  String get legalLicensesSubtitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Effective date: {date}'**
  String legalEffectiveDate(String date);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String legalVersionLabel(String version);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Open source licenses'**
  String get legalOpenSourceLicenses;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Licenses for the open source software used in this app'**
  String get legalOpenSourceLicensesSubtitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Missions'**
  String get missionsTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Missions could not load. Retry'**
  String get missionsLoadFailed;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get sectionToday;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get sectionThisWeek;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Earlier'**
  String get sectionEarlier;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Resets in {label}'**
  String missionsResetsIn(String label);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Long game'**
  String get missionsLongGame;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Never resets. Pays once.'**
  String get missionsNeverResets;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Every mission counts watching only: an episode counts once it has played to its end, and minutes come from time actually played, never from the scrubber.'**
  String get missionsCountingNote;

  /// Missions header, first line: coins earned today. The reset countdown is its own line so a duration never splits across a line break
  ///
  /// In en, this message translates to:
  /// **'{coins} coins from missions today'**
  String missionsCoinsEarnedLine(int coins);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{coins} coins ready to claim'**
  String missionsCoinsReady(int coins);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'All done today · back tomorrow'**
  String get missionsAllDoneToday;

  /// Missions headline: the next thing to do. Audit 2, Chinese locale
  ///
  /// In en, this message translates to:
  /// **'Next: {unit} {when} · +{coins} coins'**
  String missionsNextLine(String unit, String when, int coins);

  /// Missions next-up scope
  ///
  /// In en, this message translates to:
  /// **'today'**
  String get missionsWhenToday;

  /// Missions next-up scope
  ///
  /// In en, this message translates to:
  /// **'this week'**
  String get missionsWhenThisWeek;

  /// Missions next-up scope
  ///
  /// In en, this message translates to:
  /// **'in total'**
  String get missionsWhenInTotal;

  /// Missions next-up unit, carries its own count
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 more episode} other{{n} more episodes}}'**
  String missionsUnitEpisodes(int n);

  /// Missions next-up unit, carries its own count
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 more minute} other{{n} more minutes}}'**
  String missionsUnitMinutes(int n);

  /// Missions next-up unit, carries its own count
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 more series} other{{n} more series}}'**
  String missionsUnitSeries(int n);

  /// Missions next-up unit, carries its own count
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 more world} other{{n} more worlds}}'**
  String missionsUnitWorlds(int n);

  /// Missions next-up unit, carries its own count
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 episode in the peak hour} other{{n} episodes in the peak hour}}'**
  String missionsUnitPeakHour(int n);

  /// Missions next-up unit, carries its own count
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 more day} other{{n} more days}}'**
  String missionsUnitDays(int n);

  /// Missions next-up unit, carries its own count
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 more series finished} other{{n} more series finished}}'**
  String missionsUnitSeriesFinished(int n);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{progress}/{target} min'**
  String missionsProgressMin(int progress, int target);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{progress}/{target} days'**
  String missionsProgressDays(int progress, int target);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Watch an episode to start · up to {coins} coins today'**
  String missionsEntryStart(int coins);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} done today · {coins} coins waiting'**
  String missionsEntryProgressWaiting(int done, int total, int coins);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} done today'**
  String missionsEntryProgress(int done, int total);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Peak hour'**
  String get mission_d_peak_title;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Finish an episode between 20:00 and 23:00.'**
  String get mission_d_peak_desc;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Twenty minutes in'**
  String get mission_d_min20_title;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Watch 20 minutes today.'**
  String get mission_d_min20_desc;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Sampler'**
  String get mission_d_series3_title;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Finish an episode in 3 different series today.'**
  String get mission_d_series3_desc;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Two worlds'**
  String get mission_d_worlds2_title;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Finish 1 episode in 2 worlds today.'**
  String get mission_d_worlds2_desc;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Three tonight'**
  String get mission_d_ep3_title;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Finish 3 episodes today.'**
  String get mission_d_ep3_desc;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Three hours'**
  String get mission_w_min180_title;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Watch 3 hours this week.'**
  String get mission_w_min180_desc;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Fifteen this week'**
  String get mission_w_ep15_title;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Finish 15 episodes this week.'**
  String get mission_w_ep15_desc;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Five days running'**
  String get mission_w_days5_title;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Finish an episode on 5 different days this week.'**
  String get mission_w_days5_desc;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Two whole series'**
  String get mission_w_series2_title;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Watch 2 series through to their last episode this week.'**
  String get mission_w_series2_desc;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Ten-hour marathon'**
  String get mission_l_min600_title;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Watch 10 hours in total.'**
  String get mission_l_min600_desc;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Hundred-episode club'**
  String get mission_l_ep100_title;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Finish 100 episodes in total.'**
  String get mission_l_ep100_desc;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Ten series done'**
  String get mission_l_series10_title;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Watch 10 series through to their last episode.'**
  String get mission_l_series10_desc;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Mark all read'**
  String get notificationsMarkAllRead;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'No notifications yet'**
  String get notificationsEmptyTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'We\'ll let you know when something new happens.'**
  String get notificationsEmptyBody;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'just now'**
  String get notificationsJustNow;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'yesterday'**
  String get notificationsYesterday;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{weeks}w ago'**
  String notificationsWeeksAgo(int weeks);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Purchase History'**
  String get purchaseHistoryTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Error loading purchase history: {error}'**
  String purchaseHistoryLoadError(String error);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'No Purchase History'**
  String get purchaseHistoryEmptyTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Your purchase history will appear here'**
  String get purchaseHistoryEmptyBody;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Transaction ID copied'**
  String get purchaseHistoryTxnCopied;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Choose a memory'**
  String get scrapbookChooseMemory;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Companion poses'**
  String get scrapbookCompanionPoses;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Posters'**
  String get scrapbookPosters;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Leave the frame empty'**
  String get scrapbookLeaveEmpty;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Tap to add'**
  String get scrapbookTapToAdd;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Pick a sticker, then tap the page'**
  String get scrapbookPickSticker;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Tap the page to place it'**
  String get scrapbookTapToPlace;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Clear stickers'**
  String get scrapbookClearStickers;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Trial started on this device.'**
  String get trialStarted;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Seven days with the full companion experience, on this device.'**
  String get trialIntro;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Trial active — 1 day left'**
  String get trialActiveOneDay;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Trial active — {days} days left'**
  String trialActiveDays(int days);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Manage subscription'**
  String get trialManageSubscription;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Start the 7-day trial'**
  String get trialStart;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'See subscription plans'**
  String get trialSeePlans;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'What the trial covers'**
  String get trialCoversTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Every world and companion'**
  String get trialBenefitWorldsTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'All five worlds with their night scenes, weather and poses.'**
  String get trialBenefitWorldsBody;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Cinema mode, danmaku, share cards'**
  String get trialBenefitCinemaTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Watch with the comment layer and export a share card.'**
  String get trialBenefitCinemaBody;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Bond diary, watch party, scrapbook'**
  String get trialBenefitBondTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'The companion screens: constellation card, party lobby, album.'**
  String get trialBenefitBondBody;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'The trial window is kept on this device. Billing is not started from this screen: subscription state still comes from Google Play or the App Store.'**
  String get trialBillingNote;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'We\'ll be right back'**
  String get maintenanceTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'HERO DRAMA is temporarily down for maintenance. Please try again soon!'**
  String get maintenanceDefaultMessage;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Still under maintenance — please try again in a little while.'**
  String get maintenanceStillDown;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Max level'**
  String get progressMaxLevel;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{xp} / {next} XP to level {level}'**
  String progressXpToLevel(int xp, int next, int level);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Streak'**
  String get progressStreak;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Open the app on consecutive days. Miss a day and it restarts.'**
  String get progressStreakHow;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'1 day'**
  String get progressOneDay;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{count} days'**
  String progressDays(int count);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Bond with {name}'**
  String progressBondWith(String name);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Grows each day you open the app. Unlocks looks at day 3 and 7.'**
  String get progressBondHow;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Watching'**
  String get progressWatching;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{xp} XP'**
  String progressXpAmount(int xp);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Each episode you finish, each series you complete, each daily visit.'**
  String get progressWatchingHow;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Accessories'**
  String get progressAccessories;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Accessories you buy or gift for your companion.'**
  String get progressAccessoriesHow;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Store purchases. Optional, never needed to progress.'**
  String get progressSupportHow;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Purchase successful! Pro features unlocked.'**
  String get paywallPurchaseSuccess;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Purchase completed but error saving data: {error}'**
  String paywallPurchaseSaveError(String error);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Continue to the app'**
  String get paywallContinueToApp;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Pro Features'**
  String get featureListTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Unlimited Recordings'**
  String get featureUnlimitedRecordingsTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Record as much as you want without any time limits'**
  String get featureUnlimitedRecordingsDesc;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Cloud Synchronization'**
  String get featureCloudSyncTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Automatic backup and sync across all your devices'**
  String get featureCloudSyncDesc;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Advanced Audio Processing'**
  String get featureAudioProcessingTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Noise reduction, echo cancellation, and audio enhancement'**
  String get featureAudioProcessingDesc;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Multiple Export Formats'**
  String get featureExportFormatsTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Export to MP3, WAV, FLAC, and more professional formats'**
  String get featureExportFormatsDesc;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Custom Categories'**
  String get featureCustomCategoriesTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Organize your recordings with unlimited custom categories'**
  String get featureCustomCategoriesDesc;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Auto-Backup'**
  String get featureAutoBackupTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Automatic backup to prevent data loss'**
  String get featureAutoBackupDesc;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Priority Support'**
  String get featurePrioritySupportTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Get help faster with priority customer support'**
  String get featurePrioritySupportDesc;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Advanced Analytics'**
  String get featureAdvancedAnalyticsTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Detailed insights about your recording patterns and usage'**
  String get featureAdvancedAnalyticsDesc;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Why Choose Pro?'**
  String get benefitsTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Professional Quality'**
  String get benefitProQualityTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Record studio-quality audio with advanced processing and noise reduction'**
  String get benefitProQualityDesc;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Never Lose Your Work'**
  String get benefitNeverLoseTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Automatic cloud backup ensures your recordings are always safe'**
  String get benefitNeverLoseDesc;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Work Anywhere'**
  String get benefitWorkAnywhereTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Access your recordings from any device with seamless synchronization'**
  String get benefitWorkAnywhereDesc;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Save Time & Money'**
  String get benefitSaveTimeTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Professional features that would cost hundreds in separate tools'**
  String get benefitSaveTimeDesc;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'YEARLY PRO PLAN'**
  String get discountYearlyProPlan;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'No thanks'**
  String get discountNoThanks;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'SPECIAL OFFER'**
  String get discountSpecialOffer;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{discount} OFF'**
  String discountOffLabel(String discount);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'CLAIM {discount} OFF'**
  String discountClaimOff(String discount);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Unlimited music creation'**
  String get discountFeatureUnlimited;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'All AI voices & styles'**
  String get discountFeatureVoices;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'No ads · Priority support'**
  String get discountFeatureNoAds;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'What do you like?'**
  String get interestPickerTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get interestPickerSkip;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Pick a few genres and your shows come first on Discover.'**
  String get interestPickerSubtitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Genres'**
  String get interestPickerGenres;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Country'**
  String get interestPickerCountry;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Continue with {count}'**
  String interestPickerContinueWithCount(int count);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Privacy Settings'**
  String get privacySettingsTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'With your consent, we and our third-party partners will use the following in-app tracking technologies. You can choose which non-technical tracking technologies we use.'**
  String get privacySettingsIntro;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Technical'**
  String get privacySettingsTechnical;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Essential for the app to function correctly or used only by us to perform aggregated statistical analysis.'**
  String get privacySettingsTechnicalDesc;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Analytics'**
  String get privacySettingsAnalytics;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Used to track the app\'s traffic and performance, the most and least popular features, and how you navigate the app. These trackers may be set by us or our third-party partners.'**
  String get privacySettingsAnalyticsDesc;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Analytics trackers help us understand how users interact with our app, identify popular features, and improve the overall user experience.'**
  String get privacySettingsAnalyticsDetail;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Profiling'**
  String get privacySettingsProfiling;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Used to provide customized services and advertising based on the data you share and your in-app behavior, and to measure the effectiveness of our ads. These trackers may be set by us or our third-party partners.'**
  String get privacySettingsProfilingDesc;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Profiling trackers allow us to personalize your experience and show you relevant content and advertisements based on your interests and behavior.'**
  String get privacySettingsProfilingDetail;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Deny Non-Essential'**
  String get privacySettingsDenyNonEssential;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Accept All'**
  String get privacySettingsAcceptAll;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'By continuing, you agree to our '**
  String get onboardingLegalPrefix;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **' and confirm you\'ve read our '**
  String get onboardingLegalMiddle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Welcome to {appName}'**
  String onboardingWelcomeTo(String appName);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Welcome to'**
  String get onboardingWelcomeToLabel;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Thousands of short dramas, ready to binge anytime.'**
  String get onboardingPageWelcomeDesc;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Bite-Sized Drama'**
  String get onboardingPageBiteSizedTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Addictive stories told in fast, vertical episodes.'**
  String get onboardingPageBiteSizedDesc;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Never Miss an Episode'**
  String get onboardingPageNeverMissTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Follow your favorites and pick up right where you left off.'**
  String get onboardingPageNeverMissDesc;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Earn & Unlock'**
  String get onboardingPageEarnTitle;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Collect daily coins and unlock premium episodes.'**
  String get onboardingPageEarnDesc;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Start Watching'**
  String get onboardingStartWatching;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Thousands of dramas'**
  String get onboardingHeroThousandsOfDramas;

  /// Privacy consent screen welcome message
  ///
  /// In en, this message translates to:
  /// **'Welcome to HERO DRAMA!'**
  String get welcomeToHeroDrama;

  /// No description provided for @paywallFeatureUnlockAll.
  ///
  /// In en, this message translates to:
  /// **'Unlimited episodes'**
  String get paywallFeatureUnlockAll;

  /// No description provided for @paywallFeatureAdFree.
  ///
  /// In en, this message translates to:
  /// **'Ad-free watching'**
  String get paywallFeatureAdFree;

  /// No description provided for @paywallFeatureHdQuality.
  ///
  /// In en, this message translates to:
  /// **'HD streaming'**
  String get paywallFeatureHdQuality;

  /// No description provided for @paywallFeatureBonusCoins.
  ///
  /// In en, this message translates to:
  /// **'Bonus coins'**
  String get paywallFeatureBonusCoins;

  /// No description provided for @paywallFeatureVipOnly.
  ///
  /// In en, this message translates to:
  /// **'VIP-only dramas'**
  String get paywallFeatureVipOnly;

  /// Guest sign-in failure when the server cannot be reached, shown on the login screen
  ///
  /// In en, this message translates to:
  /// **'Could not reach the server. Check your connection and try again.'**
  String get guestServerUnreachable;

  /// Guest sign-in failure in offline mode, shown on the login screen
  ///
  /// In en, this message translates to:
  /// **'Guest sign-in failed. Please try again.'**
  String get guestSignInFailedRetry;

  /// Guest sign-in failure after an unexpected error, shown on the login screen
  ///
  /// In en, this message translates to:
  /// **'Guest sign-in failed. Check your connection and try again.'**
  String get guestSignInFailedConnection;

  /// No description provided for @discoverSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search dramas'**
  String get discoverSearchHint;

  /// No description provided for @discoverEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet'**
  String get discoverEmpty;

  /// No description provided for @discoverGenreEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing in this genre yet'**
  String get discoverGenreEmpty;

  /// No description provided for @continueWatchingTitle.
  ///
  /// In en, this message translates to:
  /// **'Continue watching'**
  String get continueWatchingTitle;

  /// U4 discovery/search string: continueWatchingMinLeft
  ///
  /// In en, this message translates to:
  /// **'{minutes} min left'**
  String continueWatchingMinLeft(int minutes);

  /// U4 discovery/search string: continueWatchingSecLeft
  ///
  /// In en, this message translates to:
  /// **'{seconds} s left'**
  String continueWatchingSecLeft(int seconds);

  /// No description provided for @sortCatalogue.
  ///
  /// In en, this message translates to:
  /// **'Catalogue'**
  String get sortCatalogue;

  /// No description provided for @sortMostWatched.
  ///
  /// In en, this message translates to:
  /// **'Most watched'**
  String get sortMostWatched;

  /// No description provided for @sortNewest.
  ///
  /// In en, this message translates to:
  /// **'Newest'**
  String get sortNewest;

  /// No description provided for @sortShortest.
  ///
  /// In en, this message translates to:
  /// **'Shortest'**
  String get sortShortest;

  /// No description provided for @shortsLikeCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No likes} =1{1 like} other{{count} likes}}'**
  String shortsLikeCount(int count);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
        'de',
        'en',
        'es',
        'fr',
        'it',
        'ja',
        'ko',
        'pt',
        'ru',
        'tr',
        'zh'
      ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'fr':
      return AppLocalizationsFr();
    case 'it':
      return AppLocalizationsIt();
    case 'ja':
      return AppLocalizationsJa();
    case 'ko':
      return AppLocalizationsKo();
    case 'pt':
      return AppLocalizationsPt();
    case 'ru':
      return AppLocalizationsRu();
    case 'tr':
      return AppLocalizationsTr();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
