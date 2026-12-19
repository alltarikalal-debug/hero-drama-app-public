import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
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
    Locale('en'),
    Locale('zh')
  ];

  /// The title of the application
  ///
  /// In en, this message translates to:
  /// **'HERO DRAMA'**
  String get appTitle;

  /// Arena lobby: the highest rung this viewer has reached
  ///
  /// In en, this message translates to:
  /// **'Best rung so far: {rung}'**
  String arenaBestRung(int rung);

  /// Arena lobby: the arena is not open
  ///
  /// In en, this message translates to:
  /// **'Arena closed'**
  String get arenaClosed;

  /// Arena lobby: what a round pays, from config
  ///
  /// In en, this message translates to:
  /// **'Coins: {perEpisode} an episode · {perMinute} a minute'**
  String arenaCoinsLine(int perEpisode, int perMinute);

  /// Arena lobby: the daily coin ceiling
  ///
  /// In en, this message translates to:
  /// **'Daily coin cap {cap}, resets each day'**
  String arenaDailyCapLine(int cap);

  /// Arena lobby: round length
  ///
  /// In en, this message translates to:
  /// **'{n} episodes a round'**
  String arenaEpisodesPerRound(int n);

  /// Arena lobby: how many episodes behind the next rung
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 ep} other{{n} eps}}'**
  String arenaEpsBehind(int n);

  /// Arena lobby: the tea house's progress toward its goal
  ///
  /// In en, this message translates to:
  /// **'{done}/{goal} episodes'**
  String arenaGroupProgress(int done, int goal);

  /// Arena lobby: the tea house is populated by the app's characters
  ///
  /// In en, this message translates to:
  /// **'House members are the app cast, not strangers'**
  String get arenaHouseCastNote;

  /// Arena lobby: screen title
  ///
  /// In en, this message translates to:
  /// **'Arena lobby'**
  String get arenaLobbyTitle;

  /// Arena lobby: mode name
  ///
  /// In en, this message translates to:
  /// **'Challenge'**
  String get arenaModeChallenge;

  /// Arena lobby: mode name
  ///
  /// In en, this message translates to:
  /// **'Groups'**
  String get arenaModeGroups;

  /// Arena lobby: mode name
  ///
  /// In en, this message translates to:
  /// **'Ladder'**
  String get arenaModeLadder;

  /// Arena lobby: the challenge mode is done for today
  ///
  /// In en, this message translates to:
  /// **'No rounds left'**
  String get arenaNoRoundsLeft;

  /// Arena lobby: the opponent list heading
  ///
  /// In en, this message translates to:
  /// **'Opponents today'**
  String get arenaOpponentsToday;

  /// Arena lobby: the peak-hours window and its multiplier
  ///
  /// In en, this message translates to:
  /// **'Peak {start}-{end} · ×{multiplier}'**
  String arenaPeak(String start, String end, String multiplier);

  /// Arena lobby: the same line while the peak is running
  ///
  /// In en, this message translates to:
  /// **'Peak now {start}-{end} · ×{multiplier}'**
  String arenaPeakNow(String start, String end, String multiplier);

  /// Arena lobby: the start button before a mode and opponent are chosen
  ///
  /// In en, this message translates to:
  /// **'Pick a mode and an opponent'**
  String get arenaPickModeAndOpponent;

  /// Arena lobby: an opponent's power
  ///
  /// In en, this message translates to:
  /// **'Power {power}'**
  String arenaPower(int power);

  /// Arena lobby: a simulated rival's name
  ///
  /// In en, this message translates to:
  /// **'Rival {n}'**
  String arenaRival(int n);

  /// Arena lobby: rounds left today
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 round left} other{{n} rounds left}}'**
  String arenaRoundsLeft(int n);

  /// Arena lobby: the rounds card heading
  ///
  /// In en, this message translates to:
  /// **'Rounds today'**
  String get arenaRoundsToday;

  /// Arena lobby: the viewer's rung
  ///
  /// In en, this message translates to:
  /// **'Rung {rung}'**
  String arenaRung(int rung);

  /// Arena lobby: promoted today
  ///
  /// In en, this message translates to:
  /// **'Rung {rung} · promoted'**
  String arenaRungPromoted(int rung);

  /// Arena lobby: rung and tier
  ///
  /// In en, this message translates to:
  /// **'Rung {rung} · {tier}'**
  String arenaRungTier(int rung, String tier);

  /// Arena lobby: at the top rung
  ///
  /// In en, this message translates to:
  /// **'Rung {rung} · top'**
  String arenaRungTop(int rung);

  /// Arena lobby: what the season awards, from config
  ///
  /// In en, this message translates to:
  /// **'Season points: {win} a win · {draw} a draw · {loss} a loss'**
  String arenaSeasonPointsLine(int win, int draw, int loss);

  /// Arena lobby: season points, short form
  ///
  /// In en, this message translates to:
  /// **'{pts} pts'**
  String arenaSeasonPointsShort(int pts);

  /// Arena lobby: the rivals are simulated
  ///
  /// In en, this message translates to:
  /// **'Simulated rivals'**
  String get arenaSimulatedRivals;

  /// Arena lobby: the start button with the chosen opponent
  ///
  /// In en, this message translates to:
  /// **'Start round · vs {name}'**
  String arenaStartRoundVs(String name);

  /// Arena lobby: progress to the next rung and the season's end
  ///
  /// In en, this message translates to:
  /// **'{episodes} episodes to rung {rung} · season ends in {days} days'**
  String arenaToNextRung(int episodes, int rung, int days);

  /// Arena lobby: at the top rung, with the season's end
  ///
  /// In en, this message translates to:
  /// **'Top rung · season ends in {days} days'**
  String arenaTopRungSeasonEnd(int days);

  /// Arena lobby: the viewer's week in the tea house
  ///
  /// In en, this message translates to:
  /// **'You watched {n} episodes this week'**
  String arenaYouWatchedThisWeek(int n);

  /// Arena lobby: the viewer and their character
  ///
  /// In en, this message translates to:
  /// **'You · {name}'**
  String arenaYouWith(String name);

  /// Character recommendation sheet title, with the character's name
  ///
  /// In en, this message translates to:
  /// **'{name} recommends'**
  String charRecommendByName(String name);

  /// Character recommendation sheet title when no character is picked
  ///
  /// In en, this message translates to:
  /// **'Picks for you'**
  String get charRecommendPicksForYou;

  /// Character recommendation sheet button
  ///
  /// In en, this message translates to:
  /// **'Take a look'**
  String get charRecommendTakeALook;

  /// Daily hub: the fortune stick button
  ///
  /// In en, this message translates to:
  /// **'Draw today\'s fortune'**
  String get dailyHubDraw;

  /// Daily hub: section heading
  ///
  /// In en, this message translates to:
  /// **'Featured today'**
  String get dailyHubFeaturedToday;

  /// Daily hub: fortune card heading
  ///
  /// In en, this message translates to:
  /// **'Daily fortune'**
  String get dailyHubFortune;

  /// Daily hub: opens the character recommendation
  ///
  /// In en, this message translates to:
  /// **'Pick for me'**
  String get dailyHubPickForMe;

  /// Daily hub: opens the taste quiz
  ///
  /// In en, this message translates to:
  /// **'Which world suits you? (5 questions)'**
  String get dailyHubQuiz;

  /// Daily hub: link to the day's series, with its title
  ///
  /// In en, this message translates to:
  /// **'Today\'s pick  {title}  >'**
  String dailyHubTodaysPick(String title);

  /// Daily hub: the weekly quest heading
  ///
  /// In en, this message translates to:
  /// **'Weekly quest'**
  String get dailyHubWeeklyQuest;

  /// Home reward chip after the day's coins are collected
  ///
  /// In en, this message translates to:
  /// **'Claimed today'**
  String get dailyRewardClaimedToday;

  /// Home reward chip: the coins waiting today
  ///
  /// In en, this message translates to:
  /// **'+{coins} today'**
  String dailyRewardToday(int coins);

  /// Player: the toast when the end-of-series chest pays out
  ///
  /// In en, this message translates to:
  /// **'Chest  {label}  +{coins}'**
  String playerChestToast(String label, int coins);

  /// Series page and trailer screen: the trailer label
  ///
  /// In en, this message translates to:
  /// **'Trailer'**
  String get seriesTrailer;

  /// Series page: the trial-set label, with the episode count
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Trial set: 1 bundled episode, plays offline} other{Trial set: {count} bundled episodes, plays offline}}'**
  String seriesTrialSet(int count);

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

  /// Profile card subtitle encouraging upgrade
  ///
  /// In en, this message translates to:
  /// **'Unlimited episodes, ad-free'**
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
  /// **'Go VIP'**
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

  /// Taste quiz: the line under the question
  ///
  /// In en, this message translates to:
  /// **'Tap an answer to continue'**
  String get tasteQuizTapAnswer;

  /// Taste quiz screen title
  ///
  /// In en, this message translates to:
  /// **'Taste quiz'**
  String get tasteQuizTitle;

  /// Taste quiz result: the world the answers picked
  ///
  /// In en, this message translates to:
  /// **'Your world'**
  String get tasteQuizYourWorld;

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

  /// Continue button text
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueButton;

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

  /// Trailer screen: the trailer could not be played
  ///
  /// In en, this message translates to:
  /// **'This trailer will not play right now'**
  String get trailerUnavailable;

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

  /// Error message when account deletion fails
  ///
  /// In en, this message translates to:
  /// **'Could not submit account deletion. Please try again.'**
  String get deleteAccountFailed;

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

  /// Error message when user is not authenticated
  ///
  /// In en, this message translates to:
  /// **'User not authenticated'**
  String get userNotAuthenticated;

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

  /// Android back hint on Create tab before closing the app
  ///
  /// In en, this message translates to:
  /// **'Press back again to exit'**
  String get pressAgainToExit;

  /// Section title for newest public dramas on Explore
  ///
  /// In en, this message translates to:
  /// **'New Episodes'**
  String get newReleases;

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

  /// Second line under weekly price on plan cards
  ///
  /// In en, this message translates to:
  /// **'per week'**
  String get paywallPerWeekLabel;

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

  /// No description provided for @paywallPurchaseFailed.
  ///
  /// In en, this message translates to:
  /// **'Purchase failed'**
  String get paywallPurchaseFailed;

  /// No description provided for @paywallRestoreSuccess.
  ///
  /// In en, this message translates to:
  /// **'Purchases restored. VIP is active.'**
  String get paywallRestoreSuccess;

  /// No description provided for @paywallRestoreNone.
  ///
  /// In en, this message translates to:
  /// **'No active subscription found to restore.'**
  String get paywallRestoreNone;

  /// No description provided for @paywallRestoreFailed.
  ///
  /// In en, this message translates to:
  /// **'Restore failed'**
  String get paywallRestoreFailed;

  /// No description provided for @paywallClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get paywallClose;

  /// No description provided for @paywallRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get paywallRetry;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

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

  /// Player gesture tutorial: the overlay title
  ///
  /// In en, this message translates to:
  /// **'Player gestures'**
  String get playerTutorialTitle;

  /// Player gesture tutorial: the line under the title
  ///
  /// In en, this message translates to:
  /// **'A few tips to make watching easier:'**
  String get playerTutorialIntro;

  /// Player gesture tutorial: swipe hint title
  ///
  /// In en, this message translates to:
  /// **'Swipe up or down'**
  String get playerTutorialSwipeTitle;

  /// Player gesture tutorial: swipe hint body
  ///
  /// In en, this message translates to:
  /// **'Go to the previous or next episode'**
  String get playerTutorialSwipeBody;

  /// Player gesture tutorial: double-tap hint title
  ///
  /// In en, this message translates to:
  /// **'Double-tap the sides'**
  String get playerTutorialDoubleTapTitle;

  /// Player gesture tutorial: double-tap hint body
  ///
  /// In en, this message translates to:
  /// **'Skip forward or back 10 seconds'**
  String get playerTutorialDoubleTapBody;

  /// Player gesture tutorial: long-press hint title
  ///
  /// In en, this message translates to:
  /// **'Press and hold'**
  String get playerTutorialLongPressTitle;

  /// Player gesture tutorial: long-press hint body
  ///
  /// In en, this message translates to:
  /// **'Plays at 2x while held'**
  String get playerTutorialLongPressBody;

  /// Player gesture tutorial: edge-drag hint title
  ///
  /// In en, this message translates to:
  /// **'Drag an edge'**
  String get playerTutorialEdgeTitle;

  /// Player gesture tutorial: edge-drag hint body
  ///
  /// In en, this message translates to:
  /// **'Left edge: brightness. Right edge: volume.'**
  String get playerTutorialEdgeBody;

  /// Player gesture tutorial: dismiss button
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get playerTutorialGotIt;

  /// No description provided for @settingsFaqQ1.
  ///
  /// In en, this message translates to:
  /// **'What\'s included in the Free plan?'**
  String get settingsFaqQ1;

  /// No description provided for @settingsFaqA1.
  ///
  /// In en, this message translates to:
  /// **'The Free plan lets you browse short dramas, save favorites, and unlock episodes with coins. Upgrade to VIP for unlimited episodes and ad-free watching.'**
  String get settingsFaqA1;

  /// No description provided for @settingsFaqQ2.
  ///
  /// In en, this message translates to:
  /// **'What does VIP include?'**
  String get settingsFaqQ2;

  /// No description provided for @settingsFaqA2.
  ///
  /// In en, this message translates to:
  /// **'VIP unlocks unlimited episodes and removes ads from playback.'**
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

  /// No description provided for @settingsFaqQ6.
  ///
  /// In en, this message translates to:
  /// **'Can I cancel anytime?'**
  String get settingsFaqQ6;

  /// No description provided for @settingsFaqA6.
  ///
  /// In en, this message translates to:
  /// **'Yes. You can cancel your subscription whenever you want. You\'ll keep VIP access until the end of your current billing period.'**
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
  /// **'VIP unlocks every episode and removes ads while your subscription is active. New episodes appear in your library, and you can resume exactly where you left off.'**
  String get settingsFaqA9;

  /// No description provided for @settingsFaqQ10.
  ///
  /// In en, this message translates to:
  /// **'How do My List and watch history work?'**
  String get settingsFaqQ10;

  /// No description provided for @settingsFaqA10.
  ///
  /// In en, this message translates to:
  /// **'Save series to your list, keep your favorites close, and keep your viewing history synced across sessions so you can continue where you stopped.'**
  String get settingsFaqA10;

  /// No description provided for @settingsFaqQ11.
  ///
  /// In en, this message translates to:
  /// **'Do I need VIP to watch?'**
  String get settingsFaqQ11;

  /// No description provided for @settingsFaqA11.
  ///
  /// In en, this message translates to:
  /// **'No. You can unlock single episodes with coins, or get VIP for unlimited episodes and ad-free watching.'**
  String get settingsFaqA11;

  /// Splash screen tagline under app name
  ///
  /// In en, this message translates to:
  /// **'Microdrama'**
  String get splashTagline;

  /// No description provided for @splashInitErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'The app didn\'t start'**
  String get splashInitErrorTitle;

  /// Startup failure dialog body. {support} is the one support address from LegalConfig.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong while starting HERO DRAMA. Try again. If it keeps happening, email {support} and we will help you.'**
  String splashInitErrorMessage(String support);

  /// No description provided for @splashInitErrorRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get splashInitErrorRetry;

  /// No description provided for @splashInitErrorEmailUs.
  ///
  /// In en, this message translates to:
  /// **'Email us'**
  String get splashInitErrorEmailUs;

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

  /// No description provided for @topUpPurchaseSetupFailed.
  ///
  /// In en, this message translates to:
  /// **'Purchase setup failed. Please try again.'**
  String get topUpPurchaseSetupFailed;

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

  /// Hint under the language picker title. {languages} is filled from LanguageService.interfaceLanguages, so the sentence cannot name a language the picker does not offer.
  ///
  /// In en, this message translates to:
  /// **'The app text is in {languages}. Other languages are saved for subtitles and dubbing.'**
  String languageSheetHint(String languages);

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
  /// **'Guest mode keeps progress on this device.'**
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
  String settingsAboutVersion(String version, String build);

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
  /// **'Could not save the autoplay setting. Check your connection and try again.'**
  String get settingsAutoplaySaveFailed;

  /// No description provided for @settingsRateOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the store. Check your connection and try again, or search for HERO DRAMA in your app store.'**
  String get settingsRateOpenFailed;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Could not clear the cache. Close the app, open it again and try once more.'**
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
  /// **'Support email is not available yet. Please try again later.'**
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

  /// Screen-reader label for an icon button that closes the screen or sheet
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get a11yClose;

  /// Screen-reader label for the scrapbook canvas, which places the selected sticker where it is tapped
  ///
  /// In en, this message translates to:
  /// **'Scrapbook page, tap to place the selected sticker'**
  String get a11yScrapbookPage;

  /// Screen-reader label for a sticker in the scrapbook tray; says what the tap does, not what the tile is
  ///
  /// In en, this message translates to:
  /// **'Add sticker {n} to the page'**
  String a11yAddSticker(int n);

  /// Screen-reader label for a sticker already placed on the scrapbook page
  ///
  /// In en, this message translates to:
  /// **'Sticker {n} on the page, drag to move, double tap to remove'**
  String a11yPlacedSticker(int n);

  /// About block: the commit this APK was built from, stamped at compile time
  ///
  /// In en, this message translates to:
  /// **'Build commit {commit}'**
  String legalCommitLabel(String commit);

  /// Last-resort screen-reader label for an icon-only header button whose icon has no single obvious meaning; call sites pass their own
  ///
  /// In en, this message translates to:
  /// **'Button'**
  String get a11yIconButton;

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

  /// The arena ladder tab that ranks the current week.
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get arenaTabWeekly;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Character'**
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

  /// Stand-in role for a leaderboard player who has no character
  ///
  /// In en, this message translates to:
  /// **'Viewer'**
  String get arenaViewer;

  /// The leaderboard row for the viewer themselves
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get arenaYou;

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
  /// **'Tap two tiles to swap'**
  String get match3HowToPlay;

  /// No description provided for @match3Rules.
  ///
  /// In en, this message translates to:
  /// **'Tap two tiles to swap · 4 in a row = rocket · corner = bomb · 5 = firecracker · swap a special to fire it'**
  String get match3Rules;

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

  /// Thief log line: the viewer defended the box
  ///
  /// In en, this message translates to:
  /// **'{coins} coins protected. Balance {balance}.'**
  String thiefLogWon(int coins, int balance);

  /// Thief log line: defended the box and took back a previous loss
  ///
  /// In en, this message translates to:
  /// **'{coins} coins protected, {refund} won back. Balance {balance}.'**
  String thiefLogWonRefund(int coins, int refund, int balance);

  /// Thief log line: the thief took coins
  ///
  /// In en, this message translates to:
  /// **'The thief took {coins} coins. Balance {balance}.'**
  String thiefLogRobbed(int coins, int balance);

  /// Thief log line: the thief came and found nothing
  ///
  /// In en, this message translates to:
  /// **'The thief found nothing to take. Balance {balance}.'**
  String thiefLogSpared(int balance);

  /// Thief log empty state; the sheet shows thiefNothingYet today
  ///
  /// In en, this message translates to:
  /// **'No entries yet.'**
  String get thiefLogEmpty;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Nothing yet.'**
  String get thiefNothingYet;

  /// Lead phrase in the warning banner; the minutes are drawn in their own slot beside it
  ///
  /// In en, this message translates to:
  /// **'Coin Thief arrives in'**
  String get thiefBannerLeadWarning;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'The Coin Thief arrives in {mins}. Stay in the app.'**
  String thiefBannerArrives(String mins);

  /// Banner sentence in the active phase; the strike time is drawn in its own pinned slot
  ///
  /// In en, this message translates to:
  /// **'Coin Thief: {progress} of {needed} today.'**
  String thiefBannerActiveLead(Object progress, Object needed);

  /// Banner line while the thief is here. The countdown is drawn in its own slot beside this line, so it survives at 320.
  ///
  /// In en, this message translates to:
  /// **'Coin Thief: {progress} of {needed} today. Strikes at {time}.'**
  String thiefBannerActiveLine(int progress, int needed, String time);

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
  /// **'All'**
  String get discoverGenreAll;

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

  /// Under the spinner while the shorts tab loads its first page
  ///
  /// In en, this message translates to:
  /// **'Loading shorts…'**
  String get shortsLoading;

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

  /// A snake/match-3 level, the number as a placeholder so no string is built by concatenation.
  ///
  /// In en, this message translates to:
  /// **'Level {n}'**
  String levelNumber(int n);

  /// Snake header subtitle: the festive tag and the player level
  ///
  /// In en, this message translates to:
  /// **'FESTIVE · Lv {level}'**
  String snakeFestiveLevel(String level);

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

  /// Weekly offer: the unit after the price
  ///
  /// In en, this message translates to:
  /// **'coins'**
  String get weeklyOfferCoins;

  /// Weekly offer: the countdown
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =1{1 day left} other{{days} days left}}'**
  String weeklyOfferDaysLeft(int days);

  /// Weekly offer: the discount line
  ///
  /// In en, this message translates to:
  /// **'{percent}% off the normal price'**
  String weeklyOfferDiscount(int percent);

  /// Weekly offer: how many coins are missing
  ///
  /// In en, this message translates to:
  /// **'You need {coins} more coins'**
  String weeklyOfferNeedMoreCoins(int coins);

  /// Weekly offer: the buy button when the balance is short
  ///
  /// In en, this message translates to:
  /// **'Not enough coins'**
  String get weeklyOfferNotEnoughCoins;

  /// Weekly offer: the toast when a purchase did not complete
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t finish the purchase, try again'**
  String get weeklyOfferPurchaseFailed;

  /// Weekly offer card heading
  ///
  /// In en, this message translates to:
  /// **'This week\'s offer'**
  String get weeklyOfferTitle;

  /// Weekly offer: the buy button
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get weeklyOfferUnlock;

  /// Weekly offer: the buy button once bought
  ///
  /// In en, this message translates to:
  /// **'Unlocked'**
  String get weeklyOfferUnlocked;

  /// Weekly offer: the toast after a purchase
  ///
  /// In en, this message translates to:
  /// **'Unlocked for {coins} coins'**
  String weeklyOfferUnlockedForCoins(int coins);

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

  /// Shown under a disabled paid-spin button when the balance is short.
  ///
  /// In en, this message translates to:
  /// **'You need {count} more coins for an extra spin'**
  String wheelShortCoins(int count);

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

  /// Default label on an image ad's button when the creative supplies no CTA of its own
  ///
  /// In en, this message translates to:
  /// **'Learn more'**
  String get imageAdLearnMore;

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
  String playerInsufficientCoinsBody(
      Object shortfall, Object cost, Object balance);

  /// Rewards screen: where coins come from, under the balance.
  ///
  /// In en, this message translates to:
  /// **'Daily check-ins, missions and the lucky wheel all pay out coins.'**
  String get rewardsEarnCoinsLine;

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

  /// The top video tier in the quality sheet and the top-bar quality chip. Not the audio word - playerOriginal stays with the dub sheet.
  ///
  /// In en, this message translates to:
  /// **'Original quality'**
  String get playerOriginalQuality;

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

  /// Player settings: the caption background switch
  ///
  /// In en, this message translates to:
  /// **'Subtitle background'**
  String get playerSubtitleBackground;

  /// Player settings: what turning the caption background off means
  ///
  /// In en, this message translates to:
  /// **'Off shows the words over the picture, with a shadow'**
  String get playerSubtitleBackgroundOff;

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'Subtitles'**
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
      Object current, Object previous, Object previousAgain, Object coins);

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
  /// **'Unlimited episodes, ad-free'**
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

  /// Rewarded ad: the viewer watched to the end but the credit call failed
  ///
  /// In en, this message translates to:
  /// **'The coins did not arrive. Try again.'**
  String get rewardsAdCreditFailed;

  /// Rewarded ad: the user closed the ad before the reward was earned
  ///
  /// In en, this message translates to:
  /// **'Watch the ad to the end to get the coins'**
  String get rewardsAdFinishToEarn;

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
  String rewardsEventBanner(Object name, Object multiplier);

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

  /// Shown on the referral card once the account has used a code
  ///
  /// In en, this message translates to:
  /// **'A referral code is already applied to this account.'**
  String get rewardsReferralAlreadyApplied;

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

  /// No description provided for @rewardTaskConnectEmail.
  ///
  /// In en, this message translates to:
  /// **'Connect your email'**
  String get rewardTaskConnectEmail;

  /// No description provided for @rewardTaskConnectEmailSub.
  ///
  /// In en, this message translates to:
  /// **'Link an email to secure your account'**
  String get rewardTaskConnectEmailSub;

  /// No description provided for @rewardTaskRateApp.
  ///
  /// In en, this message translates to:
  /// **'Rate HERO DRAMA'**
  String get rewardTaskRateApp;

  /// No description provided for @rewardTaskRateAppSub.
  ///
  /// In en, this message translates to:
  /// **'Leave a rating in the store'**
  String get rewardTaskRateAppSub;

  /// No description provided for @rewardTaskInviteFriend.
  ///
  /// In en, this message translates to:
  /// **'Invite a friend'**
  String get rewardTaskInviteFriend;

  /// No description provided for @rewardTaskInviteFriendSub.
  ///
  /// In en, this message translates to:
  /// **'Share HERO DRAMA with a friend'**
  String get rewardTaskInviteFriendSub;

  /// No description provided for @rewardTaskEnableNotifications.
  ///
  /// In en, this message translates to:
  /// **'Turn on notifications'**
  String get rewardTaskEnableNotifications;

  /// No description provided for @rewardTaskEnableNotificationsSub.
  ///
  /// In en, this message translates to:
  /// **'Never miss a new episode'**
  String get rewardTaskEnableNotificationsSub;

  /// No description provided for @rewardTaskWatch3.
  ///
  /// In en, this message translates to:
  /// **'Watch 3 dramas'**
  String get rewardTaskWatch3;

  /// No description provided for @rewardTaskWatch3Sub.
  ///
  /// In en, this message translates to:
  /// **'Start 3 different series'**
  String get rewardTaskWatch3Sub;

  /// No description provided for @rewardTaskWatch10.
  ///
  /// In en, this message translates to:
  /// **'Watch 10 dramas'**
  String get rewardTaskWatch10;

  /// No description provided for @rewardTaskWatch10Sub.
  ///
  /// In en, this message translates to:
  /// **'Start 10 different series'**
  String get rewardTaskWatch10Sub;

  /// No description provided for @rewardTaskWatch25.
  ///
  /// In en, this message translates to:
  /// **'Watch 25 dramas'**
  String get rewardTaskWatch25;

  /// No description provided for @rewardTaskWatch25Sub.
  ///
  /// In en, this message translates to:
  /// **'Start 25 different series'**
  String get rewardTaskWatch25Sub;

  /// No description provided for @rewardTaskCollect5.
  ///
  /// In en, this message translates to:
  /// **'Collect 5 dramas'**
  String get rewardTaskCollect5;

  /// No description provided for @rewardTaskCollect5Sub.
  ///
  /// In en, this message translates to:
  /// **'Add 5 series to My List'**
  String get rewardTaskCollect5Sub;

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
  String rewardsTodayProgress(Object claimed, Object cap);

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
  String rewardsWatchProgress(Object into, Object block, Object coins);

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

  /// Ledger row meta line when the balance is already formatted for the locale.
  ///
  /// In en, this message translates to:
  /// **'{date} • Balance: {amount}'**
  String coinHistoryBalanceAmountLine(String date, String amount);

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

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{coins} coins ready to claim · today resets in {label}'**
  String missionsCoinsReadyHeader(int coins, String label);

  /// Added in F18 (UI l10n wiring)
  ///
  /// In en, this message translates to:
  /// **'{coins} coins from missions today · today resets in {label}'**
  String missionsCoinsEarnedHeader(int coins, String label);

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
  /// **'Finish an episode in 2 different worlds today.'**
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

  /// The notifications screen's own bar title. Short on purpose: at 320 and 2.0x the bar has to hold this title, a 48 dp action and the close X. The settings row keeps the longer word.
  ///
  /// In en, this message translates to:
  /// **'Alerts'**
  String get notificationsScreenTitle;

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

  /// Shown instead of a raw error when the history cannot be loaded.
  ///
  /// In en, this message translates to:
  /// **'Purchase history is unavailable right now. Please try again.'**
  String get purchaseHistoryUnavailable;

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
  /// **'Purchase successful! VIP features unlocked.'**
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
  /// **'YEARLY VIP PLAN'**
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

  /// No description provided for @paywallFeatureBonusCoins.
  ///
  /// In en, this message translates to:
  /// **'Bonus coins'**
  String get paywallFeatureBonusCoins;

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

  /// Discover shelf: series short enough to finish inside an hour
  ///
  /// In en, this message translates to:
  /// **'Finish in an hour'**
  String get moodShelfFinishInAnHour;

  /// Discover shelf: a starting point for a viewer who has finished nothing yet
  ///
  /// In en, this message translates to:
  /// **'Start here'**
  String get moodShelfStartHere;

  /// Discover shelf: the catalogue's own top ten
  ///
  /// In en, this message translates to:
  /// **'Top ten'**
  String get moodShelfTopTen;

  /// Genre results: the filter bar left nothing to show
  ///
  /// In en, this message translates to:
  /// **'No series match these filters'**
  String get genreFilterNoMatch;

  /// Genre results filter chip: no duration limit
  ///
  /// In en, this message translates to:
  /// **'Length: any'**
  String get genreFilterLengthAny;

  /// Genre results filter chip: series that finish within an hour
  ///
  /// In en, this message translates to:
  /// **'≤ 1 hour'**
  String get genreFilterLength1h;

  /// Genre results filter chip: series that finish within two hours
  ///
  /// In en, this message translates to:
  /// **'≤ 2 hours'**
  String get genreFilterLength2h;

  /// Genre results filter chip: no language limit
  ///
  /// In en, this message translates to:
  /// **'Language: any'**
  String get genreFilterLanguageAny;

  /// Genre results filter chip: any release status
  ///
  /// In en, this message translates to:
  /// **'Status: any'**
  String get genreFilterStatusAny;

  /// Genre results filter chip: finished series only
  ///
  /// In en, this message translates to:
  /// **'Complete'**
  String get genreFilterComplete;

  /// Genre results filter chip: series still being released
  ///
  /// In en, this message translates to:
  /// **'Releasing'**
  String get genreFilterReleasing;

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

  /// Semantics label for the mute button on a short while sound is on
  ///
  /// In en, this message translates to:
  /// **'Mute'**
  String get shortsMute;

  /// Semantics label for the mute button on a short while sound is off
  ///
  /// In en, this message translates to:
  /// **'Unmute'**
  String get shortsUnmute;

  /// Dialog title: remove one series from the watch history
  ///
  /// In en, this message translates to:
  /// **'Remove from history?'**
  String get myListRemoveFromHistoryTitle;

  /// Dialog body: names the series being removed from the watch history
  ///
  /// In en, this message translates to:
  /// **'“{title}” and its watch progress will be removed from your history.'**
  String myListRemoveFromHistoryBody(String title);

  /// Button: confirm removing one series from the watch history
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get myListRemoveConfirm;

  /// Toast when removing a series from the watch history fails
  ///
  /// In en, this message translates to:
  /// **'Could not remove — check your connection'**
  String get myListRemoveFailed;

  /// Dialog title: clear the whole watch history
  ///
  /// In en, this message translates to:
  /// **'Clear watch history?'**
  String get myListClearHistoryTitle;

  /// Dialog body: warns that clearing the watch history also removes resume positions
  ///
  /// In en, this message translates to:
  /// **'Everything in Recently Watched will be removed, including resume positions. This cannot be undone.'**
  String get myListClearHistoryBody;

  /// Button and link: clear the whole watch history
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get myListClearAll;

  /// Toast when the watch history was cleared
  ///
  /// In en, this message translates to:
  /// **'Watch history cleared'**
  String get myListHistoryCleared;

  /// Toast when clearing the watch history fails
  ///
  /// In en, this message translates to:
  /// **'Could not clear — check your connection'**
  String get myListClearFailed;

  /// Text the operating system shows in the biometric prompt when unlocking the app
  ///
  /// In en, this message translates to:
  /// **'Unlock HERO DRAMA'**
  String get appLockBiometricReason;

  /// Error under the sign-in buttons when linking a guest account did not go through
  ///
  /// In en, this message translates to:
  /// **'Sign-in was cancelled or failed'**
  String get appLockSignInCancelled;

  /// Warning shown to a guest account before it signs out and resets the app lock
  ///
  /// In en, this message translates to:
  /// **'You are browsing as a guest. Your My List, watch history, progress and coins are stored on this guest account only — if you sign out now they are lost for good, because a guest account cannot be signed back into.\n\nLink an account first to keep everything.'**
  String get appLockGuestSignOutWarning;

  /// Button: link the guest account to a Google account
  ///
  /// In en, this message translates to:
  /// **'Link an account with Google'**
  String get appLockLinkWithGoogle;

  /// Button: link the guest account to an Apple account
  ///
  /// In en, this message translates to:
  /// **'Link an account with Apple'**
  String get appLockLinkWithApple;

  /// Button: sign out of the guest account even though its data will be lost
  ///
  /// In en, this message translates to:
  /// **'Sign out & reset lock anyway'**
  String get appLockSignOutResetAnyway;

  /// Status word for a series that has finished airing, shown where an episode count would go
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get seriesStatusCompleted;

  /// Status word for a series that is still airing, shown where an episode count would go
  ///
  /// In en, this message translates to:
  /// **'Ongoing'**
  String get seriesStatusOngoing;

  /// Player overlay: the stream is loading
  ///
  /// In en, this message translates to:
  /// **'Buffering…'**
  String get playerBuffering;

  /// Discover list footer: loading more failed, tapping retries
  ///
  /// In en, this message translates to:
  /// **'Could not load more — retry'**
  String get discoverLoadMoreRetry;

  /// Corner badge on a poster: a new series
  ///
  /// In en, this message translates to:
  /// **'NEW'**
  String get seriesBadgeNew;

  /// Corner badge on a poster: a trending series
  ///
  /// In en, this message translates to:
  /// **'HOT'**
  String get seriesBadgeHot;

  /// Corner badge on a poster: exclusive to the app
  ///
  /// In en, this message translates to:
  /// **'EXCLUSIVE'**
  String get seriesBadgeExclusive;

  /// Corner badge on a poster: has a dub
  ///
  /// In en, this message translates to:
  /// **'DUBBED'**
  String get seriesBadgeDubbed;

  /// Screen-reader label for the app's spinner: announces that content is loading
  ///
  /// In en, this message translates to:
  /// **'Loading'**
  String get loading;

  /// Auth error shown to the viewer
  ///
  /// In en, this message translates to:
  /// **'That email address does not look right.'**
  String get authErrorInvalidEmail;

  /// Auth error shown to the viewer
  ///
  /// In en, this message translates to:
  /// **'This account has been disabled.'**
  String get authErrorUserDisabled;

  /// Auth error shown to the viewer
  ///
  /// In en, this message translates to:
  /// **'No account found for this email.'**
  String get authErrorUserNotFound;

  /// Auth error shown to the viewer
  ///
  /// In en, this message translates to:
  /// **'Incorrect email or password.'**
  String get authErrorWrongPassword;

  /// Auth error shown to the viewer
  ///
  /// In en, this message translates to:
  /// **'An account already exists for this email.'**
  String get authErrorEmailInUse;

  /// Auth error shown to the viewer
  ///
  /// In en, this message translates to:
  /// **'That password is too short or too simple.'**
  String get authErrorWeakPassword;

  /// Auth error shown to the viewer
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Try again in a little while.'**
  String get authErrorTooManyRequests;

  /// Auth error shown to the viewer
  ///
  /// In en, this message translates to:
  /// **'No connection. Check your network and try again.'**
  String get authErrorNetwork;

  /// Auth error shown to the viewer
  ///
  /// In en, this message translates to:
  /// **'Please sign in again to continue.'**
  String get authErrorRecentLogin;

  /// Auth error shown to the viewer
  ///
  /// In en, this message translates to:
  /// **'Sign-in did not work. Try again, or continue as Guest.'**
  String get authErrorGeneric;

  /// Auth error shown to the viewer
  ///
  /// In en, this message translates to:
  /// **'Google sign-in did not work. Continue as Guest meanwhile.'**
  String get authErrorGoogleFailed;

  /// Auth error shown to the viewer
  ///
  /// In en, this message translates to:
  /// **'Google sign-in is not available in this build. Continue as Guest meanwhile.'**
  String get authErrorGoogleNotSetUp;

  /// Auth error shown to the viewer
  ///
  /// In en, this message translates to:
  /// **'Google sign-in is not available right now. Continue as Guest meanwhile.'**
  String get authErrorGoogleMisconfigured;

  /// Auth error shown to the viewer
  ///
  /// In en, this message translates to:
  /// **'Apple sign-in is not available on this device. Use Google or continue as Guest.'**
  String get authErrorAppleUnavailable;

  /// Auth error shown to the viewer
  ///
  /// In en, this message translates to:
  /// **'Apple sign-in did not work. Try Google, or continue as Guest.'**
  String get authErrorAppleFailed;

  /// Arena social: the screen title
  ///
  /// In en, this message translates to:
  /// **'Arena · Social'**
  String get arenaSocialTitle;

  /// Arena social: the friends tab and the friend badge
  ///
  /// In en, this message translates to:
  /// **'Friends'**
  String get arenaSocialFriends;

  /// Arena social: the arena tab and the duel stage title
  ///
  /// In en, this message translates to:
  /// **'Arena'**
  String get arenaSocialArena;

  /// Arena social: the tea house tab
  ///
  /// In en, this message translates to:
  /// **'Tea house'**
  String get arenaSocialTeaHouse;

  /// Arena social: the hall of fame tab
  ///
  /// In en, this message translates to:
  /// **'Fame'**
  String get arenaSocialFame;

  /// Arena social: a friend card line
  ///
  /// In en, this message translates to:
  /// **'{name} · {days}-day streak · power {power}'**
  String arenaSocialFriendLine(String name, int days, int power);

  /// Arena social: the follow button when already following
  ///
  /// In en, this message translates to:
  /// **'Following'**
  String get arenaSocialFollowing;

  /// Arena social: the follow button
  ///
  /// In en, this message translates to:
  /// **'Follow'**
  String get arenaSocialFollow;

  /// Arena social: the like button when already liked
  ///
  /// In en, this message translates to:
  /// **'Liked'**
  String get arenaSocialLiked;

  /// Arena social: the like button
  ///
  /// In en, this message translates to:
  /// **'Like'**
  String get arenaSocialLike;

  /// Arena social: toast after sending an emote
  ///
  /// In en, this message translates to:
  /// **'Sent: {emote}'**
  String arenaSocialEmoteSent(String emote);

  /// Arena social: the emote button once it is used up for the day
  ///
  /// In en, this message translates to:
  /// **'Sent today'**
  String get arenaSocialEmoteUsed;

  /// Arena social: toast after sending a gift
  ///
  /// In en, this message translates to:
  /// **'Gift sent: {gift}'**
  String arenaSocialGiftSent(String gift);

  /// Arena social: the gift button
  ///
  /// In en, this message translates to:
  /// **'Send {gift}'**
  String arenaSocialSendGift(String gift);

  /// Arena social: the gift button once it is used up for the day
  ///
  /// In en, this message translates to:
  /// **'Sent today'**
  String get arenaSocialGiftUsed;

  /// Arena social: toast after claiming the duo quest, with the XP granted
  ///
  /// In en, this message translates to:
  /// **'Duo quest done, XP +{xp}'**
  String arenaSocialDuoDone(int xp);

  /// Arena social: the duo claim button once claimed
  ///
  /// In en, this message translates to:
  /// **'Claimed'**
  String get arenaSocialClaimed;

  /// Arena social: the duo claim button
  ///
  /// In en, this message translates to:
  /// **'Claim'**
  String get arenaSocialClaim;

  /// Arena social: the duo quest sentence
  ///
  /// In en, this message translates to:
  /// **'Duo quest today: each watch 1 episode with {name} ({watched} watched today)'**
  String arenaSocialDuoQuest(String name, int watched);

  /// Arena social: which round this is, and how many a day the arena runs
  ///
  /// In en, this message translates to:
  /// **'Round {round} of {perDay} today'**
  String arenaSocialRoundLine(int round, int perDay);

  /// Arena social: the word between the two power figures
  ///
  /// In en, this message translates to:
  /// **'VS'**
  String get arenaSocialVs;

  /// Arena social: the label over the opponent power
  ///
  /// In en, this message translates to:
  /// **'Opponent'**
  String get arenaSocialOpponent;

  /// Arena social: the button that joins the round
  ///
  /// In en, this message translates to:
  /// **'Join this round'**
  String get arenaSocialJoinRound;

  /// Arena social: toast after settling a won round
  ///
  /// In en, this message translates to:
  /// **'You win! XP +20'**
  String get arenaSocialWinXp;

  /// Arena social: toast after settling a lost round
  ///
  /// In en, this message translates to:
  /// **'Keep going'**
  String get arenaSocialKeepGoing;

  /// Arena social: the settle button
  ///
  /// In en, this message translates to:
  /// **'Settle this round'**
  String get arenaSocialSettleRound;

  /// Arena social: the result card heading when the round was won
  ///
  /// In en, this message translates to:
  /// **'Victory'**
  String get arenaSocialVictory;

  /// Arena social: the result card heading when the round was lost
  ///
  /// In en, this message translates to:
  /// **'Defeat'**
  String get arenaSocialDefeat;

  /// Arena social: the result card line when the round was won
  ///
  /// In en, this message translates to:
  /// **'You won this round'**
  String get arenaSocialWonRound;

  /// Arena social: the result card line when the round was lost
  ///
  /// In en, this message translates to:
  /// **'You lost this round, try the next one'**
  String get arenaSocialLostRound;

  /// Arena social: the two power figures side by side
  ///
  /// In en, this message translates to:
  /// **'Power {mine} : {opp}'**
  String arenaSocialPowerScore(int mine, int opp);

  /// Arena social: the season rank line
  ///
  /// In en, this message translates to:
  /// **'Season rank: {tier} ({points} pts)'**
  String arenaSocialSeasonRank(String tier, int points);

  /// Arena social: leaving a tea house
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get arenaSocialLeave;

  /// Arena social: a tea house with no room left
  ///
  /// In en, this message translates to:
  /// **'Full'**
  String get arenaSocialFull;

  /// Arena social: joining a tea house
  ///
  /// In en, this message translates to:
  /// **'Join'**
  String get arenaSocialJoin;

  /// Arena social: the tea house week line
  ///
  /// In en, this message translates to:
  /// **'This week {eps} / {goal} eps · {milestone}'**
  String arenaSocialTeaWeek(int eps, int goal, String milestone);

  /// Arena social: the tea house hint under the week line
  ///
  /// In en, this message translates to:
  /// **'Every episode you watch lights a lantern 🏮'**
  String get arenaSocialTeaLantern;

  /// Arena social: the hall of fame note
  ///
  /// In en, this message translates to:
  /// **'Hall of fame · names only, rewards are cosmetic'**
  String get arenaSocialFameNote;

  /// Arena social: the hall of fame second band
  ///
  /// In en, this message translates to:
  /// **'Ranks 6-10'**
  String get arenaSocialRanksSixToTen;

  /// Arena social: the hall of fame footer
  ///
  /// In en, this message translates to:
  /// **'Resets weekly · names and honours only'**
  String get arenaSocialFameFooter;

  /// Arena social: what power is made of, with the current streak
  ///
  /// In en, this message translates to:
  /// **'{streak, plural, =1{Power = minutes watched + episodes finished + streak bonus, capped daily. Current streak: 1 day.} other{Power = minutes watched + episodes finished + streak bonus, capped daily. Current streak: {streak} days.}}'**
  String arenaSocialPowerExplainer(int streak);

  /// Arena match: which round this is, and how many a day the arena runs
  ///
  /// In en, this message translates to:
  /// **'Round {round} of {total}'**
  String arenaMatchRoundOf(int round, int total);

  /// Arena match: the round clock line once the round is over
  ///
  /// In en, this message translates to:
  /// **'Round over'**
  String get arenaMatchRoundOver;

  /// Arena match: episodes watched this round, as the clock reads them
  ///
  /// In en, this message translates to:
  /// **'{clock} episodes'**
  String arenaMatchEpisodesWatched(String clock);

  /// Arena match: the settle button once the round is settled
  ///
  /// In en, this message translates to:
  /// **'Settled'**
  String get arenaMatchSettled;

  /// Arena match: the settle button
  ///
  /// In en, this message translates to:
  /// **'Settle this round'**
  String get arenaMatchSettle;

  /// Arena match: what to do before the round can be settled
  ///
  /// In en, this message translates to:
  /// **'Watch to power up'**
  String get arenaMatchWatchToPower;

  /// Arena match: what the watching was worth, as a multiplier
  ///
  /// In en, this message translates to:
  /// **'watching ×{factor} today'**
  String arenaMatchWatchFactor(String factor);

  /// Arena match: the line under the factor while the round is open
  ///
  /// In en, this message translates to:
  /// **'More watching, more power'**
  String get arenaMatchMoreWatching;

  /// Arena match: the note that the opponent is not a person
  ///
  /// In en, this message translates to:
  /// **'The opponent is simulated, not a live player.'**
  String get arenaMatchSimulatedOpponent;

  /// Arena match: the result card heading for a draw
  ///
  /// In en, this message translates to:
  /// **'DRAW'**
  String get arenaMatchDrawUpper;

  /// Arena match: the result card heading for a win
  ///
  /// In en, this message translates to:
  /// **'VICTORY'**
  String get arenaMatchVictoryUpper;

  /// Arena match: the result card heading for a loss
  ///
  /// In en, this message translates to:
  /// **'DEFEAT'**
  String get arenaMatchDefeatUpper;

  /// Arena match: the coins this round paid
  ///
  /// In en, this message translates to:
  /// **'+{coins} coins'**
  String arenaMatchCoinsWon(int coins);

  /// Arena match: the result line for a draw
  ///
  /// In en, this message translates to:
  /// **'Draw'**
  String get arenaMatchDraw;

  /// Arena match: the result line for a win
  ///
  /// In en, this message translates to:
  /// **'You won'**
  String get arenaMatchYouWon;

  /// Arena match: the result line for a loss
  ///
  /// In en, this message translates to:
  /// **'You lost'**
  String get arenaMatchYouLost;

  /// Arena match: the word between the two fighters
  ///
  /// In en, this message translates to:
  /// **'vs'**
  String get arenaMatchVsLower;

  /// Arena match: the label over the viewer power
  ///
  /// In en, this message translates to:
  /// **'My power'**
  String get arenaMatchMyPower;

  /// Arena match: the label over the opponent power
  ///
  /// In en, this message translates to:
  /// **'Opponent power'**
  String get arenaMatchOpponentPower;

  /// Arena match: the points the ladder credited for this round
  ///
  /// In en, this message translates to:
  /// **'Round {points} points'**
  String arenaMatchRoundPoints(int points);

  /// Arena match: what is left in the round pot
  ///
  /// In en, this message translates to:
  /// **'Shared pot: {left} left'**
  String arenaMatchSharedPot(int left);

  /// Arena match: the live pill on the duel stage
  ///
  /// In en, this message translates to:
  /// **'LIVE'**
  String get arenaMatchLive;

  /// Arena match: the rung line when there is no rung above
  ///
  /// In en, this message translates to:
  /// **'Top of the ladder'**
  String get arenaMatchTopOfLadder;

  /// Arena match: cheers used out of the allowance for the round
  ///
  /// In en, this message translates to:
  /// **'Cheers {cheers}/{max}'**
  String arenaMatchCheers(int cheers, int max);

  /// Arena match: why the episode just watched did not add power
  ///
  /// In en, this message translates to:
  /// **'That episode did not count. Play it through to count it.'**
  String get arenaMatchEpisodeNotCounted;

  /// Arena match: the power this visit has added so far
  ///
  /// In en, this message translates to:
  /// **'+{power} power this visit'**
  String arenaMatchSessionPower(int power);

  /// Arena match: where power comes from
  ///
  /// In en, this message translates to:
  /// **'Power comes from watching: every minute and every finished episode raise it'**
  String get arenaMatchPowerFromWatching;

  /// Arena match: the ladder card line - rung, tier and season points
  ///
  /// In en, this message translates to:
  /// **'Rung {rung} · {tier} · {points} pts'**
  String arenaMatchRungTierPoints(int rung, String tier, int points);

  /// Arena match: the ladder card line while there is a rung above
  ///
  /// In en, this message translates to:
  /// **'{episodes} episodes to the next rung · season ends in {days} days'**
  String arenaMatchToNextRungSeason(int episodes, int days);

  /// Arena match: the group mode goal line
  ///
  /// In en, this message translates to:
  /// **'Group goal {goal} episodes · you added {mine}'**
  String arenaMatchGroupGoal(int goal, int mine);

  /// Arena match: the cheer line once the round is over
  ///
  /// In en, this message translates to:
  /// **'This round is over'**
  String get arenaMatchRoundIsOver;

  /// Arena match: the cheer line once the allowance is used
  ///
  /// In en, this message translates to:
  /// **'Cheer limit reached'**
  String get arenaMatchCheerLimit;

  /// Arena match: how far the next rung is, with the singular spelled out
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 episode to the next rung} other{{n} episodes to the next rung}}'**
  String arenaMatchToNextRung(int n);

  /// Snake: the power-up toast name
  ///
  /// In en, this message translates to:
  /// **'POWER x2'**
  String get snakePowerDouble;

  /// Snake: the slow-down toast name
  ///
  /// In en, this message translates to:
  /// **'SLOW'**
  String get snakeSlow;

  /// Snake: the trap toast name
  ///
  /// In en, this message translates to:
  /// **'TRAP!'**
  String get snakeTrap;

  /// Snake: the banner while the controls are reversed
  ///
  /// In en, this message translates to:
  /// **'CONTROLS REVERSED!'**
  String get snakeControlsReversed;

  /// Snake: the power-up banner with its length
  ///
  /// In en, this message translates to:
  /// **'POWER 10s'**
  String get snakePowerTenSeconds;

  /// Snake: the slow-down banner
  ///
  /// In en, this message translates to:
  /// **'SLOW DOWN'**
  String get snakeSlowDown;

  /// Snake: a pickup that was missed
  ///
  /// In en, this message translates to:
  /// **'missed'**
  String get snakeMissed;

  /// Snake: a pickup effect ending
  ///
  /// In en, this message translates to:
  /// **'effect over'**
  String get snakeEffectOver;

  /// Snake: the close control
  ///
  /// In en, this message translates to:
  /// **'Close game'**
  String get snakeCloseGame;

  /// Snake: the screen title
  ///
  /// In en, this message translates to:
  /// **'Snake'**
  String get snakeTitle;

  /// Snake: the level badge
  ///
  /// In en, this message translates to:
  /// **'Lv {level}'**
  String snakeLevel(int level);

  /// Snake: the festive badge
  ///
  /// In en, this message translates to:
  /// **'FESTIVE'**
  String get snakeFestive;

  /// Snake: the resume control
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get snakeResume;

  /// Snake: the pause control
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get snakePause;

  /// Snake: the score label
  ///
  /// In en, this message translates to:
  /// **'SCORE'**
  String get snakeScoreLabel;

  /// Snake: the best-score label
  ///
  /// In en, this message translates to:
  /// **'BEST'**
  String get snakeBestLabel;

  /// Snake: the coins label
  ///
  /// In en, this message translates to:
  /// **'COINS'**
  String get snakeCoinsLabel;

  /// Snake: the board accessibility label
  ///
  /// In en, this message translates to:
  /// **'Game board, swipe to steer'**
  String get snakeBoardSemantics;

  /// Snake: the paused overlay heading
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get snakePaused;

  /// Snake: the paused overlay instruction
  ///
  /// In en, this message translates to:
  /// **'Tap to resume'**
  String get snakeTapToResume;

  /// Snake: the today label on the daily line
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get snakeToday;

  /// Snake: what to do on the first frame
  ///
  /// In en, this message translates to:
  /// **'Swipe to start'**
  String get snakeSwipeToStart;

  /// Snake: the rules sheet title
  ///
  /// In en, this message translates to:
  /// **'How to play'**
  String get snakeHowToPlay;

  /// Snake: the gold lantern rule
  ///
  /// In en, this message translates to:
  /// **'Gold lantern: 10s power-up, double points, smash pillars'**
  String get snakeGoldLantern;

  /// Snake: the ice lantern rule
  ///
  /// In en, this message translates to:
  /// **'Ice: slows the dragon'**
  String get snakeIceLantern;

  /// Snake: the purple lantern rule
  ///
  /// In en, this message translates to:
  /// **'Purple: trap, faster and reversed'**
  String get snakePurpleLantern;

  /// Snake: closing the rules sheet
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get snakeGotIt;

  /// Snake: the game-over heading
  ///
  /// In en, this message translates to:
  /// **'Game over'**
  String get snakeGameOver;

  /// Snake: the play-again button
  ///
  /// In en, this message translates to:
  /// **'Play again'**
  String get snakePlayAgain;

  /// Snake: the direction pad accessibility label
  ///
  /// In en, this message translates to:
  /// **'Direction pad, drag to steer'**
  String get snakePadSemantics;

  /// Match-3: the chain popup, with the chain multiplier
  ///
  /// In en, this message translates to:
  /// **'CHAIN x{n}!'**
  String match3Chain(int n);

  /// Match-3: the level-complete popup, with the bonus
  ///
  /// In en, this message translates to:
  /// **'GOAL +{bonus}'**
  String match3GoalBanner(int bonus);

  /// Match-3: the new-level popup. The English keeps its trailing space: the screen used to concatenate the word, the number and an empty string, and the space before that empty string was part of what it drew
  ///
  /// In en, this message translates to:
  /// **'LEVEL {level} '**
  String match3LevelBanner(int level);

  /// Match-3: the best score on this device
  ///
  /// In en, this message translates to:
  /// **'Best {best}'**
  String match3BestLine(int best);

  /// Match-3: coins earned today against the daily cap
  ///
  /// In en, this message translates to:
  /// **'Today {earned} / {cap}'**
  String match3TodayLine(int earned, int cap);

  /// Match-3: the board had no moves left and was reshuffled
  ///
  /// In en, this message translates to:
  /// **'RESHUFFLE!'**
  String get match3Reshuffle;

  /// Match-3: the score chip label
  ///
  /// In en, this message translates to:
  /// **'SCORE'**
  String get match3ScoreLabel;

  /// Match-3: the moves chip label
  ///
  /// In en, this message translates to:
  /// **'MOVES'**
  String get match3MovesLabel;

  /// Match-3: the level chip label
  ///
  /// In en, this message translates to:
  /// **'LEVEL'**
  String get match3LevelLabel;

  /// Match-3: the coins chip label
  ///
  /// In en, this message translates to:
  /// **'COINS'**
  String get match3CoinsLabel;

  /// Match-3: the goal progress label
  ///
  /// In en, this message translates to:
  /// **'Goal'**
  String get match3GoalLabel;

  /// Match-3: the banner over the board when the goal is met
  ///
  /// In en, this message translates to:
  /// **'GOAL REACHED!'**
  String get match3GoalReached;

  /// Match-3: the screen title
  ///
  /// In en, this message translates to:
  /// **'Match-3'**
  String get match3Title;

  /// Match-3: the rules sheet title
  ///
  /// In en, this message translates to:
  /// **'How to play'**
  String get match3HowToPlayTitle;

  /// Match-3: closing the rules sheet
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get match3GotIt;

  /// Match-3: the game-over heading
  ///
  /// In en, this message translates to:
  /// **'Out of moves'**
  String get match3OutOfMoves;

  /// Match-3: the level reached on the game-over card
  ///
  /// In en, this message translates to:
  /// **'Level'**
  String get match3ReachedLevel;

  /// Match-3: the score on the game-over card
  ///
  /// In en, this message translates to:
  /// **'Score'**
  String get match3Score;

  /// Match-3: the play-again button
  ///
  /// In en, this message translates to:
  /// **'Play again'**
  String get match3PlayAgain;

  /// Arena fx: the popup over the fighter when watching pays
  ///
  /// In en, this message translates to:
  /// **'+{gain} POWER'**
  String arenaFxPowerGain(int gain);

  /// Arena fx: the round banner at the start of a duel
  ///
  /// In en, this message translates to:
  /// **'ROUND {round}'**
  String arenaFxRoundBanner(int round);

  /// Arena fx: the banner that starts the duel
  ///
  /// In en, this message translates to:
  /// **'FIGHT'**
  String get arenaFxFight;

  /// Arena screen: the arena is closed to this viewer
  ///
  /// In en, this message translates to:
  /// **'The arena is not open yet'**
  String get arenaNotOpenYet;

  /// Arena screen: the compete tab
  ///
  /// In en, this message translates to:
  /// **'Compete'**
  String get arenaTabCompete;

  /// Arena screen: the button that opens the arena
  ///
  /// In en, this message translates to:
  /// **'Enter the arena'**
  String get arenaEnter;

  /// Arena screen: the country rankings heading
  ///
  /// In en, this message translates to:
  /// **'Rankings by country'**
  String get arenaRankingsByCountry;

  /// Arena mute button: the tooltip while muted, offering sound
  ///
  /// In en, this message translates to:
  /// **'Sound on'**
  String get arenaSoundOn;

  /// Arena mute button: the tooltip while playing
  ///
  /// In en, this message translates to:
  /// **'Mute'**
  String get arenaMute;

  /// Gold seal: the stamp that lands when a series is finished
  ///
  /// In en, this message translates to:
  /// **'The End'**
  String get sealTheEnd;

  /// Gold seal: the title just earned, under the stamp
  ///
  /// In en, this message translates to:
  /// **'Title earned: {title}'**
  String sealTitleEarned(String title);

  /// Gold seal: the title for 5 finished series
  ///
  /// In en, this message translates to:
  /// **'Rookie'**
  String get sealRank1;

  /// Gold seal: the title for 10 finished series
  ///
  /// In en, this message translates to:
  /// **'Rising star'**
  String get sealRank2;

  /// Gold seal: the title for 15 finished series
  ///
  /// In en, this message translates to:
  /// **'Drama regular'**
  String get sealRank3;

  /// Gold seal: the title for 20 finished series
  ///
  /// In en, this message translates to:
  /// **'Binge master'**
  String get sealRank4;

  /// Gold seal: the title for 25 finished series and beyond
  ///
  /// In en, this message translates to:
  /// **'Drama legend'**
  String get sealRank5;

  /// Home bubble: the offer that pays a coin when tapped
  ///
  /// In en, this message translates to:
  /// **'+1 coin'**
  String get bubbleCoinEarned;

  /// Home bubble: the offer once the day's bubble coins are spent
  ///
  /// In en, this message translates to:
  /// **'Daily bubble coins used'**
  String get bubbleCoinsUsed;

  /// Bond diary: the constellation card heading, with the character name
  ///
  /// In en, this message translates to:
  /// **'{name}\'s star map'**
  String bondStarMap(String name);

  /// Bond diary: stars earned out of the total, and the bond title
  ///
  /// In en, this message translates to:
  /// **'{stars} / {total} stars · {title}'**
  String bondStarsLine(int stars, int total, String title);

  /// Share card: the button that shares the poster image
  ///
  /// In en, this message translates to:
  /// **'Share image'**
  String get shareImage;

  /// Recap gallery: the line before any series is finished
  ///
  /// In en, this message translates to:
  /// **'No stamps yet. Finish a drama and your mood is recorded here.'**
  String get recapNoStamps;

  /// Recap gallery: how many stamps, with no mood word to report
  ///
  /// In en, this message translates to:
  /// **'{seals, plural, =1{You have 1 stamp.} other{You have {seals} stamps.}}'**
  String recapStampLine(int seals);

  /// Recap gallery: how many stamps, and the mood that came up most
  ///
  /// In en, this message translates to:
  /// **'{seals, plural, =1{You have 1 stamp, most often feeling \"{top}\".} other{You have {seals} stamps, most often feeling \"{top}\".}}'**
  String recapStampLineTop(int seals, String top);

  /// Progress screen: the button that opens the recap gallery
  ///
  /// In en, this message translates to:
  /// **'Spoiler-free recap · Scene gallery'**
  String get progressRecapOpen;

  /// Progress screen: the share card title
  ///
  /// In en, this message translates to:
  /// **'My year in drama'**
  String get progressYearTitle;

  /// Progress screen: the year card line
  ///
  /// In en, this message translates to:
  /// **'{eps} episodes · {series} series · {streak}-day streak · {stamps} stamps'**
  String progressYearLine(int eps, int series, int streak, int stamps);

  /// Progress screen: the button that opens the year card
  ///
  /// In en, this message translates to:
  /// **'Create my year card'**
  String get progressYearButton;

  /// Progress screen: total experience earned
  ///
  /// In en, this message translates to:
  /// **'{total} XP total'**
  String progressTotalXp(int total);

  /// Progress screen: stars earned out of the total, and the seal title
  ///
  /// In en, this message translates to:
  /// **'{stars} / {total} stars · {title}'**
  String progressStarsLine(int stars, int total, String title);

  /// Progress screen: the level badge
  ///
  /// In en, this message translates to:
  /// **'Lv {level}'**
  String progressLevel(int level);

  /// Progress screen: the level-up card heading
  ///
  /// In en, this message translates to:
  /// **'Level up!'**
  String get progressLevelUp;

  /// Character choice: the screen title
  ///
  /// In en, this message translates to:
  /// **'Choose your companion'**
  String get choiceTitle;

  /// Character choice: the line under the title
  ///
  /// In en, this message translates to:
  /// **'Same app, same dramas. You can change this anytime in Profile.'**
  String get choiceSubtitle;

  /// Character choice: the button that opens the taste quiz
  ///
  /// In en, this message translates to:
  /// **'Not sure? Take the 5-question quiz'**
  String get choiceQuiz;

  /// Character choice: the button on the Classic page
  ///
  /// In en, this message translates to:
  /// **'Enter Classic mode'**
  String get choiceEnterClassic;

  /// Character choice: the button that picks a companion, with their name
  ///
  /// In en, this message translates to:
  /// **'Walk with {name}'**
  String choiceWalkWith(String name);

  /// Character choice: the link that picks Classic instead
  ///
  /// In en, this message translates to:
  /// **'Classic mode (no companion)'**
  String get choiceClassicNoCompanion;

  /// Character choice: the Classic banner heading
  ///
  /// In en, this message translates to:
  /// **'Classic'**
  String get choiceClassicBanner;

  /// Character choice: the Classic banner line
  ///
  /// In en, this message translates to:
  /// **'Just watch. Every feature stays.'**
  String get choiceClassicJustWatch;

  /// Character choice: the heading over the companion strip
  ///
  /// In en, this message translates to:
  /// **'Or choose a companion (optional)'**
  String get choiceOrCompanion;

  /// Character choice: the Classic card heading
  ///
  /// In en, this message translates to:
  /// **'Classic mode'**
  String get choiceClassicMode;

  /// Character choice: the Classic card line
  ///
  /// In en, this message translates to:
  /// **'No companion, every feature stays'**
  String get choiceClassicNote;

  /// Recap gallery: the screen title
  ///
  /// In en, this message translates to:
  /// **'Recap · Gallery'**
  String get recapTitle;

  /// Recap gallery: the first tab
  ///
  /// In en, this message translates to:
  /// **'Spoiler-free recap'**
  String get recapTabRecap;

  /// Recap gallery: the second tab
  ///
  /// In en, this message translates to:
  /// **'Scene gallery'**
  String get recapTabGallery;

  /// Recap gallery: the note under the mood chips
  ///
  /// In en, this message translates to:
  /// **'Moods only, no spoilers.'**
  String get recapMoodsOnly;

  /// Recap gallery: what the empty gallery says
  ///
  /// In en, this message translates to:
  /// **'Finish a drama and its poster joins the gallery'**
  String get recapGalleryEmpty;

  /// Scene unlocks card: the heading
  ///
  /// In en, this message translates to:
  /// **'Scenes'**
  String get sceneUnlocksTitle;

  /// Scene unlocks card: the level that opens the next scene
  ///
  /// In en, this message translates to:
  /// **'Level {level}'**
  String sceneUnlocksLevel(int level);

  /// Scene unlocks card: the next scene and how far away it is
  ///
  /// In en, this message translates to:
  /// **'{levels, plural, =1{Next: {title}, 1 level to go} other{Next: {title}, {levels} levels to go}}'**
  String sceneUnlocksNext(int levels, String title);

  /// Scene unlocks card: a scene the viewer has already opened
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get sceneUnlocksOpen;

  /// Long-press menu on the back control: go home
  ///
  /// In en, this message translates to:
  /// **'Back to home'**
  String get peekBackHome;

  /// Long-press menu on the back control: change world
  ///
  /// In en, this message translates to:
  /// **'Change world'**
  String get peekChangeWorld;

  /// Accessory sheet: the accessory the companion is wearing
  ///
  /// In en, this message translates to:
  /// **'Equipped'**
  String get companionEquipped;

  /// Accessory sheet: an accessory bought but not worn
  ///
  /// In en, this message translates to:
  /// **'Owned'**
  String get companionOwned;

  /// Accessory sheet: an accessory price in coins
  ///
  /// In en, this message translates to:
  /// **'{coins} coins'**
  String companionCoins(int coins);

  /// Accessory sheet: the heading, with the companion name
  ///
  /// In en, this message translates to:
  /// **'{name}\'s accessories'**
  String companionAccessories(String name);

  /// Onboarding hero art: episode badge
  ///
  /// In en, this message translates to:
  /// **'EP 12'**
  String get onbHeroEpisode12;

  /// Onboarding hero art: resume label
  ///
  /// In en, this message translates to:
  /// **'Continue Watching'**
  String get onbHeroContinue;

  /// Onboarding hero art: episode badge
  ///
  /// In en, this message translates to:
  /// **'EP 7'**
  String get onbHeroEpisode7;

  /// Onboarding hero art: daily coins chip
  ///
  /// In en, this message translates to:
  /// **'Daily coins'**
  String get onbHeroDailyCoins;

  /// Onboarding hero art: unlock chip
  ///
  /// In en, this message translates to:
  /// **'Unlock episodes'**
  String get onbHeroUnlock;

  /// Splash: the skip hint
  ///
  /// In en, this message translates to:
  /// **'Tap to skip'**
  String get splashTapToSkip;

  /// Sound settings: night reading mode
  ///
  /// In en, this message translates to:
  /// **'Night reading mode'**
  String get soundNightReading;

  /// Sound settings: cinema mode
  ///
  /// In en, this message translates to:
  /// **'Cinema mode'**
  String get soundCinema;

  /// Sound settings: flying comments
  ///
  /// In en, this message translates to:
  /// **'Flying comments'**
  String get soundDanmaku;

  /// Watch party lobby: the heading
  ///
  /// In en, this message translates to:
  /// **'Watch together'**
  String get watchTogether;

  /// Watch party lobby: no drama chosen yet
  ///
  /// In en, this message translates to:
  /// **'No drama picked yet'**
  String get watchNoDrama;

  /// Trial screen: the free trial line, with days left
  ///
  /// In en, this message translates to:
  /// **'Free trial · {days} days'**
  String trialFreeDays(int days);

  /// Scrapbook: the screen title
  ///
  /// In en, this message translates to:
  /// **'Scrapbook · your drama memories'**
  String get scrapbookTitle;

  /// Coin history: the net figure for a day
  ///
  /// In en, this message translates to:
  /// **'Net'**
  String get coinHistoryNet;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
