// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'HERO DRAMA';

  @override
  String get settings => 'الإعدادات';

  @override
  String get language => 'اللغة';

  @override
  String get selectLanguage => 'اختيار اللغة';

  @override
  String languageChanged(String languageName) {
    return 'تم تغيير اللغة إلى $languageName';
  }

  @override
  String failedToChangeLanguage(String error) {
    return 'فشل تغيير اللغة: $error';
  }

  @override
  String get selectFromGallery => 'اختيار من المعرض';

  @override
  String get uploadAndEdit => 'رفع وتعديل';

  @override
  String get pleaseSelectImageFirst => 'يرجى اختيار صورة أولًا';

  @override
  String get featured => 'المميزة';

  @override
  String get pro => 'Pro';

  @override
  String get darkMode => 'الوضع الداكن';

  @override
  String get lightMode => 'الوضع الفاتح';

  @override
  String get rewardDailyCheckIn => 'تسجيل الحضور اليومي';

  @override
  String rewardDailyCheckInToday(int amount) {
    return '✦ $amount اليوم';
  }

  @override
  String rewardDailyCheckInTomorrowHint(int amount) {
    return 'سجّل حضورك غدًا لتحصل على ✦ $amount';
  }

  @override
  String get rewardClaimed => 'تم الاستلام';

  @override
  String get rewardClaim => 'استلام';

  @override
  String get rewardShare => 'مشاركة';

  @override
  String rewardCreditsEarned(int count) {
    return '+$count نقطة';
  }

  @override
  String rewardCreditsEarnedPlural(int count) {
    return '+$count نقاط';
  }

  @override
  String get rewardAlreadyClaimedToday => 'تم الاستلام اليوم بالفعل';

  @override
  String get rewardLimitReached => 'وصلت إلى حد اليوم';

  @override
  String get rewardActionFailed => 'تعذّر إكمال المكافأة. حاول مرة أخرى.';

  @override
  String get rewardDailyShareCreation => 'مشاركة إبداع يومي';

  @override
  String rewardPerShareSuffix(int maxShares) {
    return ' / مشاركة، بحد أقصى $maxShares';
  }

  @override
  String rewardShareEarnedFooter(int maxPerDay, int earnedSoFar) {
    return 'يمكنك كسب ما يصل إلى ✦ $maxPerDay يوميًا من المشاركة؛ وقد كسبت حتى الآن ✦ $earnedSoFar.';
  }

  @override
  String get rewardView => 'عرض';

  @override
  String get rewardInviteNewFriend => 'دعوة صديق جديد';

  @override
  String get rewardPerFriendSuffix => ' / صديق';

  @override
  String rewardInviteFriendsFooter(int maxFriends, int invitedCount) {
    return 'يمكنك دعوة ما يصل إلى $maxFriends أصدقاء لكسب مزايا Pro، وقد دعوت حتى الآن $invitedCount.';
  }

  @override
  String get rewardInvite => 'دعوة';

  @override
  String settingsProfileFriendsPlaceholder(int count) {
    return '$count أصدقاء';
  }

  @override
  String get settingsProfileUpgradeSubtitle =>
      'حلقات غير محدودة وبدون إعلانات ودراما حصرية';

  @override
  String get settingsProfileProSubtitle =>
      'حلقات غير محدودة وبدون إعلانات مفتوحة';

  @override
  String get settingsProfileUpgrade => 'ترقية';

  @override
  String get settingsPromoBannerTitle => 'اشترك في Pro';

  @override
  String get settingsProBannerTitle => 'عضو VIP';

  @override
  String get settingsContactUs => 'اتصل بنا';

  @override
  String get settingsProfileSignIn => 'تسجيل الدخول';

  @override
  String get settingsProfileInvite => 'دعوة';

  @override
  String get weeklyStreakSectionTitle => 'سلسلة الأسبوع';

  @override
  String get weeklyStreakClaimGift => 'استلام';

  @override
  String get weeklyStreakClaimed => 'تم الاستلام';

  @override
  String get weeklyStreakDayMon => 'الاثنين';

  @override
  String get weeklyStreakDayTue => 'الثلاثاء';

  @override
  String get weeklyStreakDayWed => 'الأربعاء';

  @override
  String get weeklyStreakDayThu => 'الخميس';

  @override
  String get weeklyStreakDayFri => 'الجمعة';

  @override
  String get weeklyStreakDaySat => 'السبت';

  @override
  String get weeklyStreakDaySun => 'الأحد';

  @override
  String get weeklyStreakModalTitle => 'هدية الأسبوع';

  @override
  String get weeklyStreakModalBody => 'لقد زرتنا كل يوم هذا الأسبوع!';

  @override
  String weeklyStreakModalReward(int count) {
    return '+$count نقطة مجانية';
  }

  @override
  String get weeklyStreakModalFootnote => 'أُضيفت إلى رصيد مزايا Pro الخاص بك.';

  @override
  String get weeklyStreakCollect => 'اجمع النقاط';

  @override
  String get weeklyStreakCollecting => 'جارٍ الجمع…';

  @override
  String weeklyStreakSuccess(int count) {
    return 'أُضيفت $count نقطة مجانية!';
  }

  @override
  String get weeklyStreakClaimFailed => 'تعذّر استلام المكافأة. حاول لاحقًا.';

  @override
  String get weeklyStreakUnavailable => 'مكافأة الأسبوع غير متاحة.';

  @override
  String get reminder => 'تذكير';

  @override
  String get notifications => 'الإشعارات';

  @override
  String get notificationsEnabled => 'الإشعارات مفعّلة';

  @override
  String get notificationsDisabled =>
      'الإشعارات معطّلة. يمكنك تفعيلها من إعدادات جهازك.';

  @override
  String get notificationsDisabledShort => 'معطّلة';

  @override
  String get notificationSettingsDescription =>
      'إدارة تفضيلات الإشعارات الفورية';

  @override
  String get pushNotifications => 'الإشعارات الفورية';

  @override
  String get redeemCode => 'استرداد رمز';

  @override
  String get rateUs => 'قيّمنا';

  @override
  String get support => 'الدعم';

  @override
  String get restorePurchase => 'استعادة المشتريات';

  @override
  String get chatHistory => 'سجل المحادثات';

  @override
  String get termsOfUse => 'شروط الاستخدام';

  @override
  String get privacyPolicy => 'سياسة الخصوصية';

  @override
  String get followUsOnInstagram => 'تابعنا على Instagram';

  @override
  String get followUsOnFacebook => 'تابعنا على Facebook';

  @override
  String get followUsOnX => 'تابعنا على X';

  @override
  String get followUsOnTiktok => 'تابعنا على TikTok';

  @override
  String get initializingServices => 'جارٍ تهيئة الخدمات...';

  @override
  String get loadingConfiguration => 'جارٍ تحميل الإعدادات...';

  @override
  String get ready => 'جاهز!';

  @override
  String get retry => 'إعادة المحاولة';

  @override
  String get selectPhoto => 'اختيار صورة';

  @override
  String get takeAPicture => 'التقاط صورة';

  @override
  String get recentlyUsed => 'المستخدمة مؤخرًا';

  @override
  String get uploadFromGallery => 'الرفع من المعرض';

  @override
  String get continueButton => 'متابعة';

  @override
  String get describeWhatYouWant => 'صِف ما تريده';

  @override
  String get inputPromptHintExample =>
      'مثال: «اجعله أكثر سطوعًا» أو «أزِل الخلفية»';

  @override
  String get writeYourPromptToEditThisImage => 'اكتب وصفك لتعديل هذه الصورة';

  @override
  String get uploadedImage => 'الصورة المرفوعة';

  @override
  String errorLoadingChat(String error) {
    return 'خطأ في تحميل المحادثة: $error';
  }

  @override
  String get chatDeleted => 'تم حذف المحادثة';

  @override
  String errorDeletingChat(String error) {
    return 'خطأ في حذف المحادثة: $error';
  }

  @override
  String get noChatHistory => 'لا يوجد سجل محادثات';

  @override
  String get yourChatConversationsWillAppearHere => 'ستظهر محادثاتك هنا';

  @override
  String messages(num count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.compact(
      locale: localeName,
    );
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString رسالة',
      two: 'رسالتان',
      one: 'رسالة واحدة',
      zero: 'لا رسائل',
    );
    return '$_temp0';
  }

  @override
  String get justNow => 'الآن';

  @override
  String minutesAgo(int minutes) {
    return 'قبل $minutes دقيقة';
  }

  @override
  String hoursAgo(int hours) {
    return 'قبل $hours ساعة';
  }

  @override
  String get yesterday => 'أمس';

  @override
  String daysAgo(int days) {
    return 'قبل $days يوم';
  }

  @override
  String get signInSignUp => 'تسجيل الدخول / إنشاء حساب';

  @override
  String get continueWithGoogle => 'المتابعة باستخدام Google';

  @override
  String get continueWithApple => 'المتابعة باستخدام Apple';

  @override
  String get continueWithEmail => 'المتابعة باستخدام البريد الإلكتروني';

  @override
  String get saveYourEditsAndSyncAcrossDevices =>
      'احفظ تعديلاتك وزامِنها عبر أجهزتك';

  @override
  String get userIdCopiedToClipboard => 'تم نسخ معرّف المستخدم إلى الحافظة';

  @override
  String get deleteAccount => 'حذف الحساب';

  @override
  String get deleteAccountTitle => 'حذف الحساب؟';

  @override
  String get deleteAccountWarning =>
      'سيؤدي هذا إلى حذف حسابك وجميع البيانات المرتبطة به نهائيًا، بما في ذلك سجل المشاهدة والمفضلة والتقدم والعملات والملف الشخصي. لن يتم إلغاء اشتراك متجر نشط تلقائيًا. لا يمكن التراجع عن هذا الإجراء.';

  @override
  String get deleteAccountConfirm => 'حذف حسابي';

  @override
  String get deleteAccountCancel => 'إلغاء';

  @override
  String get deleteAccountSuccess => 'تم إرسال طلب حذف حسابك';

  @override
  String get deleteAccountFailed =>
      'تعذّر إرسال طلب حذف الحساب. حاول مرة أخرى.';

  @override
  String get deleteAccountProcessing => 'جارٍ إرسال طلب الحذف…';

  @override
  String get signedOutSuccessfully => 'تم تسجيل الخروج بنجاح';

  @override
  String get successfullySignedInWithGoogle =>
      'تم تسجيل الدخول باستخدام Google بنجاح';

  @override
  String get googleSignInCancelledOrFailed =>
      'تم إلغاء تسجيل الدخول بـ Google أو فشل';

  @override
  String errorSigningInWithGoogle(String error) {
    return 'خطأ في تسجيل الدخول باستخدام Google: $error';
  }

  @override
  String get appleSignInOnlyAvailableOnIOS =>
      'تسجيل الدخول بـ Apple متاح فقط على iOS وmacOS';

  @override
  String get successfullySignedInWithApple =>
      'تم تسجيل الدخول باستخدام Apple بنجاح';

  @override
  String get appleSignInCancelledOrFailed =>
      'تم إلغاء تسجيل الدخول بـ Apple أو فشل';

  @override
  String errorSigningInWithApple(String error) {
    return 'خطأ في تسجيل الدخول باستخدام Apple: $error';
  }

  @override
  String get emailAuthentication => 'المصادقة بالبريد الإلكتروني';

  @override
  String get signInOrCreateNewAccount => 'سجّل الدخول أو أنشئ حسابًا جديدًا';

  @override
  String get signIn => 'تسجيل الدخول';

  @override
  String get register => 'إنشاء حساب';

  @override
  String get email => 'البريد الإلكتروني';

  @override
  String get enterYourEmail => 'أدخل بريدك الإلكتروني';

  @override
  String get pleaseEnterYourEmail => 'يرجى إدخال بريدك الإلكتروني';

  @override
  String get pleaseEnterValidEmail => 'يرجى إدخال بريد إلكتروني صالح';

  @override
  String get password => 'كلمة المرور';

  @override
  String get enterYourPassword => 'أدخل كلمة المرور';

  @override
  String get pleaseEnterYourPassword => 'يرجى إدخال كلمة المرور';

  @override
  String get passwordMustBeAtLeast6Characters =>
      'يجب أن تكون كلمة المرور 6 أحرف على الأقل';

  @override
  String get confirmPassword => 'تأكيد كلمة المرور';

  @override
  String get enterPasswordAgain => 'أدخل كلمة المرور مرة أخرى';

  @override
  String get createAPassword => 'أنشئ كلمة مرور';

  @override
  String get reEnterYourPassword => 'أعد إدخال كلمة المرور';

  @override
  String get pleaseEnterAPassword => 'يرجى إدخال كلمة مرور';

  @override
  String get passwordsDoNotMatch => 'كلمتا المرور غير متطابقتين';

  @override
  String get forgotPassword => 'نسيت كلمة المرور؟';

  @override
  String get successfullySignedIn => 'تم تسجيل الدخول بنجاح';

  @override
  String get signInFailed =>
      'فشل تسجيل الدخول. يرجى التحقق من بريدك الإلكتروني وكلمة المرور.';

  @override
  String error(String error) {
    return 'خطأ: $error';
  }

  @override
  String get accountCreatedSuccessfully =>
      'تم إنشاء الحساب بنجاح! يرجى التحقق من بريدك الإلكتروني للتفعيل.';

  @override
  String get registrationFailed => 'فشل إنشاء الحساب. حاول مرة أخرى.';

  @override
  String get pleaseEnterValidEmailAddress =>
      'يرجى إدخال عنوان بريد إلكتروني صالح';

  @override
  String get passwordResetEmailSent =>
      'تم إرسال بريد إعادة تعيين كلمة المرور! يرجى التحقق من صندوق الوارد.';

  @override
  String get failedToSendPasswordResetEmail =>
      'فشل إرسال بريد إعادة تعيين كلمة المرور. حاول مرة أخرى.';

  @override
  String get getStarted => 'ابدأ الآن';

  @override
  String get byContinuingYouAcceptOur => 'بالمتابعة، أنت توافق على ';

  @override
  String get termsOfService => 'شروط الخدمة';

  @override
  String get andAcknowledgeReceiptOfOur => ' وتقرّ بأنك اطّلعت على ';

  @override
  String get welcomeToAiMusicMaker => 'مرحبًا بك في HERO DRAMA!';

  @override
  String get customizeYourExperience => 'خصّص تجربتك';

  @override
  String get privacyConsentDescription =>
      'نستخدم تقنيات تتبّع إما ضرورية لعمل التطبيق بشكل صحيح أو تُستخدم لإنتاج إحصاءات مجمّعة. وبموافقتك، سنستخدم نحن وشركاؤنا من الجهات الخارجية أيضًا تقنيات التتبّع لتحسين تجربتك داخل التطبيق، ولتقديم خدمات مخصصة وإعلانات موجّهة لك. لمنح موافقتك، اضغط «قبول الكل والمتابعة».';

  @override
  String get privacyConsentAlternative =>
      'بدلًا من ذلك، يمكنك تخصيص إعدادات الخصوصية بالضغط على «تخصيص التفضيلات»، أو بالانتقال إلى إعدادات الخصوصية في أي وقت. إذا كنت لا تريد منا استخدام تقنيات التتبّع غير التقنية، فاضغط «رفض».';

  @override
  String get forMoreInformationAboutHowWeProcess =>
      'لمزيد من المعلومات حول كيفية معالجتنا لبياناتك الشخصية عبر تقنيات التتبّع، ألقِ نظرة على ';

  @override
  String get acceptAllAndContinue => 'قبول الكل والمتابعة';

  @override
  String get refuse => 'رفض';

  @override
  String get customizePreferences => 'تخصيص التفضيلات';

  @override
  String get processingSubscription => 'جارٍ معالجة الاشتراك...';

  @override
  String get userNotAuthenticated => 'المستخدم غير مُصادق عليه';

  @override
  String errorLoadingChatHistory(String error) {
    return 'خطأ في تحميل سجل المحادثات: $error';
  }

  @override
  String get notSignedIn => 'غير مسجّل الدخول';

  @override
  String get user => 'المستخدم';

  @override
  String get userId => 'معرّف المستخدم';

  @override
  String get signOut => 'تسجيل الخروج';

  @override
  String get selectGenre => 'اختيار النوع';

  @override
  String get selectMood => 'اختيار المزاج';

  @override
  String get moodHappy => 'سعيد';

  @override
  String get moodSad => 'حزين';

  @override
  String get moodEnergetic => 'مفعم بالطاقة';

  @override
  String get moodRomantic => 'رومانسي';

  @override
  String get moodChill => 'هادئ';

  @override
  String get moodMelancholic => 'كئيب';

  @override
  String get moodUplifting => 'مبهج';

  @override
  String get moodDark => 'مظلم';

  @override
  String get moodPeaceful => 'مسالم';

  @override
  String get moodIntense => 'مشحون';

  @override
  String get moodDreamy => 'حالم';

  @override
  String get moodNostalgic => 'حنين';

  @override
  String get tabHome => 'الرئيسية';

  @override
  String get tabSearch => 'بحث';

  @override
  String get tabPlaylist => 'قائمة التشغيل';

  @override
  String get settingsStreamingQuality => 'جودة البث';

  @override
  String get settingsQualityStandard => 'قياسية';

  @override
  String get settingsQualityHigh => 'عالية';

  @override
  String get settingsCarModeDefault => 'وضع السيارة افتراضيًا';

  @override
  String get tabCreate => 'إنشاء';

  @override
  String get tabExplore => 'استكشاف';

  @override
  String get tabLibrary => 'المكتبة';

  @override
  String get pressAgainToExit => 'اضغط رجوع مرة أخرى للخروج';

  @override
  String get exploreRecentPublicTitle => 'مسلسلات جديدة';

  @override
  String get hotPlaylists => 'قوائم رائجة';

  @override
  String get topArtists => 'أشهر الممثلين';

  @override
  String get newReleases => 'حلقات جديدة';

  @override
  String explorePlaysCount(int count) {
    return '$count مشاهدة';
  }

  @override
  String get readyToStartHeadline => 'دراما قصيرة من كل أنحاء العالم';

  @override
  String readyToStartLegalText(String appName) {
    return 'بالضغط على التالي، أنت توافق على شروط استخدام $appName وسياسة الخصوصية الخاصة به.';
  }

  @override
  String get communityCollections => 'مجموعات المجتمع';

  @override
  String get communityCollectionsDesc => 'من إنشاء مجتمعنا';

  @override
  String get trending => 'الرائج';

  @override
  String get popularThisWeek => 'الأكثر شعبية هذا الأسبوع';

  @override
  String get paywallUnlockLine1 => 'افتح';

  @override
  String get paywallUnlockLine2 => 'وصول VIP';

  @override
  String paywallHeadline(String appName) {
    return 'شاهد بلا حدود مع $appName';
  }

  @override
  String get paywallSocialProof => 'أكثر من 80% من المشاهدين يختارون هذه الخطة';

  @override
  String get paywallContinue => 'متابعة';

  @override
  String paywallPerWeek(String price) {
    return '$price أسبوعيًا';
  }

  @override
  String get paywallPerWeekLabel => 'أسبوعيًا';

  @override
  String get paywallFeatureCreateMusic => 'حلقات غير محدودة';

  @override
  String get paywallFeatureIdeasToSongs => 'مشاهدة بدون إعلانات';

  @override
  String get paywallFeatureYourLyrics => 'دراما VIP فقط';

  @override
  String get paywallFeatureNoAds => 'بث عالي الجودة';

  @override
  String get paywallWhatAreSongs => 'مساعدة؟';

  @override
  String get paywallHelpTitle => 'ماذا يشمل VIP';

  @override
  String get paywallHelpFeature1 => 'شاهد كل حلقة، دون الحاجة إلى عملات';

  @override
  String get paywallHelpFeature2 => 'مسلسلات وعروض أولى حصرية لـ VIP';

  @override
  String get paywallHelpFeature3 => 'بث عالي الجودة وبدون إعلانات';

  @override
  String get paywallHelpFeature4 => 'بث بدون إعلانات وبجودة عالية';

  @override
  String get paywallHelpGotIt => 'فهمت';

  @override
  String get paywallPlanYearly => 'سنوي';

  @override
  String get paywallPlanMonthly => 'شهري';

  @override
  String get paywallPlanWeekly => 'أسبوعي';

  @override
  String paywallBillingYear(String price) {
    return '$price/سنة';
  }

  @override
  String paywallBillingJustYear(String price) {
    return 'فقط $price/سنة';
  }

  @override
  String paywallBillingJustMonth(String price) {
    return 'فقط $price/شهر';
  }

  @override
  String paywallBillingWeek(String price) {
    return '$price/أسبوع';
  }

  @override
  String paywallSavePercent(int percent) {
    return 'وفّر $percent%';
  }

  @override
  String get paywallCancelAnytime => 'إلغاء في أي وقت، تجديد تلقائي';

  @override
  String get paywallSubscribe => 'اشترك';

  @override
  String get paywallTerms => 'شروط الاستخدام';

  @override
  String get paywallPrivacy => 'سياسة الخصوصية';

  @override
  String get paywallRestore => 'استعادة المشتريات';

  @override
  String get paywallGotIt => 'حسنًا';

  @override
  String get paywallNoPackages => 'لا توجد باقات اشتراك متاحة.';

  @override
  String get paywallPurchaseFailed => 'فشل الشراء';

  @override
  String get paywallRestoreSuccess => 'تمت استعادة المشتريات. Pro مفعّل.';

  @override
  String get paywallRestoreNone => 'لم يتم العثور على اشتراك نشط لاستعادته.';

  @override
  String get paywallRestoreFailed => 'فشلت الاستعادة';

  @override
  String get paywallClose => 'إغلاق';

  @override
  String get topUpBuy => 'شراء';

  @override
  String get paywallRetry => 'إعادة المحاولة';

  @override
  String get addCoverNameLabel => 'اسم الإعداد المسبق';

  @override
  String get addCoverNameHint => 'أخباري الصباحية';

  @override
  String get addCoverUploadAudio => 'الصق رابط البث';

  @override
  String get addCoverUploadImage => 'رفع شعار';

  @override
  String get addCoverSave => 'حفظ الإعداد المسبق';

  @override
  String get addCoverTermsLink => 'شروط الاستخدام';

  @override
  String get cancel => 'إلغاء';

  @override
  String get tabMyVideos => 'حلقاتي';

  @override
  String get tabMyVoices => 'إعداداتي المسبقة';

  @override
  String get noGeneratedVideos => 'ستظهر حلقاتك المنزّلة هنا';

  @override
  String get createYourOwnVoice => 'أنشئ إعدادك المسبق';

  @override
  String get noSavedVoices => 'ستظهر إعداداتك المسبقة المحفوظة هنا';

  @override
  String get settingsFaqDialogTitle => 'الأسئلة الشائعة';

  @override
  String get playerTutorialRow => 'شرح المشغّل';

  @override
  String get playerTutorialReplayHint =>
      'سيُعرض شرح الإيماءات في المرة القادمة التي تفتح فيها المشغّل.';

  @override
  String get settingsFaqQ1 => 'ماذا تشمل الخطة المجانية؟';

  @override
  String get settingsFaqA1 =>
      'تتيح لك الخطة المجانية تصفح الدراما القصيرة وحفظ المفضلة والمشاهدة بجودة بث قياسية. رقِّ إلى Pro للمشاهدة بدون إعلانات ومسلسلات VIP فقط.';

  @override
  String get settingsFaqQ2 => 'ماذا يشمل Pro؟';

  @override
  String get settingsFaqA2 =>
      'يفتح Pro المشاهدة بدون إعلانات، ومسلسلات VIP فقط، وبثًا عالي الجودة، ومساحة غير محدودة لقائمة المشاهدة.';

  @override
  String get settingsFaqQ3 => 'هل يمكنني تنزيل الحلقات لمشاهدتها دون اتصال؟';

  @override
  String get settingsFaqA3 => 'لا. الحلقات تُبث مباشرة ولا يمكن تنزيلها.';

  @override
  String get settingsFaqQ4 => 'هل يمكنني مشاهدة الدراما من أي مكان؟';

  @override
  String get settingsFaqA4 =>
      'نعم. تصفح الدراما القصيرة حسب النوع واللغة، واحفظ مفضلتك، وعد في أي وقت من حيث توقفت.';

  @override
  String get settingsFaqQ5 => 'ما جودة الصوت المتاحة؟';

  @override
  String get settingsFaqA5 =>
      'يحصل المستخدمون المجانيون على جودة بث قياسية. ويشمل Pro بثًا عالي الجودة للمسلسلات والحلقات المدعومة.';

  @override
  String get settingsFaqQ6 => 'هل يمكنني الإلغاء في أي وقت؟';

  @override
  String get settingsFaqA6 =>
      'نعم. يمكنك إلغاء اشتراكك متى شئت. وستحتفظ بوصول Pro حتى نهاية فترة الفوترة الحالية.';

  @override
  String get settingsFaqQ7 => 'هل تقدّمون استردادًا للأموال؟';

  @override
  String get settingsFaqA7 =>
      'إذا واجهت مشكلة، اتصل بنا وسنساعدك. قد تختلف أهلية الاسترداد حسب الاستخدام والفوترة؛ وسنراجع الطلبات حالة بحالة.';

  @override
  String get settingsFaqQ8 => 'هل يمكنني تغيير الخطة لاحقًا؟';

  @override
  String get settingsFaqA8 =>
      'نعم. يمكنك الترقية أو التخفيض في أي وقت. تسري التغييرات فورًا أو في دورة الفوترة التالية حسب نوع التغيير.';

  @override
  String get settingsFaqQ9 => 'كيف يعمل VIP؟';

  @override
  String get settingsFaqA9 =>
      'يفتح VIP كل مسلسل وحلقة VIP فقط طوال فترة نشاط اشتراكك. تظهر الحلقات الجديدة في مكتبتك، ويمكنك الاستئناف من حيث توقفت تمامًا.';

  @override
  String get settingsFaqQ10 => 'كيف تعمل القوائم والإعدادات المسبقة؟';

  @override
  String get settingsFaqA10 =>
      'احفظ المسلسلات في قائمتك، وأبقِ مفضلتك قريبة، وحافظ على مزامنة سجل المشاهدة عبر الجلسات لتتابع من حيث توقفت.';

  @override
  String get settingsFaqQ11 => 'ما المحتوى المخصص لـ Pro فقط؟';

  @override
  String get settingsFaqA11 =>
      'بعض مسلسلات VIP فقط والمشاهدة بدون إعلانات والبث عالي الجودة تتطلب Pro. لا يزال بإمكان المستخدمين المجانيين استكشاف معظم الدراما والحلقات.';

  @override
  String get proBudgetHelpTitle => 'كيف يعمل Pro';

  @override
  String get proBudgetHelpBullet1 =>
      'يزيل Pro الإعلانات من تشغيل الحلقات ويفتح مزايا دراما مميزة.';

  @override
  String get proBudgetHelpBullet2 =>
      'تبقى قائمة مشاهدتك ومفضلتك وسجل مشاهدتك متزامنة داخل التطبيق.';

  @override
  String get proBudgetHelpBullet3 =>
      'الحلقات تُبث مباشرة وغير متاحة دون اتصال.';

  @override
  String get proBudgetHelpBullet4 =>
      'اضغط شارة Pro في أي وقت لعرض الخطط أو استعادة اشتراكك.';

  @override
  String get proBudgetHelpGotIt => 'فهمت';

  @override
  String get headerHelpChip => 'مساعدة؟';

  @override
  String get splashTagline => 'دراما قصيرة';

  @override
  String get splashInitErrorTitle => 'خطأ في التهيئة';

  @override
  String get splashInitErrorMessage =>
      'فشل تهيئة التطبيق. يرجى التحقق من أذوناتك والمحاولة مرة أخرى.';

  @override
  String get searchVoicesHint => 'بحث في الإعدادات المسبقة…';

  @override
  String get yourVoices => 'إعداداتك المسبقة';

  @override
  String get noVoicesYet => 'لا توجد إعدادات مسبقة بعد';

  @override
  String get categoryOther => 'أخرى';

  @override
  String get signInToAddCoverVoice => 'يرجى تسجيل الدخول لحفظ إعداد مسبق';

  @override
  String get noVideoCreditsRemaining =>
      'لا توجد أرصدة تنزيل متبقية. رقِّ إلى Pro للمتابعة.';

  @override
  String get notAuthenticated => 'غير مُصادق عليه';

  @override
  String get noPreviewForVoice => 'لا توجد معاينة متاحة لهذا الإعداد المسبق';

  @override
  String get genderMale => 'ذكر';

  @override
  String get genderFemale => 'أنثى';

  @override
  String get videoStatusCompleted => 'اكتمل';

  @override
  String get videoStatusGenerating => 'جارٍ التنزيل';

  @override
  String get videoStatusFailed => 'فشل';

  @override
  String get recordVoiceTitle => 'تسمية الإعداد المسبق';

  @override
  String get recordVoiceRerecord => 'إعادة التسجيل';

  @override
  String get recordVoiceUseThis => 'استخدم هذا';

  @override
  String get recordVoiceMicRequired => 'يلزم الوصول إلى الميكروفون';

  @override
  String get recordVoiceMicSettingsHint =>
      'يرجى تفعيل الوصول إلى الميكروفون\nفي إعدادات جهازك.';

  @override
  String get recordVoiceOpenSettings => 'فتح الإعدادات';

  @override
  String get recordVoiceRecording => 'جارٍ التسجيل...';

  @override
  String get recordVoiceComplete => 'اكتمل التسجيل';

  @override
  String get recordVoiceTapToStart => 'اضغط لتسمية إعدادك المسبق';

  @override
  String get recordVoicePlaying => 'جارٍ التشغيل...';

  @override
  String get recordVoiceTapPreview => 'اضغط للمعاينة';

  @override
  String get recordVoiceTip1 => 'تحدّث بوضوح عند التسمية';

  @override
  String get recordVoiceTip2 => 'اجعله قصيرًا وسهل التذكّر';

  @override
  String get recordVoiceTip3 => 'استخدم بيئة هادئة';

  @override
  String get uploadFile => 'رفع ملف';

  @override
  String get recordVoiceButton => 'تسجيل الاسم';

  @override
  String get coverVoiceAdded => 'تم حفظ الإعداد المسبق';

  @override
  String audioFileMaxSize(int size) {
    return 'يجب أن يكون ملف الصوت أقل من ${size}MB';
  }

  @override
  String imageFileMaxSize(int size) {
    return 'يجب أن تكون الصورة أقل من ${size}MB';
  }

  @override
  String get addYourOwnVoice => 'أضف إعدادك\nالمسبق الخاص';

  @override
  String maxFileSizeHint(int size) {
    return 'بحد أقصى ${size}MB';
  }

  @override
  String get manageSubscriptions => 'إدارة الاشتراكات';

  @override
  String get settingsPurchasesRestoredSuccess => 'تمت استعادة المشتريات بنجاح';

  @override
  String settingsRestorePurchasesError(String error) {
    return 'خطأ في استعادة المشتريات: $error';
  }

  @override
  String get couldNotOpenSubscriptionPage =>
      'تعذّر فتح صفحة الاشتراك. يرجى زيارة إعدادات متجر التطبيقات على جهازك.';

  @override
  String get couldNotOpenLink => 'تعذّر فتح الرابط';

  @override
  String get topUpSheetTitle => 'الشحن';

  @override
  String topUpBalanceHint(int count) {
    return 'الرصيد: $count عملة';
  }

  @override
  String topUpPerCredit(String price) {
    return '$price / نقطة';
  }

  @override
  String get topUpTierSmall => 'صغير';

  @override
  String get topUpTierMedium => 'متوسط';

  @override
  String get topUpTierLarge => 'كبير';

  @override
  String get topUpRecommended => 'موصى به';

  @override
  String get topUpBestValue => 'أفضل قيمة';

  @override
  String get topUpCreditsLabel => 'نقاط';

  @override
  String topUpExtraCredits(int count) {
    return '$count نقطة';
  }

  @override
  String get topUpSelectPack => 'اختر باقة';

  @override
  String get topUpNoPacksInSize => 'لا توجد باقات بهذا الحجم';

  @override
  String get topUpProductsNotConfigured =>
      'منتجات الشحن غير مُعدّة. أضف topup_product_ids في Remote Config.';

  @override
  String get topUpProductsLoadFailed =>
      'تعذّر تحميل منتجات الشحن. تحقق من تطابق RevenueCat ومعرّفات المتجر مع Remote Config.';

  @override
  String get topUpPurchaseSetupFailed => 'فشل إعداد الشراء. حاول مرة أخرى.';

  @override
  String topUpPurchaseSuccess(int count) {
    return 'تم الشحن! لديك الآن $count نقطة.';
  }

  @override
  String topUpPurchaseFailed(String error) {
    return 'فشل الشراء: $error';
  }

  @override
  String get topUpSignInRequired => 'يرجى تسجيل الدخول لشراء الشحن.';

  @override
  String proBudgetLongPressToast(int dailyLeft, int topUpLeft) {
    String _temp0 = intl.Intl.pluralLogic(
      dailyLeft,
      locale: localeName,
      other: '$dailyLeft حلقة مجانية',
      one: 'حلقة مجانية واحدة',
    );
    String _temp1 = intl.Intl.pluralLogic(
      topUpLeft,
      locale: localeName,
      other: '$topUpLeft حلقة إضافية',
      one: 'حلقة إضافية واحدة',
    );
    return 'لا يزال لديك $_temp0 اليوم، و$_temp1 جاهزة متى احتجتها.';
  }

  @override
  String get forceUpdateTitle => 'يلزم التحديث';

  @override
  String get forceUpdateMessage =>
      'يتوفر إصدار جديد من التطبيق. يرجى التحديث لمتابعة استخدام التطبيق.';

  @override
  String get optionalUpdateTitle => 'يتوفر تحديث';

  @override
  String get optionalUpdateMessage =>
      'يتوفر إصدار جديد مع تحسينات وإصلاحات. هل تريد التحديث الآن؟';

  @override
  String get updateNow => 'حدّث الآن';

  @override
  String get maybeLater => 'ربما لاحقًا';

  @override
  String subtitleOnlySaved(String languageName) {
    return 'تم حفظ $languageName للترجمة والدبلجة. لا تتغير لغة التطبيق.';
  }

  @override
  String get languageSheetHint =>
      'نص التطبيق متوفر بالإنجليزية والصينية والعربية. تُحفظ اللغات الأخرى للترجمة والدبلجة.';

  @override
  String get gettingStartedHeadline => 'دراما قصيرة،\nشاهدها على طريقتك';

  @override
  String get loginWelcomeBack => 'مرحبًا بعودتك';

  @override
  String get loginCreateAccount => 'أنشئ حسابك';

  @override
  String get loginNameLabel => 'الاسم';

  @override
  String get loginNameHint => 'اسمك';

  @override
  String get loginEnterEmailPassword => 'أدخل بريدك الإلكتروني وكلمة المرور.';

  @override
  String get loginForgotEmailFirst =>
      'أدخل بريدك الإلكتروني أولًا، ثم اضغط «نسيت كلمة المرور».';

  @override
  String get loginHaveAccount => 'لديك حساب بالفعل؟ سجّل الدخول';

  @override
  String get loginNoAccount => 'ليس لديك حساب؟ أنشئ واحدًا';

  @override
  String get loginOrDivider => 'أو';

  @override
  String get loginContinueAsGuest => 'المتابعة كضيف';

  @override
  String get loginGuestNote =>
      'يُحفظ تقدم الضيف على هذا الجهاز — اربط حسابًا لاحقًا للاحتفاظ به.';

  @override
  String get loginAgreePrefix => 'أوافق على ';

  @override
  String get loginAgreeMiddle => ' و';

  @override
  String get loginAgreeSuffix => ' وأؤكد أن عمري 13 عامًا أو أكثر.';

  @override
  String get loginSignInFailedGeneric => 'فشل تسجيل الدخول. حاول مرة أخرى.';

  @override
  String get loginCreateAccountFailed => 'تعذّر إنشاء حسابك. حاول مرة أخرى.';

  @override
  String get splashOnboardingResetToast =>
      'تمت إعادة تعيين جولة التعريف! أعد تشغيل التطبيق لرؤيتها.';

  @override
  String get offLabel => 'غير مفعّل';

  @override
  String get onLabel => 'مفعّل';

  @override
  String get settingsAbout => 'حول التطبيق';

  @override
  String settingsAboutVersion(String build, String version) {
    return 'الإصدار $version (البناء $build)\n\nدراما قصيرة، في أي وقت.';
  }

  @override
  String get settingsAppLock => 'قفل التطبيق';

  @override
  String get settingsAppLockOn => 'قفل التطبيق مفعّل';

  @override
  String get settingsAppLockSetup => 'إعداد قفل التطبيق';

  @override
  String get settingsAppLockSetupSubtitle => 'أنشئ رمز PIN لقفل التطبيق';

  @override
  String get settingsAppLockTurnOff => 'إيقاف قفل التطبيق';

  @override
  String get settingsAppLockTurnOn => 'تفعيل قفل التطبيق';

  @override
  String get settingsAutoplayNextEpisode => 'تشغيل الحلقة التالية تلقائيًا';

  @override
  String get settingsAutoplaySaveFailed => 'تعذّر حفظ إعداد التشغيل التلقائي';

  @override
  String get settingsCacheClearFailed => 'تعذّر مسح ذاكرة التخزين المؤقت';

  @override
  String get settingsCacheCleared => 'تم مسح ذاكرة التخزين المؤقت';

  @override
  String settingsCacheClearedFiles(int count) {
    return 'تم مسح ذاكرة التخزين المؤقت ($count ملف)';
  }

  @override
  String get settingsClearCache => 'مسح ذاكرة التخزين المؤقت';

  @override
  String get settingsContactSupportFailed =>
      'تعذّر فتح البريد الإلكتروني. يرجى التواصل مع support@domain.com';

  @override
  String get settingsContentProtection => 'حماية المحتوى';

  @override
  String get settingsHapticFeedback => 'ردود الفعل اللمسية';

  @override
  String get settingsKeepScreenOn => 'إبقاء الشاشة مضيئة أثناء المشاهدة';

  @override
  String get settingsPinChange => 'تغيير رمز PIN';

  @override
  String get settingsPinConfirmSubtitle => 'أدخل رمز PIN نفسه مرة أخرى.';

  @override
  String get settingsPinConfirmTitle => 'تأكيد رمز PIN';

  @override
  String get settingsPinCreateSubtitle =>
      'اختر رمز PIN مكوّنًا من 4–6 أرقام. يمكن أيضًا استخدام المقاييس الحيوية للفتح إذا كان جهازك يدعمها.';

  @override
  String get settingsPinCreateTitle => 'إنشاء رمز PIN لقفل التطبيق';

  @override
  String get settingsPinEnterCurrent => 'أدخل رمز PIN الحالي';

  @override
  String get settingsPinEnterError => 'أدخل 4–6 أرقام';

  @override
  String get settingsPinEnterToRemove => 'أدخل رمز PIN لإزالته';

  @override
  String get settingsPinEnterToTurnOff => 'أدخل رمز PIN لإيقاف قفل التطبيق';

  @override
  String get settingsPinHint => '4–6 أرقام';

  @override
  String get settingsPinIncorrect => 'رمز PIN غير صحيح';

  @override
  String get settingsPinMismatch => 'رمزا PIN غير متطابقين';

  @override
  String get settingsPinRemove => 'إزالة رمز PIN';

  @override
  String get settingsPinSaveFailed => 'تعذّر حفظ رمز PIN على هذا الجهاز';

  @override
  String get settingsProtectionLockedNotice =>
      'تم حظر لقطات الشاشة وتسجيل الشاشة لحماية المحتوى.';

  @override
  String get settingsProtectionOffDesc => 'لقطات الشاشة والتسجيل مسموح بهما';

  @override
  String get settingsProtectionPlayerOnly => 'المشغّل فقط';

  @override
  String get settingsProtectionPlayerOnlyDesc =>
      'حظر لقطات الشاشة/التسجيل في مشغّل الفيديو';

  @override
  String get settingsProtectionWholeApp => 'التطبيق بالكامل';

  @override
  String get settingsProtectionWholeAppDesc =>
      'حظر لقطات الشاشة/التسجيل في التطبيق بالكامل';

  @override
  String get arenaNotOpenMessage => 'الساحة غير مفتوحة الآن.';

  @override
  String get backLabel => 'رجوع';

  @override
  String get arenaTitle => 'الساحة';

  @override
  String get arenaTabOverall => 'الكل';

  @override
  String get arenaTabByCharacter => 'حسب الشخصية';

  @override
  String arenaPointsValue(int points) {
    return '$points نقطة';
  }

  @override
  String arenaLevelValue(int level) {
    return 'المستوى $level';
  }

  @override
  String arenaBondValue(int bond) {
    return 'الرابطة $bond';
  }

  @override
  String get arenaRankedByPointsWeek => 'مرتبة حسب النقاط المكتسبة هذا الأسبوع';

  @override
  String get arenaRankedByLevelBond => 'مرتبة حسب المستوى، ثم الرابطة';

  @override
  String get arenaMyRank => 'ترتيبي';

  @override
  String get arenaStatRank => 'الترتيب';

  @override
  String get arenaStatLevel => 'المستوى';

  @override
  String get arenaStatBond => 'الرابطة';

  @override
  String arenaWatchGainToast(int gain, int views) {
    return '+$gain قوة · $views مشاهدات في هذه الزيارة';
  }

  @override
  String get arenaLiveLabel => 'مباشر';

  @override
  String get gameCountingReward => 'جارٍ حساب مكافأتك…';

  @override
  String gameRewardNotCredited(int score, int ppc, int coins) {
    return '$score نقطة ÷ $ppc = $coins عملة (لم تُضاف)';
  }

  @override
  String get gameRewardCreditingUnavailable =>
      'الإضافة غير متاحة الآن. نتيجتك محفوظة على هذا الجهاز.';

  @override
  String gameRewardLimitUsedUp(
      int score, int ppc, int coins, int earned, int cap) {
    return '$score نقطة ÷ $ppc = $coins عملة، لكن حد اليوم قد استُنفد ($earned/$cap).';
  }

  @override
  String get gameRewardKeepPlaying =>
      'يمكنك مواصلة اللعب للمتعة. يُعاد ضبط الحد غدًا.';

  @override
  String gameRewardMaths(int score, int ppc, int raw) {
    return '$score نقطة ÷ $ppc = $raw عملة';
  }

  @override
  String gameRewardMathsLimited(int score, int ppc, int raw, int credited) {
    return '$score نقطة ÷ $ppc = $raw عملة (تم بلوغ الحد، أُضيفت $credited)';
  }

  @override
  String gameRewardEarned(int coins, int remaining, int cap) {
    return 'المكتسب: +$coins عملة. المتبقي اليوم: $remaining من $cap.';
  }

  @override
  String snakeCoinRateLine(int points, int cap) {
    return 'عملة واحدة مقابل كل $points نقطة · الحد اليومي $cap عملة';
  }

  @override
  String snakeScoreLine(int score) {
    return 'النقاط $score';
  }

  @override
  String get match3HowToPlay =>
      'اضغط بلاطة ثم المجاورة لها · 4 في صف = صاروخ · الزاوية = قنبلة · 5 = مفرقعة · بدّل قطعة خاصة لإطلاقها';

  @override
  String get thiefOneMin => 'دقيقة واحدة';

  @override
  String thiefMinutes(int count) {
    return '$count دقيقة';
  }

  @override
  String get thiefComingTitle => 'لص العملات قادم';

  @override
  String thiefArrivesIn(String mins) {
    return 'سيصل بعد $mins. ابقَ داخل التطبيق.';
  }

  @override
  String get thiefLearningVisitFree =>
      'زيارة تعليمية: لن يُؤخذ أي شيء هذه المرة.';

  @override
  String thiefWatchEpisodesKeepCoins(int needed) {
    return 'شاهد $needed حلقات للحفاظ على عملاتك.';
  }

  @override
  String get thiefHereTitle => 'لص العملات هنا';

  @override
  String get thiefWatchOneProtect =>
      'شاهد حلقة واحدة اليوم لحماية صندوق عملاتك.';

  @override
  String thiefWatchManyProtect(int needed) {
    return 'شاهد $needed حلقات اليوم لحماية صندوق عملاتك.';
  }

  @override
  String thiefProgressToday(int progress, int needed, int remaining) {
    return '$progress من $needed اليوم. تبقّى $remaining.';
  }

  @override
  String thiefStrikesAt(String time, String left) {
    return 'سيضرب في $time (تبقّى $left).';
  }

  @override
  String get thiefProtectedTitle => 'صندوق العملات محمي';

  @override
  String thiefBeatThief(int amount) {
    return 'لقد هزمت اللص: +$amount عملة.';
  }

  @override
  String get thiefBackTomorrow => 'سيعود مساء الغد.';

  @override
  String get thiefGotAwayTitle => 'هرب اللص';

  @override
  String thiefTookCoins(int amount) {
    return 'أخذ $amount عملة.';
  }

  @override
  String thiefWinTomorrowRefund(String day, int amount) {
    return 'اربح غدًا ($day) واستعد $amount.';
  }

  @override
  String get thiefFoundNothingTitle => 'لم يجد اللص شيئًا';

  @override
  String get thiefLearningVisitFreePast => 'زيارة تعليمية: لم يُؤخذ أي شيء.';

  @override
  String get thiefNothingToTake => 'لا يوجد ما يُؤخذ اليوم.';

  @override
  String thiefWinMiss(int reward, int percent) {
    return 'الفوز: +$reward عملة. الإخفاق: يأخذ $percent%.';
  }

  @override
  String thiefWinMissCapped(int reward, int percent, int cap) {
    return 'الفوز: +$reward عملة. الإخفاق: يأخذ $percent% (بحد أقصى $cap).';
  }

  @override
  String get thiefCoinLog => 'سجل العملات';

  @override
  String get thiefLogTitle => 'سجل لص العملات';

  @override
  String get thiefNothingYet => 'لا شيء بعد.';

  @override
  String thiefBannerArrives(String mins) {
    return 'سيصل لص العملات بعد $mins. ابقَ داخل التطبيق.';
  }

  @override
  String thiefBannerActive(int progress, int needed, String time, String left) {
    return 'لص العملات: $progress من $needed اليوم. يضرب في $time ($left).';
  }

  @override
  String watchpartyRoomCodeCopied(String code) {
    return 'تم نسخ رمز الغرفة $code';
  }

  @override
  String get watchpartyInviteCompanion => 'ادعُ رفيقًا';

  @override
  String get watchpartyLobbyReady =>
      'الردهة جاهزة على هذا الجهاز. المزامنة الفورية تحتاج إلى خادم الحفلة، لذا لا يمكن للأصدقاء الانضمام بعد.';

  @override
  String get watchpartyTitle => 'حفلة مشاهدة';

  @override
  String get watchpartyVideoPlaysHere =>
      'يُعرض الفيديو هنا — لا يُرسم أي شيء فوقه';

  @override
  String get watchpartyVideoArea => 'منطقة الفيديو (سماء مفتوحة)';

  @override
  String get watchpartyYou => 'أنت';

  @override
  String get watchpartyEmptySeat => 'فارغ';

  @override
  String get watchpartyPartyStarted => 'بدأت الحفلة';

  @override
  String get watchpartyStartTogether => 'ابدأ المشاهدة معًا';

  @override
  String watchpartyLocalLobbyNote(int taken) {
    return 'ردهة محلية: رمز الغرفة والمقاعد محفوظة على هذا الجهاز. المزامنة الفورية تحتاج إلى خادم الحفلة، لذا لا يمكن للأصدقاء الانضمام من هواتفهم بعد. $taken من 4 مقاعد مشغولة.';
  }

  @override
  String get tabDiscover => 'اكتشف';

  @override
  String get tabShorts => 'المقاطع';

  @override
  String get tabRewards => 'المكافآت';

  @override
  String get tabMyList => 'قائمتي';

  @override
  String get tabProfile => 'حسابي';

  @override
  String get tabGames => 'الألعاب';

  @override
  String get discoverSearchDramas => 'ابحث عن الدراما';

  @override
  String get discoverNothingHereYet => 'لا يوجد شيء هنا بعد';

  @override
  String get discoverGenreAll => 'الكل';

  @override
  String get discoverSortCatalogue => 'الكتالوج';

  @override
  String get discoverSortMostWatched => 'الأكثر مشاهدة';

  @override
  String get discoverSortNewest => 'الأحدث';

  @override
  String get discoverSortShortest => 'الأقصر';

  @override
  String get discoverNothingInGenre => 'لا يوجد شيء في هذا النوع بعد';

  @override
  String discoverBecauseYouWatched(String title) {
    return 'لأنك شاهدت $title';
  }

  @override
  String get discoverArenaRank => 'الساحة · شاهد ترتيبك';

  @override
  String get discoverPlayNow => 'شغّل الآن';

  @override
  String discoverContinueLabel(String title, int episode) {
    return 'تابع: $title · الحلقة $episode';
  }

  @override
  String get discoverNothingToPlay =>
      'لا يوجد ما يمكن تشغيله بعد. اختر دراما من صفحة الاكتشاف.';

  @override
  String get discoverEpisodesLoadFailed =>
      'تعذر تحميل الحلقات. تحقق من اتصالك.';

  @override
  String get discoverContinueWatching => 'متابعة المشاهدة';

  @override
  String discoverMinutesLeft(int count) {
    return 'تبقّى $count دقيقة';
  }

  @override
  String discoverSecondsLeft(int count) {
    return 'تبقّى $count ثانية';
  }

  @override
  String get discoverPickedForYou => 'مختار لك';

  @override
  String get discoverFilterPopular => 'الشائع';

  @override
  String get discoverFilterNew => 'جديد';

  @override
  String get discoverFilterRanking => 'الترتيب';

  @override
  String get discoverFilterCategories => 'الفئات';

  @override
  String get detailLoadFailed => 'تعذر تحميل هذا المسلسل';

  @override
  String get detailCompanionMessage => 'اختر حلقة بالأسفل، وسأشاهدها معك.';

  @override
  String detailContinueEpisode(int episode) {
    return 'متابعة  ·  الحلقة $episode';
  }

  @override
  String detailPlayEpisodes(int count) {
    return 'تشغيل  ·  $count حلقة';
  }

  @override
  String get detailMyListUpdateFailed => 'تعذر تحديث قائمتي';

  @override
  String get detailAddedToMyList => 'أُضيف إلى قائمتي';

  @override
  String get detailRemovedFromMyList => 'أُزيل من قائمتي';

  @override
  String get detailLike => 'إعجاب';

  @override
  String get detailFollow => 'متابعة';

  @override
  String get detailFollowing => 'تتم متابعته';

  @override
  String get detailFollowUpdateFailed => 'تعذر تحديث المتابعة';

  @override
  String get detailFollowingSeries => 'أنت تتابع هذا المسلسل';

  @override
  String get detailUnfollowed => 'أُلغيت المتابعة';

  @override
  String get detailLikeUpdateFailed => 'تعذر تحديث الإعجاب';

  @override
  String get detailShareFailed => 'تعذر فتح المشاركة';

  @override
  String detailShareText(String title) {
    return 'شاهد \"$title\" على HERO DRAMA';
  }

  @override
  String get detailShowLess => 'عرض أقل';

  @override
  String get detailShowMore => 'عرض المزيد';

  @override
  String get detailEpisodes => 'الحلقات';

  @override
  String detailSeasonsEpisodes(int seasons, int episodes) {
    return '$seasons مواسم · $episodes حلقة';
  }

  @override
  String detailEpisodesCount(int count) {
    return '$count حلقة';
  }

  @override
  String get detailMoreLikeThis => 'المزيد مثل هذا';

  @override
  String get detailCast => 'طاقم التمثيل';

  @override
  String get searchBrowseGenres => 'تصفح التصنيفات';

  @override
  String get searchTryTitle => 'جرّب عنوانًا';

  @override
  String get searchHint => 'ابحث عن الدراما…';

  @override
  String get searchSurpriseMe => 'فاجئني';

  @override
  String get searchRecent => 'عمليات البحث الأخيرة';

  @override
  String get searchClear => 'مسح';

  @override
  String get searchFindNextBinge => 'اعثر على مسلسلك التالي';

  @override
  String searchNoResults(String query) {
    return 'لا توجد نتائج عن \"$query\"';
  }

  @override
  String get shortsUnavailable => 'المقاطع القصيرة غير متاحة الآن';

  @override
  String get shortsTrialBody =>
      'وضع التجربة: لم يتم تحميل موجز المقاطع القصيرة. يحتوي هذا الإصدار على مجموعة التجربة فقط - أربعة مسلسلات وعشر حلقات محلية.';

  @override
  String get shortsVipEpisode => 'حلقة VIP';

  @override
  String get shortsLockedEpisode => 'حلقة مقفلة';

  @override
  String shortsEpisodeSeries(int episode, String title) {
    return 'الحلقة $episode · $title';
  }

  @override
  String shortsUnlockFor(int coins) {
    return 'افتح مقابل $coins عملة';
  }

  @override
  String get shortsWatchFullEpisode => 'شاهد الحلقة كاملة';

  @override
  String shortsEpisodeNumber(int episode) {
    return 'الحلقة $episode';
  }

  @override
  String shortsCaptionEpisode(String caption, int episode) {
    return '$caption · الحلقة $episode';
  }

  @override
  String dailyQuestFinish(String genre, int progress) {
    return 'أكمل 3 مسلسلات في \"$genre\" هذا الأسبوع  ($progress/3)';
  }

  @override
  String get dailyQuestXpBonus => '  +60 نقطة خبرة';

  @override
  String dailyPeakHour(int start, int end) {
    return 'ساعة الذروة اليوم: $start:00 إلى $end:00، نقاط المشاهدة مضاعفة';
  }

  @override
  String get myListRecentlyWatched => 'تمت مشاهدتها مؤخرًا';

  @override
  String get myListCollection => 'مجموعتي';

  @override
  String get myListNothingWatched => 'لم تشاهد شيئًا بعد';

  @override
  String get myListStartDramaHint => 'ابدأ دراما لتظهر هنا';

  @override
  String get myListCollectionEmpty => 'مجموعتك فارغة';

  @override
  String get myListSaveHint => 'اضغط على \"قائمتي\" في أي دراما لحفظها';

  @override
  String get categoryNoDramas => 'لا توجد دراما هنا بعد';

  @override
  String chestCoins(int coins) {
    return '+$coins عملة';
  }

  @override
  String chestWatchEpisodes(int count) {
    return 'شاهد $count حلقة';
  }

  @override
  String get coinYourCoins => 'عملاتك';

  @override
  String get checkinTitle => 'تسجيل الحضور اليومي';

  @override
  String checkinBonusCoins(int coins) {
    return '+$coins عملة إضافية';
  }

  @override
  String checkinDay(int day) {
    return 'اليوم $day';
  }

  @override
  String episodeCoinsToUnlock(String duration, int coins) {
    return '$duration · $coins عملة للفتح';
  }

  @override
  String get featuredWatchNow => 'شاهد الآن';

  @override
  String seriesViewsCount(String label) {
    return '$label مشاهدة';
  }

  @override
  String posterEpisodeCount(int count) {
    return '$count حلقة';
  }

  @override
  String get promoAdLabel => 'إعلان';

  @override
  String get rewardTaskDone => 'تم';

  @override
  String get premiumMember => 'عضو مميز';

  @override
  String get premiumUnlockFull => 'افتح تجربة الدراما الكاملة';

  @override
  String premiumPerYear(String price) {
    return '$price/سنة';
  }

  @override
  String get feedbackRatingSaveFailed =>
      'تعذر حفظ تقييمك. سجّل الدخول وحاول مرة أخرى.';

  @override
  String get feedbackRateThisSeries => 'قيّم هذا المسلسل';

  @override
  String feedbackRatingSummary(String rating, int count) {
    return 'التقييم $rating ($count)';
  }

  @override
  String get feedbackComments => 'التعليقات';

  @override
  String get feedbackCommentsLoadFailed => 'تعذر تحميل التعليقات';

  @override
  String get feedbackCommentPostFailed =>
      'تعذر نشر تعليقك. سجّل الدخول وحاول مرة أخرى.';

  @override
  String get feedbackNoComments => 'لا توجد تعليقات بعد. كن أول من يعلّق.';

  @override
  String get feedbackViewer => 'مشاهد';

  @override
  String get feedbackWriteComment => 'اكتب تعليقًا';

  @override
  String get sponsorSponsoredBy => 'برعاية';

  @override
  String get streakDay => 'يوم';

  @override
  String get streakDays => 'أيام';

  @override
  String get streakLevel => 'المستوى';

  @override
  String streakXpProgress(int xp, int next) {
    return '$xp / $next نقطة خبرة';
  }

  @override
  String streakXpToLevel(int remaining, int level) {
    return '$remaining نقطة خبرة للوصول إلى المستوى $level';
  }

  @override
  String get streakLevelUpReady => 'جاهز للترقية!';

  @override
  String badgesLevel(int level) {
    return 'المستوى $level';
  }

  @override
  String badgesStats(int episodes, int series, int minutes) {
    return '$episodes حلقة · $series مسلسل · $minutes دقيقة';
  }

  @override
  String badgesMoreToLevel(int count, int level) {
    return '$count حلقات أخرى للوصول إلى المستوى $level';
  }

  @override
  String badgesLocked(String title) {
    return '$title · مقفل';
  }

  @override
  String get badgeFirstEpisode => 'الحلقة الأولى';

  @override
  String get badgeBingeWatcher => 'مشاهد شره (10 حلقات)';

  @override
  String get badgeMarathoner => 'عدّاء الماراثون (50 حلقة)';

  @override
  String get badgeCollector => 'جامع (5 في قائمتي)';

  @override
  String get badgeExplorer => 'مستكشف (5 مسلسلات)';

  @override
  String get achievementWarmUp => 'الإحماء: شاهدت 10 دقائق';

  @override
  String get achievementHooked => 'التعلّق: شاهدت ساعة';

  @override
  String get achievementNightOwl => 'بومة الليل: شاهدت 5 ساعات';

  @override
  String get achievementDramaKing => 'ملك الدراما: شاهدت 24 ساعة';

  @override
  String get wheelNoSpins => 'لا توجد دورات متاحة الآن';

  @override
  String get wheelSpinning => 'جارٍ التدوير…';

  @override
  String wheelSpinFree(int count) {
    return 'أدر ($count مجانًا)';
  }

  @override
  String wheelSpinCoins(int cost) {
    return 'أدر ($cost عملة)';
  }

  @override
  String wheelFreeSpinsDaily(int count) {
    return '$count دورات مجانية كل يوم';
  }

  @override
  String bubbleSemanticsLabel(String title) {
    return 'فقاعة $title';
  }

  @override
  String bubbleWatchTitle(String title) {
    return 'شاهد $title ›';
  }

  @override
  String coinBubbleFinishToCollect(int coins) {
    return 'أكمل الحلقة لجمع $coins عملة';
  }

  @override
  String coinBubblePill(int coins) {
    return '$coins عملة · أكمل الحلقة';
  }

  @override
  String coinBubbleSemantics(int coins) {
    return 'فقاعة $coins عملة، اجمعها بإكمال هذه الحلقة';
  }

  @override
  String get coinBubbleUnavailable => 'الحلقة غير متاحة الآن، حاول مرة أخرى';

  @override
  String get danmakuYouPrefix => 'أنت  ';

  @override
  String get goVip => 'اشترك في VIP';

  @override
  String imageAdSkipIn(int seconds) {
    return 'التخطي بعد $seconds ث';
  }

  @override
  String get musicOff => 'الموسيقى متوقفة';

  @override
  String get musicOn => 'الموسيقى تعمل';

  @override
  String get optionsDescribeSubtitle => 'صِف ما تريد فعله';

  @override
  String get optionsDescriptionHint => 'أدخل وصفك...';

  @override
  String get optionsEnterDescription => 'يرجى إدخال وصف';

  @override
  String get optionsSelectSubtitle => 'اختر الخيارات التي تريد تطبيقها';

  @override
  String get playerActivate => 'تفعيل';

  @override
  String get playerActivateVipBanner => 'فعّل VIP لفتح كل الحلقات';

  @override
  String get playerAudioDubbing => 'الصوت والدبلجة';

  @override
  String get playerBackgroundAudio => 'الصوت في الخلفية';

  @override
  String get playerBackgroundAudioSubtitle =>
      'الاستمرار في التشغيل عندما يكون التطبيق في الخلفية';

  @override
  String get playerBingeMode => 'وضع المشاهدة المتواصلة';

  @override
  String get playerBingeModeSubtitle => 'تشغيل الحلقة التالية فوراً';

  @override
  String get playerCaptionSize => 'حجم الترجمة';

  @override
  String get playerCaptions => 'الترجمة المصاحبة';

  @override
  String get playerConnectionBody => 'تحقق من اتصالك وحاول مرة أخرى.';

  @override
  String get playerContentHiddenRecording => 'المحتوى مخفي أثناء تسجيل الشاشة';

  @override
  String get playerCouldNotUnlock => 'تعذّر فتح الحلقة';

  @override
  String get playerDub => 'دبلجة';

  @override
  String get playerEarnCoins => 'اكسب عملات';

  @override
  String get playerEarnMoreCoinsBody =>
      'اكسب المزيد من العملات من تسجيلات الدخول اليومية والمهام وعجلة الحظ، ثم حاول مرة أخرى.';

  @override
  String get playerEndOfEpisode => 'نهاية الحلقة';

  @override
  String playerEpisodeNumber(int number) {
    return 'الحلقة $number';
  }

  @override
  String playerEpisodeTitleLabel(int number, String title) {
    return 'الحلقة $number · $title';
  }

  @override
  String get playerEpisodeUnlocked => 'تم فتح الحلقة';

  @override
  String get playerFreeCoinsAds => 'مجاناً: عملات + إعلانات';

  @override
  String playerGoToEpisode(int episode) {
    return 'اذهب إلى الحلقة $episode';
  }

  @override
  String playerInsufficientCoinsBody(int balance, int cost, int shortfall) {
    return 'تحتاج إلى $shortfall عملة إضافية لفتح هذه الحلقة (التكلفة: $cost · رصيدك: $balance). تمنح تسجيلات الدخول اليومية والمهام وعجلة الحظ عملات.';
  }

  @override
  String get playerLater => 'لاحقاً';

  @override
  String get playerLeaveAnyway => 'غادر على أي حال';

  @override
  String get playerLoadFailed => 'تعذّر تحميل هذه الحلقة';

  @override
  String playerMinutes(int minutes) {
    return '$minutes دقيقة';
  }

  @override
  String get playerNext => 'التالي';

  @override
  String get playerNoEpisodes => 'لا توجد حلقات متاحة';

  @override
  String get playerNoSubtitles => 'لم تُرفع ترجمة لهذه الحلقة بعد.';

  @override
  String get playerNotEnoughCoinsTitle => 'العملات غير كافية';

  @override
  String get playerNotNow => 'ليس الآن';

  @override
  String get playerOriginal => 'الأصلي';

  @override
  String get playerPerkBonusCoins => 'عملات إضافية';

  @override
  String get playerPerkHdQuality => 'جودة فيديو أعلى';

  @override
  String get playerPerkNoAds => 'بدون إعلانات';

  @override
  String get playerPerkUnlockAll => 'كل الحلقات مفتوحة';

  @override
  String get playerPipNotSupported => 'صورة داخل صورة غير مدعومة هنا';

  @override
  String get playerPlayNext => 'تشغيل التالي';

  @override
  String get playerPlaybackSettings => 'إعدادات التشغيل';

  @override
  String get playerPurchaseInProgressBody =>
      'ما زال الفتح قيد المعالجة. قد تؤدي المغادرة الآن إلى فقدان نتيجته — انتظر قليلاً، أو غادر على أي حال.';

  @override
  String get playerPurchaseInProgressTitle => 'الشراء قيد التنفيذ';

  @override
  String get playerQuality => 'الجودة';

  @override
  String get playerReplay => 'إعادة';

  @override
  String get playerRestart => 'إعادة التشغيل';

  @override
  String playerResumeFrom(String time) {
    return 'استئناف من $time';
  }

  @override
  String get playerScreenLockedHint =>
      'الشاشة مقفلة — اضغط مطولاً على أيقونة القفل للفتح';

  @override
  String get playerScreenshotsDisabled => 'لقطات الشاشة معطّلة للمحتوى المحمي';

  @override
  String get playerSeeVip => 'عرض VIP';

  @override
  String get playerSeriesFinished => 'انتهت السلسلة';

  @override
  String get playerSignInBody => 'عليك تسجيل الدخول قبل تشغيل هذه الحلقة.';

  @override
  String get playerSignInToWatch => 'سجّل الدخول للمشاهدة';

  @override
  String get playerSkipIntro => 'تخطَّ المقدمة';

  @override
  String get playerSleepEndLabel => 'النوم: نهاية الحلقة';

  @override
  String playerSleepRemaining(String time) {
    return 'النوم: $time';
  }

  @override
  String get playerSleepTimer => 'مؤقّت النوم';

  @override
  String get playerSleepTimerEndToast => 'مؤقّت النوم: نهاية الحلقة';

  @override
  String get playerSleepTimerPaused => 'مؤقّت النوم: توقّف التشغيل';

  @override
  String get playerSpeed => 'السرعة';

  @override
  String playerSpendCoinsBody(int coins) {
    return 'أنفق $coins عملة لفتح هذه الحلقة، أو اشترك في VIP للوصول غير المحدود.';
  }

  @override
  String get playerStay => 'ابقَ';

  @override
  String get playerSubtitlesRail => 'الترجمة';

  @override
  String playerTotalEpisodes(int total) {
    return 'إجمالي $total حلقة';
  }

  @override
  String playerUnlockForCoins(int coins) {
    return 'الفتح مقابل $coins';
  }

  @override
  String playerUnlockInOrderBody(
      int coins, int current, int previous, int previousAgain) {
    return 'تُفتح الحلقة $current بعد الحلقة $previous. افتح الحلقة $previousAgain أولاً ($coins عملة). يفتح VIP كل شيء دفعة واحدة.';
  }

  @override
  String get playerUnlockInOrderTitle => 'الفتح بالترتيب';

  @override
  String get playerUnlockThisEpisode => 'افتح هذه الحلقة';

  @override
  String get playerUpNext => 'التالي';

  @override
  String get playerVipSubscribeBody =>
      'اشترك في VIP لمشاهدة هذه الحلقة وكل الحلقات.';

  @override
  String get playerWatch => 'مشاهدة';

  @override
  String get profileAccountLinked => 'تم ربط الحساب';

  @override
  String get profileAccountPrivacy => 'الحساب والخصوصية';

  @override
  String get profileAppleLinkFailed => 'أُلغي تسجيل الدخول بـ Apple أو فشل';

  @override
  String get profileAppleOnlyIos => 'تسجيل الدخول بـ Apple متاح فقط على iOS';

  @override
  String get profileArenaCardOff => 'بطاقة الساحة في الرئيسية: معطّلة';

  @override
  String get profileArenaCardOn => 'بطاقة الساحة في الرئيسية: مفعّلة';

  @override
  String get profileChangeWorld => 'تغيير العالم';

  @override
  String get profileCoins => 'العملات';

  @override
  String get profileCollection => 'المجموعة';

  @override
  String get profileCompanionBannerOff => 'شريط الرفيق: معطّل';

  @override
  String get profileCompanionBannerOn => 'شريط الرفيق: مفعّل';

  @override
  String profileCompanionName(String name) {
    return 'الرفيق: $name';
  }

  @override
  String get profileEditProfile => 'تعديل الملف الشخصي';

  @override
  String get profileExitWorldClassic => 'الخروج من العالم (كلاسيك)';

  @override
  String get profileFreeMember => 'عضو مجاني';

  @override
  String get profileFreeTrial => 'تجربة مجانية';

  @override
  String get profileGoogleLinkFailed => 'أُلغي تسجيل الدخول بـ Google أو فشل';

  @override
  String get profileGuest => 'ضيف';

  @override
  String get profileGuestAccount => 'حساب ضيف';

  @override
  String get profileLegal => 'المعلومات القانونية';

  @override
  String get profileLevelProgress => 'المستوى والتقدم';

  @override
  String get profileLinkAccount => 'ربط الحساب';

  @override
  String get profileLogout => 'تسجيل الخروج';

  @override
  String get profileLogoutBody => 'ستحتاج إلى تسجيل الدخول مرة أخرى للمتابعة.';

  @override
  String get profileLogoutTitle => 'تسجيل الخروج؟';

  @override
  String get profileMember => 'عضو';

  @override
  String profileMyCoins(int coins) {
    return 'عملاتي ($coins)';
  }

  @override
  String get profilePurchaseHistory => 'سجل المشتريات';

  @override
  String get profileRewardsCoins => 'المكافآت والعملات';

  @override
  String get profileScrapbook => 'سجل القصاصات';

  @override
  String get profileSound => 'الصوت';

  @override
  String get profileSubscription => 'الاشتراك';

  @override
  String get profileSubscriptionsManaged =>
      'تُدار الاشتراكات في App Store / Google Play';

  @override
  String get profileUpgradeSubtitle =>
      'حلقات غير محدودة، بدون إعلانات، جودة عالية';

  @override
  String get profileVipMember => 'عضو VIP';

  @override
  String profileVipUntil(String date) {
    return 'VIP حتى $date';
  }

  @override
  String get rewardsAdUnavailable => 'الإعلان غير متاح، حاول لاحقاً';

  @override
  String get rewardsAlreadyClaimed => 'تمت المطالبة من قبل';

  @override
  String get rewardsAlreadyCompleted => 'مكتمل من قبل';

  @override
  String get rewardsApply => 'تطبيق';

  @override
  String rewardsBonusCoins(int coins) {
    return '+$coins عملة إضافية!';
  }

  @override
  String get rewardsChestNotReady => 'الصندوق غير جاهز بعد';

  @override
  String rewardsClaimCoins(int coins) {
    return 'طالب بـ $coins عملة';
  }

  @override
  String rewardsCoinsEarned(int coins) {
    return '+$coins عملة!';
  }

  @override
  String get rewardsDailyBonusLimit => 'وصلت إلى حد المكافأة اليومية';

  @override
  String get rewardsEnterCode => 'أدخل الرمز';

  @override
  String rewardsEventBanner(String multiplier, String name) {
    return '$name — المكافآت ×$multiplier!';
  }

  @override
  String get rewardsHaveFriendCode => 'لديك رمز صديق؟';

  @override
  String get rewardsInvalidReferral => 'رمز الإحالة غير صالح';

  @override
  String get rewardsInviteFriends => 'ادعُ الأصدقاء';

  @override
  String get rewardsInviteFriendsSubtitle => 'شارك رمزك، وكلاكما يكسب عملات';

  @override
  String get rewardsLuckyWheel => 'عجلة الحظ';

  @override
  String get rewardsLuckyWheelSubtitle =>
      'أدرها يومياً للحصول على عملات إضافية';

  @override
  String rewardsMinWatchedToday(int minutes) {
    return 'شاهدت $minutes دقيقة اليوم';
  }

  @override
  String get rewardsNoCoinsToClaim => 'لا عملات للمطالبة بها بعد';

  @override
  String get rewardsNothingToClaim => 'لا شيء للمطالبة به بعد';

  @override
  String rewardsReferralBonus(int coins) {
    return '+$coins عملة مكافأة إحالة!';
  }

  @override
  String get rewardsReferralCopied => 'تم نسخ رمز الإحالة';

  @override
  String get rewardsReferralWindowClosed =>
      'أُغلقت نافذة الـ 24 ساعة لتطبيق الرمز.';

  @override
  String rewardsReferralWindowOpen(String deadline) {
    return 'يمكن تطبيق الرموز خلال 24 ساعة من التسجيل — حتى $deadline.';
  }

  @override
  String get rewardsSeriesRewards => 'مكافآت السلاسل';

  @override
  String get rewardsSeriesRewardsSubtitle =>
      'واصل المشاهدة لكسب المزيد من العملات';

  @override
  String get rewardsStarterTasks => 'مهام البداية';

  @override
  String get rewardsStarterTasksSubtitle =>
      'أكملها مرة واحدة للحصول على عملات إضافية';

  @override
  String get rewardsStreakChestMessage => 'حافظ على سلسلتك لفتح الصندوق.';

  @override
  String get rewardsStreakRisk =>
      'تنتهي سلسلتك اليوم — سجّل دخولك أدناه للحفاظ عليها!';

  @override
  String rewardsTodayProgress(int cap, int claimed) {
    return 'اليوم $claimed/$cap';
  }

  @override
  String get rewardsTreasureChests => 'صناديق الكنز';

  @override
  String get rewardsTreasureChestsSubtitle => 'شاهد الحلقات لفتح الصناديق';

  @override
  String rewardsWatchProgress(int block, int coins, int into) {
    return '$into/$block دقيقة نحو +$coins عملة التالية';
  }

  @override
  String get rewardsWatchTime => 'مكافآت وقت المشاهدة';

  @override
  String get rewardsWatchTimeSubtitle => 'اكسب عملات بمجرد المشاهدة';

  @override
  String rewardsWheelCoins(int coins) {
    return '+$coins عملة من العجلة!';
  }

  @override
  String get rewardsYourReferralCode => 'رمز الإحالة الخاص بك';

  @override
  String get tasteQuizChooseWorld => 'اختر هذا العالم';

  @override
  String get tasteQuizKeepWorld => 'احتفظ بعالمي الحالي';

  @override
  String get worldClassic => 'كلاسيك';

  @override
  String get worldCup26Badge => 'كأس العالم \'26';

  @override
  String get worldJustWatch => 'مشاهدة فقط';

  @override
  String get worldJustWatchShort => 'مشاهدة فقط.';

  @override
  String get worldPickerOrPick => 'أو اختر عالم رفيق';

  @override
  String get worldPureWatching => 'تجربة المشاهدة النقية. مشاهدة فقط.';

  @override
  String get coinHistoryTitle => 'عملاتي';

  @override
  String get coinBalanceLabel => 'رصيد العملات';

  @override
  String get coinHistoryLoadError => 'تعذر تحميل سجل عملاتك.';

  @override
  String get coinHistoryEmpty =>
      'لا توجد معاملات بعد.\nاكسب العملات بالمشاهدة وإكمال المكافآت!';

  @override
  String get loadMore => 'تحميل المزيد';

  @override
  String coinHistoryBalanceLine(String date, int balance) {
    return '$date • الرصيد: $balance';
  }

  @override
  String get deleteAccountDialogTitle => 'حذف الحساب؟';

  @override
  String get deleteAccountWarningText =>
      'يؤدي هذا إلى حذف حسابك وعملاتك وسجل المشاهدة وبيانات الاشتراك نهائيًا. لا يمكن التراجع عن هذا الإجراء.\n\nاكتب DELETE للتأكيد.';

  @override
  String get deleteAccountTypeDelete => 'اكتب DELETE';

  @override
  String get deleteAccountPasswordLabel =>
      'كلمة المرور (حسابات البريد الإلكتروني)';

  @override
  String get deleteAccountConfirmButton => 'حذف الحساب';

  @override
  String get editProfileNameLengthError =>
      'يجب أن يكون الاسم من 1 إلى 60 حرفًا.';

  @override
  String get editProfileSaved => 'تم حفظ الملف الشخصي';

  @override
  String editProfileSaveError(String error) {
    return 'تعذر الحفظ: $error';
  }

  @override
  String get editProfileDisplayName => 'الاسم المعروض';

  @override
  String get editProfileChooseAvatar => 'اختر صورة رمزية';

  @override
  String get editProfileSignInProvider => 'مزوّد تسجيل الدخول';

  @override
  String get save => 'حفظ';

  @override
  String get appLockIncorrectPin => 'رقم PIN غير صحيح — حاول مرة أخرى';

  @override
  String get appLockLockedTitle => 'تطبيق HERO DRAMA مقفل';

  @override
  String get appLockEnterPin => 'أدخل رقم PIN للمتابعة';

  @override
  String get appLockUseBiometrics => 'استخدام البصمة';

  @override
  String get appLockForgotPin => 'نسيت رقم PIN؟';

  @override
  String get appLockResetTitle => 'إعادة تعيين قفل التطبيق؟';

  @override
  String get appLockResetBody =>
      'يؤدي هذا إلى تسجيل خروجك وإزالة قفل التطبيق. بعد تسجيل الدخول مجددًا يمكنك تعيين رقم PIN جديد في الإعدادات.';

  @override
  String get appLockSignOutReset => 'تسجيل الخروج وإعادة تعيين القفل';

  @override
  String get soundNotAvailable => 'الصوت غير متاح';

  @override
  String get soundMusic => 'الموسيقى';

  @override
  String get soundMusicSubtitle =>
      'تُشغَّل أثناء التصفح، ولا تُشغَّل أبدًا أثناء الفيديو';

  @override
  String get soundEffects => 'المؤثرات الصوتية';

  @override
  String get soundEffectsSubtitle => 'أصوات النقر والتبويبات والتجهيز والترقية';

  @override
  String get soundNightSubtitle => 'ترجمة أكبر وأهدأ لأواخر المساء';

  @override
  String get soundCinemaSubtitle =>
      'فتح الحلقات مع إخفاء عناصر التحكم وبدون تعليقات طائرة';

  @override
  String get soundDanmakuSubtitle =>
      'بعض الرموز والعبارات المعدّة مسبقًا تنساب فوق الفيديو. لا كتابة ولا محادثة';

  @override
  String get soundWeatherEvents => 'أحداث الطقس';

  @override
  String get soundWeatherSubtitle =>
      'مطر وغيوم والمزيد، وشخصيتك تتفاعل. لا يظهر فوق الفيديو أبدًا';

  @override
  String get soundCalmMode => 'الوضع الهادئ';

  @override
  String get soundCalmSubtitle => 'صوت محيطي فقط، بدون رسوم متحركة';

  @override
  String get soundFrequency => 'التكرار';

  @override
  String get soundFreqRare => 'نادر';

  @override
  String get soundFreqNormal => 'عادي';

  @override
  String get soundFreqOften => 'متكرر';

  @override
  String soundPreviewKind(String name) {
    return 'معاينة $name';
  }

  @override
  String get pleaseConfirmYourPassword => 'يرجى تأكيد كلمة المرور';

  @override
  String get emailAuthTermsAgreement =>
      'بإنشاء حساب، فأنت توافق على شروط الخدمة وسياسة الخصوصية لدينا';

  @override
  String get emailAuthAccountCreated => 'تم إنشاء الحساب بنجاح';

  @override
  String get legalHubSubtitle => 'المستندات القانونية ومعلومات عن التطبيق.';

  @override
  String get legalPrivacySubtitle => 'ما البيانات التي نجمعها وكيف نستخدمها';

  @override
  String get legalTermsSubtitle => 'قواعد استخدام HERO DRAMA';

  @override
  String get legalSubscriptionTitle => 'الاشتراك والمشتريات';

  @override
  String get legalSubscriptionSubtitle =>
      'الفوترة والتجديد والإلغاء والاسترداد';

  @override
  String get legalLicensesTitle => 'التراخيص وحول التطبيق';

  @override
  String get legalLicensesSubtitle =>
      'تراخيص المصادر المفتوحة ومعلومات التطبيق';

  @override
  String legalEffectiveDate(String date) {
    return 'تاريخ السريان: $date';
  }

  @override
  String legalVersionLabel(String version) {
    return 'الإصدار $version';
  }

  @override
  String get legalOpenSourceLicenses => 'تراخيص المصادر المفتوحة';

  @override
  String get legalOpenSourceLicensesSubtitle =>
      'تراخيص البرامج مفتوحة المصدر المستخدمة في هذا التطبيق';

  @override
  String get missionsTitle => 'المهام';

  @override
  String get missionsLoadFailed => 'تعذر تحميل المهام. أعد المحاولة';

  @override
  String get sectionToday => 'اليوم';

  @override
  String get sectionThisWeek => 'هذا الأسبوع';

  @override
  String get sectionEarlier => 'الأقدم';

  @override
  String missionsResetsIn(String label) {
    return 'يُعاد التعيين بعد $label';
  }

  @override
  String get missionsLongGame => 'اللعبة الطويلة';

  @override
  String get missionsNeverResets => 'لا يُعاد تعيينه أبدًا. يُدفع مرة واحدة.';

  @override
  String get missionsCountingNote =>
      'تُحتسب المشاهدة فقط في كل مهمة: تُحتسب الحلقة عند تشغيلها حتى نهايتها، وتأتي الدقائق من وقت التشغيل الفعلي، وليس من شريط التمرير أبدًا.';

  @override
  String missionsCoinsReadyHeader(int coins, String label) {
    return '$coins عملة جاهزة للمطالبة · يُعاد تعيين اليوم بعد $label';
  }

  @override
  String missionsCoinsEarnedHeader(int coins, String label) {
    return '$coins عملة من مهام اليوم · يُعاد تعيين اليوم بعد $label';
  }

  @override
  String missionsCoinsReady(int coins) {
    return '$coins عملة جاهزة للمطالبة';
  }

  @override
  String get missionsAllDoneToday => 'أنجزت كل شيء اليوم · عد غدًا';

  @override
  String missionsProgressMin(int progress, int target) {
    return '$progress/$target دقيقة';
  }

  @override
  String missionsProgressDays(int progress, int target) {
    return '$progress/$target يوم';
  }

  @override
  String missionsEntryStart(int coins) {
    return 'شاهد حلقة للبدء · حتى $coins عملة اليوم';
  }

  @override
  String missionsEntryProgressWaiting(int done, int total, int coins) {
    return 'أنجزت $done من $total اليوم · $coins عملة بانتظارك';
  }

  @override
  String missionsEntryProgress(int done, int total) {
    return 'أنجزت $done من $total اليوم';
  }

  @override
  String get mission_d_peak_title => 'ساعة الذروة';

  @override
  String get mission_d_peak_desc => 'أكمل حلقة بين 20:00 و23:00.';

  @override
  String get mission_d_min20_title => 'عشرون دقيقة';

  @override
  String get mission_d_min20_desc => 'شاهد 20 دقيقة اليوم.';

  @override
  String get mission_d_series3_title => 'المُتذوّق';

  @override
  String get mission_d_series3_desc => 'أكمل حلقة في 3 مسلسلات مختلفة اليوم.';

  @override
  String get mission_d_worlds2_title => 'عالمان';

  @override
  String get mission_d_worlds2_desc => 'أكمل حلقة في عالمين مختلفين اليوم.';

  @override
  String get mission_d_ep3_title => 'ثلاث حلقات الليلة';

  @override
  String get mission_d_ep3_desc => 'أكمل 3 حلقات اليوم.';

  @override
  String get mission_w_min180_title => 'ثلاث ساعات';

  @override
  String get mission_w_min180_desc => 'شاهد 3 ساعات هذا الأسبوع.';

  @override
  String get mission_w_ep15_title => 'خمس عشرة حلقة هذا الأسبوع';

  @override
  String get mission_w_ep15_desc => 'أكمل 15 حلقة هذا الأسبوع.';

  @override
  String get mission_w_days5_title => 'خمسة أيام متتالية';

  @override
  String get mission_w_days5_desc => 'أكمل حلقة في 5 أيام مختلفة هذا الأسبوع.';

  @override
  String get mission_w_series2_title => 'مسلسلان كاملان';

  @override
  String get mission_w_series2_desc =>
      'شاهد مسلسلين حتى حلقتهما الأخيرة هذا الأسبوع.';

  @override
  String get mission_l_min600_title => 'ماراثون العشر ساعات';

  @override
  String get mission_l_min600_desc => 'شاهد 10 ساعات في المجموع.';

  @override
  String get mission_l_ep100_title => 'نادي المئة حلقة';

  @override
  String get mission_l_ep100_desc => 'أكمل 100 حلقة في المجموع.';

  @override
  String get mission_l_series10_title => 'عشرة مسلسلات منجزة';

  @override
  String get mission_l_series10_desc => 'شاهد 10 مسلسلات حتى حلقتها الأخيرة.';

  @override
  String get notificationsMarkAllRead => 'تحديد الكل كمقروء';

  @override
  String get notificationsEmptyTitle => 'لا توجد إشعارات بعد';

  @override
  String get notificationsEmptyBody => 'سنعلمك عند حدوث شيء جديد.';

  @override
  String get notificationsJustNow => 'الآن';

  @override
  String get notificationsYesterday => 'أمس';

  @override
  String notificationsWeeksAgo(int weeks) {
    return 'قبل $weeks أسبوع';
  }

  @override
  String get purchaseHistoryTitle => 'سجل المشتريات';

  @override
  String purchaseHistoryLoadError(String error) {
    return 'خطأ في تحميل سجل المشتريات: $error';
  }

  @override
  String get purchaseHistoryEmptyTitle => 'لا يوجد سجل مشتريات';

  @override
  String get purchaseHistoryEmptyBody => 'سيظهر سجل مشترياتك هنا';

  @override
  String get purchaseHistoryTxnCopied => 'تم نسخ معرّف المعاملة';

  @override
  String get scrapbookChooseMemory => 'اختر ذكرى';

  @override
  String get scrapbookCompanionPoses => 'أوضاع الرفيق';

  @override
  String get scrapbookPosters => 'الملصقات';

  @override
  String get scrapbookLeaveEmpty => 'اترك الإطار فارغًا';

  @override
  String get scrapbookTapToAdd => 'اضغط للإضافة';

  @override
  String get scrapbookPickSticker => 'اختر ملصقًا ثم اضغط على الصفحة';

  @override
  String get scrapbookTapToPlace => 'اضغط على الصفحة لوضعه';

  @override
  String get scrapbookClearStickers => 'مسح الملصقات';

  @override
  String get trialStarted => 'بدأت الفترة التجريبية على هذا الجهاز.';

  @override
  String get trialIntro => 'سبعة أيام مع تجربة الرفيق الكاملة، على هذا الجهاز.';

  @override
  String get trialActiveOneDay => 'الفترة التجريبية نشطة — تبقّى يوم واحد';

  @override
  String trialActiveDays(int days) {
    return 'الفترة التجريبية نشطة — تبقّى $days يوم';
  }

  @override
  String get trialManageSubscription => 'إدارة الاشتراك';

  @override
  String get trialStart => 'ابدأ الفترة التجريبية لمدة 7 أيام';

  @override
  String get trialSeePlans => 'عرض خطط الاشتراك';

  @override
  String get trialCoversTitle => 'ما تشمله الفترة التجريبية';

  @override
  String get trialBenefitWorldsTitle => 'كل العوالم والرفقاء';

  @override
  String get trialBenefitWorldsBody =>
      'العوالم الخمسة كلها بمشاهدها الليلية وطقسها وأوضاعها.';

  @override
  String get trialBenefitCinemaTitle =>
      'وضع السينما والتعليقات الطائرة وبطاقات المشاركة';

  @override
  String get trialBenefitCinemaBody =>
      'شاهد مع طبقة التعليقات وصدّر بطاقة مشاركة.';

  @override
  String get trialBenefitBondTitle =>
      'مذكرات الرابطة وحفلة المشاهدة وألبوم القصاصات';

  @override
  String get trialBenefitBondBody =>
      'شاشات الرفيق: بطاقة الكوكبة وردهة الحفلة والألبوم.';

  @override
  String get trialBillingNote =>
      'تُحفظ فترة التجربة على هذا الجهاز. لا تبدأ الفوترة من هذه الشاشة: ما تزال حالة الاشتراك تأتي من Google Play أو App Store.';

  @override
  String get maintenanceTitle => 'سنعود قريبًا';

  @override
  String get maintenanceDefaultMessage =>
      'تطبيق HERO DRAMA متوقف مؤقتًا للصيانة. يرجى المحاولة مرة أخرى قريبًا!';

  @override
  String get maintenanceStillDown =>
      'ما تزال الصيانة جارية — يرجى المحاولة بعد قليل.';

  @override
  String get progressMaxLevel => 'المستوى الأقصى';

  @override
  String progressXpToLevel(int xp, int next, int level) {
    return '$xp / $next نقطة خبرة للوصول إلى المستوى $level';
  }

  @override
  String get progressStreak => 'سلسلة الأيام';

  @override
  String get progressStreakHow =>
      'افتح التطبيق في أيام متتالية. إذا فاتك يوم تبدأ السلسلة من جديد.';

  @override
  String get progressOneDay => 'يوم واحد';

  @override
  String progressDays(int count) {
    return '$count يوم';
  }

  @override
  String progressBondWith(String name) {
    return 'الرابطة مع $name';
  }

  @override
  String get progressBondHow =>
      'تنمو كل يوم تفتح فيه التطبيق. تفتح مظاهر جديدة في اليومين 3 و7.';

  @override
  String get progressWatching => 'المشاهدة';

  @override
  String progressXpAmount(int xp) {
    return '$xp نقطة خبرة';
  }

  @override
  String get progressWatchingHow =>
      'كل حلقة تكملها وكل مسلسل تنهيه وكل زيارة يومية.';

  @override
  String get progressAccessories => 'الإكسسوارات';

  @override
  String get progressAccessoriesHow =>
      'الإكسسوارات التي تشتريها أو تهديها لرفيقك.';

  @override
  String get progressSupportHow =>
      'مشتريات المتجر. اختيارية، ولا تحتاجها أبدًا للتقدم.';

  @override
  String get paywallPurchaseSuccess => 'تم الشراء بنجاح! تم فتح ميزات Pro.';

  @override
  String paywallPurchaseSaveError(String error) {
    return 'اكتمل الشراء ولكن حدث خطأ أثناء حفظ البيانات: $error';
  }

  @override
  String get paywallContinueToApp => 'المتابعة إلى التطبيق';

  @override
  String get featureListTitle => 'ميزات Pro';

  @override
  String get featureUnlimitedRecordingsTitle => 'تسجيلات غير محدودة';

  @override
  String get featureUnlimitedRecordingsDesc =>
      'سجّل بقدر ما تريد دون أي حدود زمنية';

  @override
  String get featureCloudSyncTitle => 'المزامنة السحابية';

  @override
  String get featureCloudSyncDesc =>
      'نسخ احتياطي تلقائي ومزامنة عبر جميع أجهزتك';

  @override
  String get featureAudioProcessingTitle => 'معالجة صوت متقدمة';

  @override
  String get featureAudioProcessingDesc =>
      'تقليل الضوضاء وإلغاء الصدى وتحسين الصوت';

  @override
  String get featureExportFormatsTitle => 'تنسيقات تصدير متعددة';

  @override
  String get featureExportFormatsDesc =>
      'التصدير إلى MP3 وWAV وFLAC والمزيد من التنسيقات الاحترافية';

  @override
  String get featureCustomCategoriesTitle => 'فئات مخصصة';

  @override
  String get featureCustomCategoriesDesc =>
      'نظّم تسجيلاتك بفئات مخصصة غير محدودة';

  @override
  String get featureAutoBackupTitle => 'النسخ الاحتياطي التلقائي';

  @override
  String get featureAutoBackupDesc => 'نسخ احتياطي تلقائي لمنع فقدان البيانات';

  @override
  String get featurePrioritySupportTitle => 'دعم ذو أولوية';

  @override
  String get featurePrioritySupportDesc =>
      'احصل على المساعدة بشكل أسرع مع دعم العملاء ذي الأولوية';

  @override
  String get featureAdvancedAnalyticsTitle => 'تحليلات متقدمة';

  @override
  String get featureAdvancedAnalyticsDesc =>
      'رؤى تفصيلية حول أنماط التسجيل والاستخدام لديك';

  @override
  String get benefitsTitle => 'لماذا تختار Pro؟';

  @override
  String get benefitProQualityTitle => 'جودة احترافية';

  @override
  String get benefitProQualityDesc =>
      'سجّل صوتًا بجودة الاستوديو مع معالجة متقدمة وتقليل للضوضاء';

  @override
  String get benefitNeverLoseTitle => 'لن تفقد أعمالك أبدًا';

  @override
  String get benefitNeverLoseDesc =>
      'يضمن النسخ الاحتياطي السحابي التلقائي بقاء تسجيلاتك آمنة دائمًا';

  @override
  String get benefitWorkAnywhereTitle => 'اعمل من أي مكان';

  @override
  String get benefitWorkAnywhereDesc =>
      'يمكنك الوصول إلى تسجيلاتك من أي جهاز مع مزامنة سلسة';

  @override
  String get benefitSaveTimeTitle => 'وفّر الوقت والمال';

  @override
  String get benefitSaveTimeDesc =>
      'ميزات احترافية كانت ستكلفك مئات الدولارات في أدوات منفصلة';

  @override
  String get discountYearlyProPlan => 'خطة PRO السنوية';

  @override
  String get discountNoThanks => 'لا شكرًا';

  @override
  String get discountSpecialOffer => 'عرض خاص';

  @override
  String discountOffLabel(String discount) {
    return 'خصم $discount';
  }

  @override
  String discountClaimOff(String discount) {
    return 'احصل على خصم $discount';
  }

  @override
  String get discountFeatureUnlimited => 'إنشاء موسيقى غير محدود';

  @override
  String get discountFeatureVoices => 'جميع أصوات وأنماط الذكاء الاصطناعي';

  @override
  String get discountFeatureNoAds => 'بدون إعلانات · دعم ذو أولوية';

  @override
  String get interestPickerTitle => 'ما الذي يعجبك؟';

  @override
  String get interestPickerSkip => 'تخطي';

  @override
  String get interestPickerSubtitle =>
      'اختر بعض الأنواع وستظهر مسلسلاتك أولًا في صفحة الاكتشاف.';

  @override
  String get interestPickerGenres => 'الأنواع';

  @override
  String get interestPickerCountry => 'الدولة';

  @override
  String interestPickerContinueWithCount(int count) {
    return 'المتابعة مع $count';
  }

  @override
  String get privacySettingsTitle => 'إعدادات الخصوصية';

  @override
  String get privacySettingsIntro =>
      'بموافقتك، سنستخدم نحن وشركاؤنا من الأطراف الثالثة تقنيات التتبع التالية داخل التطبيق. يمكنك اختيار تقنيات التتبع غير التقنية التي نستخدمها.';

  @override
  String get privacySettingsTechnical => 'تقنية';

  @override
  String get privacySettingsTechnicalDesc =>
      'ضرورية لعمل التطبيق بشكل صحيح أو تُستخدم من قبلنا فقط لإجراء تحليلات إحصائية مجمعة.';

  @override
  String get privacySettingsAnalytics => 'التحليلات';

  @override
  String get privacySettingsAnalyticsDesc =>
      'تُستخدم لتتبع حركة التطبيق وأدائه، والميزات الأكثر والأقل شيوعًا، وكيفية تنقلك في التطبيق. قد يتم تعيين هذه المتعقبات من قبلنا أو من قبل شركائنا من الأطراف الثالثة.';

  @override
  String get privacySettingsAnalyticsDetail =>
      'تساعدنا متعقبات التحليلات على فهم كيفية تفاعل المستخدمين مع تطبيقنا، وتحديد الميزات الشائعة، وتحسين تجربة المستخدم بشكل عام.';

  @override
  String get privacySettingsProfiling => 'التنميط';

  @override
  String get privacySettingsProfilingDesc =>
      'تُستخدم لتقديم خدمات وإعلانات مخصصة بناءً على البيانات التي تشاركها وسلوكك داخل التطبيق، ولقياس فعالية إعلاناتنا. قد يتم تعيين هذه المتعقبات من قبلنا أو من قبل شركائنا من الأطراف الثالثة.';

  @override
  String get privacySettingsProfilingDetail =>
      'تتيح لنا متعقبات التنميط تخصيص تجربتك وعرض محتوى وإعلانات ذات صلة بناءً على اهتماماتك وسلوكك.';

  @override
  String get privacySettingsDenyNonEssential => 'رفض غير الضروري';

  @override
  String get privacySettingsAcceptAll => 'قبول الكل';

  @override
  String get onboardingLegalPrefix => 'بالمتابعة، أنت توافق على ';

  @override
  String get onboardingLegalMiddle => ' وتؤكد أنك قرأت ';

  @override
  String onboardingWelcomeTo(String appName) {
    return 'مرحبًا بك في $appName';
  }

  @override
  String get onboardingWelcomeToLabel => 'مرحبًا بك في';

  @override
  String get onboardingPageWelcomeDesc =>
      'آلاف المسلسلات القصيرة، جاهزة للمشاهدة في أي وقت.';

  @override
  String get onboardingPageBiteSizedTitle => 'دراما قصيرة الحلقات';

  @override
  String get onboardingPageBiteSizedDesc =>
      'قصص آسرة تُروى في حلقات عمودية سريعة.';

  @override
  String get onboardingPageNeverMissTitle => 'لا تفوّت أي حلقة';

  @override
  String get onboardingPageNeverMissDesc =>
      'تابع مسلسلاتك المفضلة وتابع من حيث توقفت تمامًا.';

  @override
  String get onboardingPageEarnTitle => 'اكسب وافتح';

  @override
  String get onboardingPageEarnDesc =>
      'اجمع العملات اليومية وافتح الحلقات المميزة.';

  @override
  String get onboardingStartWatching => 'ابدأ المشاهدة';

  @override
  String get onboardingHeroThousandsOfDramas => 'آلاف المسلسلات';

  @override
  String get welcomeToHeroDrama => 'مرحبًا بك في HERO DRAMA!';

  @override
  String get paywallFeatureUnlockAll => 'Unlimited episodes';

  @override
  String get paywallFeatureAdFree => 'Ad-free watching';

  @override
  String get paywallFeatureHdQuality => 'HD streaming';

  @override
  String get paywallFeatureBonusCoins => 'Bonus coins';

  @override
  String get paywallFeatureVipOnly => 'VIP-only dramas';

  @override
  String get guestServerUnreachable =>
      'تعذّر الوصول إلى الخادم. تحقق من اتصالك وحاول مرة أخرى.';

  @override
  String get guestSignInFailedRetry => 'فشل تسجيل الدخول كضيف. حاول مرة أخرى.';

  @override
  String get guestSignInFailedConnection =>
      'فشل تسجيل الدخول كضيف. تحقق من اتصالك وحاول مرة أخرى.';

  @override
  String get discoverSearchHint => 'ابحث عن الدراما';

  @override
  String get discoverEmpty => 'لا يوجد شيء هنا بعد';

  @override
  String get discoverGenreEmpty => 'لا يوجد محتوى في هذا التصنيف بعد';

  @override
  String get continueWatchingTitle => 'متابعة المشاهدة';

  @override
  String continueWatchingMinLeft(int minutes) {
    return 'تبقّى $minutes دقيقة';
  }

  @override
  String continueWatchingSecLeft(int seconds) {
    return 'تبقّى $seconds ثانية';
  }

  @override
  String get sortCatalogue => 'الكتالوج';

  @override
  String get sortMostWatched => 'الأكثر مشاهدة';

  @override
  String get sortNewest => 'الأحدث';

  @override
  String get sortShortest => 'الأقصر';
}
