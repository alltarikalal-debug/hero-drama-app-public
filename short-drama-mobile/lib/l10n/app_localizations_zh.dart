// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appTitle => 'HERO DRAMA';

  @override
  String get settings => '设置';

  @override
  String get language => '语言';

  @override
  String get selectLanguage => '选择语言';

  @override
  String languageChanged(String languageName) {
    return '语言已切换为 $languageName';
  }

  @override
  String failedToChangeLanguage(String error) {
    return '切换语言失败：$error';
  }

  @override
  String get selectFromGallery => '从相册选择';

  @override
  String get uploadAndEdit => '上传并编辑';

  @override
  String get pleaseSelectImageFirst => '请先选择一张图片';

  @override
  String get featured => '精选推荐';

  @override
  String get pro => 'Pro';

  @override
  String get darkMode => '深色模式';

  @override
  String get lightMode => '浅色模式';

  @override
  String get rewardDailyCheckIn => '每日签到';

  @override
  String rewardDailyCheckInToday(int amount) {
    return '✦ 今日 $amount';
  }

  @override
  String rewardDailyCheckInTomorrowHint(int amount) {
    return '明天签到可得 ✦ $amount';
  }

  @override
  String get rewardClaimed => '已领取';

  @override
  String get rewardClaim => '领取';

  @override
  String get rewardShare => '分享';

  @override
  String rewardCreditsEarned(int count) {
    return '+$count 福利';
  }

  @override
  String rewardCreditsEarnedPlural(int count) {
    return '+$count 福利';
  }

  @override
  String get rewardAlreadyClaimedToday => '今日已领取';

  @override
  String get rewardLimitReached => '今日已达上限';

  @override
  String get rewardActionFailed => '奖励领取失败，请重试。';

  @override
  String get rewardDailyShareCreation => '每日分享创作';

  @override
  String rewardPerShareSuffix(int maxShares) {
    return ' / 次分享，最多 $maxShares 次';
  }

  @override
  String rewardShareEarnedFooter(int maxPerDay, int earnedSoFar) {
    return '每天分享最多可赚 ✦ $maxPerDay，你已赚得 ✦ $earnedSoFar。';
  }

  @override
  String get rewardView => '查看';

  @override
  String get rewardInviteNewFriend => '邀请新朋友';

  @override
  String get rewardPerFriendSuffix => ' / 位朋友';

  @override
  String rewardInviteFriendsFooter(int maxFriends, int invitedCount) {
    return '最多可邀请 $maxFriends 位朋友赚取 Pro 福利，你已邀请 $invitedCount 位。';
  }

  @override
  String get rewardInvite => '邀请';

  @override
  String settingsProfileFriendsPlaceholder(int count) {
    return '$count 位朋友';
  }

  @override
  String get settingsProfileUpgradeSubtitle => '无限剧集、无广告和独家短剧';

  @override
  String get settingsProfileProSubtitle => '无限剧集与无广告已解锁';

  @override
  String get settingsProfileUpgrade => '升级';

  @override
  String get settingsPromoBannerTitle => '开通 Pro';

  @override
  String get settingsProBannerTitle => 'VIP 会员';

  @override
  String get settingsContactUs => '联系我们';

  @override
  String get settingsProfileSignIn => '登录';

  @override
  String get settingsProfileInvite => '邀请';

  @override
  String get weeklyStreakSectionTitle => '每周连签';

  @override
  String get weeklyStreakClaimGift => '领取';

  @override
  String get weeklyStreakClaimed => '已领取';

  @override
  String get weeklyStreakDayMon => '周一';

  @override
  String get weeklyStreakDayTue => '周二';

  @override
  String get weeklyStreakDayWed => '周三';

  @override
  String get weeklyStreakDayThu => '周四';

  @override
  String get weeklyStreakDayFri => '周五';

  @override
  String get weeklyStreakDaySat => '周六';

  @override
  String get weeklyStreakDaySun => '周日';

  @override
  String get weeklyStreakModalTitle => '每周礼包';

  @override
  String get weeklyStreakModalBody => '你本周每天都来了！';

  @override
  String weeklyStreakModalReward(int count) {
    return '+$count 免费福利';
  }

  @override
  String get weeklyStreakModalFootnote => '已加入你的 Pro 福利余额。';

  @override
  String get weeklyStreakCollect => '领取福利';

  @override
  String get weeklyStreakCollecting => '领取中…';

  @override
  String weeklyStreakSuccess(int count) {
    return '已添加 $count 免费福利！';
  }

  @override
  String get weeklyStreakClaimFailed => '领取奖励失败，请稍后重试。';

  @override
  String get weeklyStreakUnavailable => '每周奖励暂不可用。';

  @override
  String get reminder => '提醒';

  @override
  String get notifications => '通知';

  @override
  String get notificationsEnabled => '通知已开启';

  @override
  String get notificationsDisabled => '通知已关闭。你可以在设备设置中开启。';

  @override
  String get notificationsDisabledShort => '已关闭';

  @override
  String get notificationSettingsDescription => '管理你的推送通知偏好';

  @override
  String get pushNotifications => '推送通知';

  @override
  String get redeemCode => '兑换码';

  @override
  String get rateUs => '给我们评分';

  @override
  String get support => '支持';

  @override
  String get restorePurchase => '恢复购买';

  @override
  String get chatHistory => '聊天记录';

  @override
  String get termsOfUse => '使用条款';

  @override
  String get privacyPolicy => '隐私政策';

  @override
  String get followUsOnInstagram => '在 Instagram 上关注我们';

  @override
  String get followUsOnFacebook => '在 Facebook 上关注我们';

  @override
  String get followUsOnX => '在 X 上关注我们';

  @override
  String get followUsOnTiktok => '在 TikTok 上关注我们';

  @override
  String get initializingServices => '正在初始化服务...';

  @override
  String get loadingConfiguration => '正在加载配置...';

  @override
  String get ready => '就绪！';

  @override
  String get retry => '重试';

  @override
  String get selectPhoto => '选择照片';

  @override
  String get takeAPicture => '拍照';

  @override
  String get recentlyUsed => '最近使用';

  @override
  String get uploadFromGallery => '从相册上传';

  @override
  String get continueButton => '继续';

  @override
  String get describeWhatYouWant => '描述你想要的效果';

  @override
  String get inputPromptHintExample => '例如：“调亮一点”或“移除背景”';

  @override
  String get writeYourPromptToEditThisImage => '写下你的提示词来编辑这张图片';

  @override
  String get uploadedImage => '已上传的图片';

  @override
  String errorLoadingChat(String error) {
    return '加载聊天出错：$error';
  }

  @override
  String get chatDeleted => '聊天已删除';

  @override
  String errorDeletingChat(String error) {
    return '删除聊天出错：$error';
  }

  @override
  String get noChatHistory => '暂无聊天记录';

  @override
  String get yourChatConversationsWillAppearHere => '你的聊天会话会显示在这里';

  @override
  String messages(num count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.compact(
      locale: localeName,
    );
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString 条消息',
      one: '1 条消息',
      zero: '没有消息',
    );
    return '$_temp0';
  }

  @override
  String get justNow => '刚刚';

  @override
  String minutesAgo(int minutes) {
    return '$minutes分钟前';
  }

  @override
  String hoursAgo(int hours) {
    return '$hours小时前';
  }

  @override
  String get yesterday => '昨天';

  @override
  String daysAgo(int days) {
    return '$days天前';
  }

  @override
  String get signInSignUp => '登录 / 注册';

  @override
  String get continueWithGoogle => '使用 Google 继续';

  @override
  String get continueWithApple => '使用 Apple 继续';

  @override
  String get continueWithEmail => '使用邮箱继续';

  @override
  String get saveYourEditsAndSyncAcrossDevices => '保存你的编辑并跨设备同步';

  @override
  String get userIdCopiedToClipboard => '用户 ID 已复制到剪贴板';

  @override
  String get deleteAccount => '删除账号';

  @override
  String get deleteAccountTitle => '删除账号？';

  @override
  String get deleteAccountWarning =>
      '这将永久删除你的账号及所有相关数据，包括观看历史、收藏、进度、金币和个人资料。商店订阅不会自动取消。此操作无法撤销。';

  @override
  String get deleteAccountConfirm => '删除我的账号';

  @override
  String get deleteAccountCancel => '取消';

  @override
  String get deleteAccountSuccess => '你的账号删除申请已提交';

  @override
  String get deleteAccountFailed => '无法提交账号删除申请，请重试。';

  @override
  String get deleteAccountProcessing => '正在提交删除申请…';

  @override
  String get signedOutSuccessfully => '已成功退出登录';

  @override
  String get successfullySignedInWithGoogle => '已使用 Google 成功登录';

  @override
  String get googleSignInCancelledOrFailed => 'Google 登录已取消或失败';

  @override
  String errorSigningInWithGoogle(String error) {
    return '使用 Google 登录出错：$error';
  }

  @override
  String get appleSignInOnlyAvailableOnIOS => 'Apple 登录仅适用于 iOS 和 macOS';

  @override
  String get successfullySignedInWithApple => '已使用 Apple 成功登录';

  @override
  String get appleSignInCancelledOrFailed => 'Apple 登录已取消或失败';

  @override
  String errorSigningInWithApple(String error) {
    return '使用 Apple 登录出错：$error';
  }

  @override
  String get emailAuthentication => '邮箱认证';

  @override
  String get signInOrCreateNewAccount => '登录或创建新账号';

  @override
  String get signIn => '登录';

  @override
  String get register => '注册';

  @override
  String get email => '邮箱';

  @override
  String get enterYourEmail => '输入你的邮箱';

  @override
  String get pleaseEnterYourEmail => '请输入你的邮箱';

  @override
  String get pleaseEnterValidEmail => '请输入有效的邮箱';

  @override
  String get password => '密码';

  @override
  String get enterYourPassword => '输入你的密码';

  @override
  String get pleaseEnterYourPassword => '请输入你的密码';

  @override
  String get passwordMustBeAtLeast6Characters => '密码至少需要 6 个字符';

  @override
  String get confirmPassword => '确认密码';

  @override
  String get enterPasswordAgain => '再次输入密码';

  @override
  String get createAPassword => '创建一个密码';

  @override
  String get reEnterYourPassword => '重新输入你的密码';

  @override
  String get pleaseEnterAPassword => '请输入密码';

  @override
  String get passwordsDoNotMatch => '两次密码不一致';

  @override
  String get forgotPassword => '忘记密码？';

  @override
  String get successfullySignedIn => '登录成功';

  @override
  String get signInFailed => '登录失败。请检查你的邮箱和密码。';

  @override
  String error(String error) {
    return '错误：$error';
  }

  @override
  String get accountCreatedSuccessfully => '账号创建成功！请查看邮箱完成验证。';

  @override
  String get registrationFailed => '注册失败，请重试。';

  @override
  String get pleaseEnterValidEmailAddress => '请输入有效的邮箱地址';

  @override
  String get passwordResetEmailSent => '密码重置邮件已发送！请查看你的收件箱。';

  @override
  String get failedToSendPasswordResetEmail => '密码重置邮件发送失败，请重试。';

  @override
  String get getStarted => '开始使用';

  @override
  String get byContinuingYouAcceptOur => '继续即表示你接受我们的 ';

  @override
  String get termsOfService => '服务条款';

  @override
  String get andAcknowledgeReceiptOfOur => ' 并确认已阅读我们的 ';

  @override
  String get customizeYourExperience => '定制你的体验';

  @override
  String get privacyConsentDescription =>
      '我们使用跟踪技术，其中一些是应用正常运行所必需的，另一些用于生成汇总统计数据。经你同意后，我们和第三方合作伙伴还会使用跟踪技术来改善应用内体验，并为你提供个性化服务和定向广告。点按“全部接受并继续”即表示同意。';

  @override
  String get privacyConsentAlternative =>
      '或者，你可以点按“定制偏好”来自定义隐私设置，或随时前往“隐私设置”。如果你不希望我们使用非技术性跟踪技术，请点按“拒绝”。';

  @override
  String get forMoreInformationAboutHowWeProcess =>
      '有关我们如何通过跟踪技术处理你的个人数据的更多信息，请查看我们的 ';

  @override
  String get acceptAllAndContinue => '全部接受并继续';

  @override
  String get refuse => '拒绝';

  @override
  String get customizePreferences => '定制偏好';

  @override
  String get processingSubscription => '正在处理订阅...';

  @override
  String get userNotAuthenticated => '用户未认证';

  @override
  String errorLoadingChatHistory(String error) {
    return '加载聊天记录出错：$error';
  }

  @override
  String get notSignedIn => '未登录';

  @override
  String get user => '用户';

  @override
  String get userId => '用户 ID';

  @override
  String get signOut => '退出登录';

  @override
  String get selectGenre => '选择类型';

  @override
  String get selectMood => '选择心情';

  @override
  String get moodHappy => '开心';

  @override
  String get moodSad => '悲伤';

  @override
  String get moodEnergetic => '活力';

  @override
  String get moodRomantic => '浪漫';

  @override
  String get moodChill => '放松';

  @override
  String get moodMelancholic => '忧郁';

  @override
  String get moodUplifting => '振奋';

  @override
  String get moodDark => '暗黑';

  @override
  String get moodPeaceful => '平静';

  @override
  String get moodIntense => '紧张';

  @override
  String get moodDreamy => '梦幻';

  @override
  String get moodNostalgic => '怀旧';

  @override
  String get tabHome => '首页';

  @override
  String get tabSearch => '搜索';

  @override
  String get tabPlaylist => '片单';

  @override
  String get settingsStreamingQuality => '播放画质';

  @override
  String get settingsQualityStandard => '标准';

  @override
  String get settingsQualityHigh => '高清';

  @override
  String get settingsCarModeDefault => '默认开启车载模式';

  @override
  String get tabCreate => '创作';

  @override
  String get tabExplore => '发现';

  @override
  String get tabLibrary => '片库';

  @override
  String get pressAgainToExit => '再按一次返回退出';

  @override
  String get exploreRecentPublicTitle => '新剧上线';

  @override
  String get hotPlaylists => '热门片单';

  @override
  String get topArtists => '人气演员';

  @override
  String get newReleases => '新集上线';

  @override
  String explorePlaysCount(int count) {
    return '$count 次播放';
  }

  @override
  String get readyToStartHeadline => '全球精彩短剧，随时随地看';

  @override
  String readyToStartLegalText(String appName) {
    return '点按下一步，即表示你同意 $appName 的使用条款和隐私政策。';
  }

  @override
  String get communityCollections => '社区精选集';

  @override
  String get communityCollectionsDesc => '由我们的社区创作';

  @override
  String get trending => '热门趋势';

  @override
  String get popularThisWeek => '本周热门';

  @override
  String get paywallUnlockLine1 => '解锁';

  @override
  String get paywallUnlockLine2 => 'VIP特权';

  @override
  String paywallHeadline(String appName) {
    return '使用 $appName 无限制观看';
  }

  @override
  String get paywallSocialProof => '超过 80% 的观众选择此套餐';

  @override
  String get paywallContinue => '继续';

  @override
  String paywallPerWeek(String price) {
    return '$price / 周';
  }

  @override
  String get paywallPerWeekLabel => '每周';

  @override
  String get paywallFeatureCreateMusic => '剧集无限看';

  @override
  String get paywallFeatureIdeasToSongs => '无广告观看';

  @override
  String get paywallFeatureYourLyrics => 'VIP专属剧集';

  @override
  String get paywallFeatureNoAds => '高清播放';

  @override
  String get paywallWhatAreSongs => '帮助？';

  @override
  String get paywallHelpTitle => 'VIP 包含什么';

  @override
  String get paywallHelpFeature1 => '观看每一集，无需金币';

  @override
  String get paywallHelpFeature2 => 'VIP 专属剧集和首播';

  @override
  String get paywallHelpFeature3 => '无广告、高清播放';

  @override
  String get paywallHelpFeature4 => '无广告高清播放';

  @override
  String get paywallHelpGotIt => '知道了';

  @override
  String get paywallPlanYearly => '年付';

  @override
  String get paywallPlanMonthly => '月付';

  @override
  String get paywallPlanWeekly => '周付';

  @override
  String paywallBillingYear(String price) {
    return '$price/年';
  }

  @override
  String paywallBillingJustYear(String price) {
    return '仅 $price/年';
  }

  @override
  String paywallBillingJustMonth(String price) {
    return '仅 $price/月';
  }

  @override
  String paywallBillingWeek(String price) {
    return '$price/周';
  }

  @override
  String paywallSavePercent(int percent) {
    return '省 $percent%';
  }

  @override
  String get paywallCancelAnytime => '随时取消，自动续费';

  @override
  String get paywallSubscribe => '订阅';

  @override
  String get paywallTerms => '使用条款';

  @override
  String get paywallPrivacy => '隐私政策';

  @override
  String get paywallRestore => '恢复购买';

  @override
  String get paywallGotIt => '好的';

  @override
  String get paywallNoPackages => '暂无可用订阅套餐。';

  @override
  String get paywallEmptyTitle => '暂无可购买的套餐';

  @override
  String get paywallEmptyBody => '目前没有可购买的套餐。';

  @override
  String get paywallPurchaseFailed => '购买未完成，请重试。';

  @override
  String get paywallRestoreSuccess => '购买已恢复。Pro 已生效。';

  @override
  String get paywallRestoreNone => '未找到可恢复的有效订阅。';

  @override
  String get paywallRestoreFailed => '恢复购买未完成，请重试。';

  @override
  String get paywallClose => '关闭';

  @override
  String get topUpBuy => '购买';

  @override
  String get paywallRetry => '重试';

  @override
  String get addCoverNameLabel => '预设名称';

  @override
  String get addCoverNameHint => '我的晨间新闻';

  @override
  String get addCoverUploadAudio => '粘贴流媒体链接';

  @override
  String get addCoverUploadImage => '上传标志';

  @override
  String get addCoverSave => '保存预设';

  @override
  String get addCoverTermsLink => '使用条款';

  @override
  String get cancel => '取消';

  @override
  String get tabMyVideos => '我的剧集';

  @override
  String get tabMyVoices => '我的预设';

  @override
  String get noGeneratedVideos => '你下载的剧集会显示在这里';

  @override
  String get createYourOwnVoice => '创建你的预设';

  @override
  String get noSavedVoices => '你保存的预设会显示在这里';

  @override
  String get settingsFaqDialogTitle => '常见问题';

  @override
  String get playerTutorialRow => '播放器教程';

  @override
  String get playerTutorialReplayHint => '下次打开播放器时将播放手势教程。';

  @override
  String get settingsFaqQ1 => '免费版包含什么？';

  @override
  String get settingsFaqA1 =>
      '免费版可浏览短剧、收藏喜欢的剧集并以标准画质观看。升级 Pro 可享受无广告观看和 VIP 专属剧集。';

  @override
  String get settingsFaqQ2 => 'Pro 包含什么？';

  @override
  String get settingsFaqA2 => 'Pro 解锁无广告观看、VIP 专属剧集、高清播放和无限片单空间。';

  @override
  String get settingsFaqQ3 => '可以下载剧集离线观看吗？';

  @override
  String get settingsFaqA3 => '不可以。剧集为在线播放，无法下载。';

  @override
  String get settingsFaqQ4 => '可以在任何地方看剧吗？';

  @override
  String get settingsFaqA4 => '可以。按类型和语言浏览短剧，收藏喜欢的剧集，随时回来继续看。';

  @override
  String get settingsFaqQ5 => '提供什么音频质量？';

  @override
  String get settingsFaqA5 => '免费用户为标准播放画质。Pro 为支持的剧集提供高清播放。';

  @override
  String get settingsFaqQ6 => '可以随时取消吗？';

  @override
  String get settingsFaqA6 => '可以。你可以随时取消订阅。在当前计费周期结束前，你仍可继续使用 Pro。';

  @override
  String get settingsFaqQ7 => '提供退款吗？';

  @override
  String get settingsFaqA7 =>
      '如果遇到问题，请联系我们，我们会提供帮助。退款资格可能因使用情况和计费方式而异；我们会逐一审核申请。';

  @override
  String get settingsFaqQ8 => '以后可以更换套餐吗？';

  @override
  String get settingsFaqA8 => '可以。你可以随时升级或降级。变更会立即生效，或在下个计费周期生效，视套餐变更类型而定。';

  @override
  String get settingsFaqQ9 => 'VIP 如何运作？';

  @override
  String get settingsFaqA9 =>
      '订阅有效期内，VIP 解锁所有 VIP 专属剧集。新剧集会出现在你的片库中，你可以从上次停下的地方继续看。';

  @override
  String get settingsFaqQ10 => '片单和预设如何运作？';

  @override
  String get settingsFaqA10 => '把剧集保存到你的片单，收藏近在咫尺，观看历史跨会话同步，随时从停下的地方继续。';

  @override
  String get settingsFaqQ11 => '哪些内容仅限 Pro？';

  @override
  String get settingsFaqA11 => '部分 VIP 专属剧集、无广告观看和高清播放需要 Pro。免费用户仍可浏览大多数短剧和剧集。';

  @override
  String get proBudgetHelpTitle => 'Pro 如何运作';

  @override
  String get proBudgetHelpBullet1 => 'Pro 移除剧集播放中的广告，并解锁高级短剧功能。';

  @override
  String get proBudgetHelpBullet2 => '你的片单、收藏和观看历史会在应用内保持同步。';

  @override
  String get proBudgetHelpBullet3 => '剧集为在线播放，不提供离线观看。';

  @override
  String get proBudgetHelpBullet4 => '随时点按 Pro 徽章查看套餐或恢复订阅。';

  @override
  String get proBudgetHelpGotIt => '知道了';

  @override
  String get headerHelpChip => '帮助？';

  @override
  String get splashTagline => '微短剧';

  @override
  String get splashInitErrorTitle => '初始化错误';

  @override
  String get splashInitErrorMessage => '应用初始化失败。请检查你的权限后重试。';

  @override
  String get searchVoicesHint => '搜索预设…';

  @override
  String get yourVoices => '你的预设';

  @override
  String get noVoicesYet => '暂无预设';

  @override
  String get categoryOther => '其他';

  @override
  String get signInToAddCoverVoice => '请登录以保存预设';

  @override
  String get noVideoCreditsRemaining => '下载额度已用完。升级 Pro 继续。';

  @override
  String get notAuthenticated => '未认证';

  @override
  String get noPreviewForVoice => '此预设暂无预览';

  @override
  String get genderMale => '男';

  @override
  String get genderFemale => '女';

  @override
  String get videoStatusCompleted => '已完成';

  @override
  String get videoStatusGenerating => '下载中';

  @override
  String get videoStatusFailed => '失败';

  @override
  String get recordVoiceTitle => '命名预设';

  @override
  String get recordVoiceRerecord => '重新录制';

  @override
  String get recordVoiceUseThis => '使用这个';

  @override
  String get recordVoiceMicRequired => '需要麦克风权限';

  @override
  String get recordVoiceMicSettingsHint => '请在设备设置中\n开启麦克风权限。';

  @override
  String get recordVoiceOpenSettings => '打开设置';

  @override
  String get recordVoiceRecording => '录制中...';

  @override
  String get recordVoiceComplete => '录制完成';

  @override
  String get recordVoiceTapToStart => '点按为预设命名';

  @override
  String get recordVoicePlaying => '播放中...';

  @override
  String get recordVoiceTapPreview => '点按预览';

  @override
  String get recordVoiceTip1 => '命名时请清晰发音';

  @override
  String get recordVoiceTip2 => '保持简短好记';

  @override
  String get recordVoiceTip3 => '在安静的环境中使用';

  @override
  String get uploadFile => '上传文件';

  @override
  String get recordVoiceButton => '录制名称';

  @override
  String get coverVoiceAdded => '预设已保存';

  @override
  String audioFileMaxSize(int size) {
    return '音频文件必须小于 ${size}MB';
  }

  @override
  String imageFileMaxSize(int size) {
    return '图片文件必须小于 ${size}MB';
  }

  @override
  String get addYourOwnVoice => '添加你的\n专属预设';

  @override
  String maxFileSizeHint(int size) {
    return '最大 ${size}MB';
  }

  @override
  String get manageSubscriptions => '管理订阅';

  @override
  String get settingsPurchasesRestoredSuccess => '购买恢复成功';

  @override
  String settingsRestorePurchasesError(String error) {
    return '恢复购买出错：$error';
  }

  @override
  String get couldNotOpenSubscriptionPage => '无法打开订阅页面。请前往你设备的应用商店设置。';

  @override
  String get couldNotOpenLink => '无法打开链接';

  @override
  String get topUpSheetTitle => '充值';

  @override
  String topUpBalanceHint(int count) {
    return '余额：$count 金币';
  }

  @override
  String topUpPerCredit(String price) {
    return '$price / 点';
  }

  @override
  String get topUpTierSmall => '小';

  @override
  String get topUpTierMedium => '中';

  @override
  String get topUpTierLarge => '大';

  @override
  String get topUpRecommended => '推荐';

  @override
  String get topUpBestValue => '最超值';

  @override
  String get topUpCreditsLabel => '点数';

  @override
  String topUpExtraCredits(int count) {
    return '$count 点数';
  }

  @override
  String get topUpSelectPack => '选择一个礼包';

  @override
  String get topUpNoPacksInSize => '此规格暂无礼包';

  @override
  String get topUpProductsNotConfigured =>
      '充值产品尚未配置。请在 Remote Config 中添加 topup_product_ids。';

  @override
  String get topUpProductsLoadFailed =>
      '无法加载充值产品。请检查 RevenueCat 和商店 ID 与 Remote Config 是否一致。';

  @override
  String get topUpPurchaseSetupFailed => '购买设置失败，请重试。';

  @override
  String topUpPurchaseSuccess(int count) {
    return '充值成功！你现在有 $count 点数。';
  }

  @override
  String topUpPurchaseFailed(String error) {
    return '购买失败：$error';
  }

  @override
  String get topUpSignInRequired => '请登录后购买充值。';

  @override
  String proBudgetLongPressToast(int dailyLeft, int topUpLeft) {
    String _temp0 = intl.Intl.pluralLogic(
      dailyLeft,
      locale: localeName,
      other: '$dailyLeft 集免费剧集',
    );
    String _temp1 = intl.Intl.pluralLogic(
      topUpLeft,
      locale: localeName,
      other: '$topUpLeft 集加赠剧集',
    );
    return '今天你还剩 $_temp0，另有 $_temp1 随时可看。';
  }

  @override
  String get forceUpdateTitle => '需要更新';

  @override
  String get forceUpdateMessage => '应用有新版本可用。请更新后继续使用。';

  @override
  String get optionalUpdateTitle => '有可用更新';

  @override
  String get optionalUpdateMessage => '新版本带来了改进和问题修复。要现在更新吗？';

  @override
  String get updateNow => '立即更新';

  @override
  String get maybeLater => '以后再说';

  @override
  String subtitleOnlySaved(String languageName) {
    return '$languageName 已保存为字幕和配音语言。界面语言不变。';
  }

  @override
  String get languageSheetHint => '应用界面提供英文和中文。其他语言将保存为字幕和配音语言。';

  @override
  String get gettingStartedHeadline => '短剧，\n随心畅看';

  @override
  String get loginWelcomeBack => '欢迎回来';

  @override
  String get loginCreateAccount => '创建你的账号';

  @override
  String get loginNameLabel => '姓名';

  @override
  String get loginNameHint => '你的姓名';

  @override
  String get loginEnterEmailPassword => '请输入邮箱和密码。';

  @override
  String get loginForgotEmailFirst => '请先输入邮箱，再点按“忘记密码”。';

  @override
  String get loginHaveAccount => '已有账号？登录';

  @override
  String get loginNoAccount => '还没有账号？创建一个';

  @override
  String get loginOrDivider => '或';

  @override
  String get loginContinueAsGuest => '以访客身份继续';

  @override
  String get loginGuestNote => '访客进度保存在本设备上 — 稍后绑定账号即可保留。';

  @override
  String get loginAgreePrefix => '我同意';

  @override
  String get loginAgreeMiddle => '和';

  @override
  String get loginAgreeSuffix => '，并确认我已年满 13 岁。';

  @override
  String get loginSignInFailedGeneric => '登录失败，请重试。';

  @override
  String get loginCreateAccountFailed => '无法创建账号，请重试。';

  @override
  String get splashOnboardingResetToast => '新手引导已重置！重启应用即可再次看到。';

  @override
  String get offLabel => '关';

  @override
  String get onLabel => '开';

  @override
  String get settingsAbout => '关于';

  @override
  String settingsAboutVersion(String build, String version) {
    return '版本 $version（构建 $build）\n\n短剧，随时随地。';
  }

  @override
  String get settingsAppLock => '应用锁';

  @override
  String get settingsAppLockOn => '应用锁已开启';

  @override
  String get settingsAppLockSetup => '设置应用锁';

  @override
  String get settingsAppLockSetupSubtitle => '创建 PIN 码以锁定应用';

  @override
  String get settingsAppLockTurnOff => '关闭应用锁';

  @override
  String get settingsAppLockTurnOn => '开启应用锁';

  @override
  String get settingsAutoplayNextEpisode => '自动播放下一集';

  @override
  String get settingsAutoplaySaveFailed => '无法保存自动播放设置';

  @override
  String get settingsCacheClearFailed => '无法清除缓存';

  @override
  String get settingsCacheCleared => '缓存已清除';

  @override
  String settingsCacheClearedFiles(int count) {
    return '缓存已清除（$count 个文件）';
  }

  @override
  String get settingsClearCache => '清除缓存';

  @override
  String get settingsContactSupportFailed => '无法打开邮件。请联系 support@domain.com';

  @override
  String get settingsContentProtection => '内容保护';

  @override
  String get settingsHapticFeedback => '触觉反馈';

  @override
  String get settingsKeepScreenOn => '观看时保持屏幕常亮';

  @override
  String get settingsPinChange => '修改 PIN 码';

  @override
  String get settingsPinConfirmSubtitle => '请再次输入相同的 PIN 码。';

  @override
  String get settingsPinConfirmTitle => '确认 PIN 码';

  @override
  String get settingsPinCreateSubtitle =>
      '设置一个 4–6 位 PIN 码。如果设备支持，也可以使用生物识别解锁。';

  @override
  String get settingsPinCreateTitle => '创建应用锁 PIN 码';

  @override
  String get settingsPinEnterCurrent => '输入当前 PIN 码';

  @override
  String get settingsPinEnterError => '请输入 4–6 位数字';

  @override
  String get settingsPinEnterToRemove => '输入 PIN 码以删除它';

  @override
  String get settingsPinEnterToTurnOff => '输入 PIN 码以关闭应用锁';

  @override
  String get settingsPinHint => '4–6 位数字';

  @override
  String get settingsPinIncorrect => 'PIN 码不正确';

  @override
  String get settingsPinMismatch => '两次输入的 PIN 码不一致';

  @override
  String get settingsPinRemove => '删除 PIN 码';

  @override
  String get settingsPinSaveFailed => '无法在此设备上保存 PIN 码';

  @override
  String get settingsProtectionLockedNotice => '为保护内容，已禁止截图和录屏。';

  @override
  String get settingsProtectionOffDesc => '允许截图和录屏';

  @override
  String get settingsProtectionPlayerOnly => '仅播放器';

  @override
  String get settingsProtectionPlayerOnlyDesc => '在视频播放器中禁止截图/录屏';

  @override
  String get settingsProtectionWholeApp => '整个应用';

  @override
  String get settingsProtectionWholeAppDesc => '在整个应用中禁止截图/录屏';

  @override
  String get arenaNotOpenMessage => '竞技场目前未开放。';

  @override
  String get backLabel => '返回';

  @override
  String get arenaTitle => '竞技场';

  @override
  String get arenaTabOverall => '总榜';

  @override
  String get arenaTabByCharacter => '按角色';

  @override
  String arenaPointsValue(int points) {
    return '$points 分';
  }

  @override
  String arenaLevelValue(int level) {
    return '$level 级';
  }

  @override
  String arenaBondValue(int bond) {
    return '羁绊 $bond';
  }

  @override
  String get arenaRankedByPointsWeek => '按本周获得的积分排名';

  @override
  String get arenaRankedByLevelBond => '按等级排名，其次按羁绊';

  @override
  String get arenaMyRank => '我的排名';

  @override
  String get arenaStatRank => '排名';

  @override
  String get arenaStatLevel => '等级';

  @override
  String get arenaStatBond => '羁绊';

  @override
  String arenaWatchGainToast(int gain, int views) {
    return '+$gain 战力 · 本次访问观看 $views 次';
  }

  @override
  String get arenaLiveLabel => '直播';

  @override
  String get gameCountingReward => '正在计算你的奖励…';

  @override
  String gameRewardNotCredited(int score, int ppc, int coins) {
    return '$score 分 ÷ $ppc = $coins 枚金币（未入账）';
  }

  @override
  String get gameRewardCreditingUnavailable => '目前无法发放奖励。你的分数已保存在本设备上。';

  @override
  String gameRewardLimitUsedUp(
      int score, int ppc, int coins, int earned, int cap) {
    return '$score 分 ÷ $ppc = $coins 枚金币，但今日上限已用完（$earned/$cap）。';
  }

  @override
  String get gameRewardKeepPlaying => '你可以继续玩，乐趣不停。限额明天重置。';

  @override
  String gameRewardMaths(int score, int ppc, int raw) {
    return '$score 分 ÷ $ppc = $raw 枚金币';
  }

  @override
  String gameRewardMathsLimited(int score, int ppc, int raw, int credited) {
    return '$score 分 ÷ $ppc = $raw 枚金币（已达上限，入账 $credited 枚）';
  }

  @override
  String gameRewardEarned(int coins, int remaining, int cap) {
    return '获得：+$coins 枚金币。今日剩余：$remaining/$cap。';
  }

  @override
  String snakeCoinRateLine(int points, int cap) {
    return '每 $points 分兑换 1 枚金币 · 每日上限 $cap 枚金币';
  }

  @override
  String snakeScoreLine(int score) {
    return '得分 $score';
  }

  @override
  String get match3HowToPlay =>
      '点两个方块交换 · 4 连 = 火箭 · 角落 = 炸弹 · 5 连 = 爆竹 · 交换特殊方块触发';

  @override
  String get thiefOneMin => '1 分钟';

  @override
  String thiefMinutes(int count) {
    return '$count 分钟';
  }

  @override
  String get thiefComingTitle => '金币大盗要来了';

  @override
  String thiefArrivesIn(String mins) {
    return '他将在 $mins 后到达。请留在应用内。';
  }

  @override
  String get thiefLearningVisitFree => '学习访问：这次不会拿走任何东西。';

  @override
  String thiefWatchEpisodesKeepCoins(int needed) {
    return '观看 $needed 集来保住你的金币。';
  }

  @override
  String get thiefHereTitle => '金币大盗来了';

  @override
  String get thiefWatchOneProtect => '今天观看 1 集来保护你的金币箱。';

  @override
  String thiefWatchManyProtect(int needed) {
    return '今天观看 $needed 集来保护你的金币箱。';
  }

  @override
  String thiefProgressToday(int progress, int needed, int remaining) {
    return '今日已完成 $progress/$needed。还差 $remaining。';
  }

  @override
  String thiefStrikesAt(String time, String left) {
    return '他将在 $time 出手（还剩 $left）。';
  }

  @override
  String get thiefProtectedTitle => '金币箱已保住';

  @override
  String thiefBeatThief(int amount) {
    return '你击败了大盗：+$amount 枚金币。';
  }

  @override
  String get thiefBackTomorrow => '他明晚还会回来。';

  @override
  String get thiefGotAwayTitle => '大盗逃走了';

  @override
  String thiefTookCoins(int amount) {
    return '他拿走了 $amount 枚金币。';
  }

  @override
  String thiefWinTomorrowRefund(String day, int amount) {
    return '明天（$day）获胜即可拿回 $amount。';
  }

  @override
  String get thiefFoundNothingTitle => '大盗一无所获';

  @override
  String get thiefLearningVisitFreePast => '学习访问：没有拿走任何东西。';

  @override
  String get thiefNothingToTake => '今天没有可拿的东西。';

  @override
  String thiefWinMiss(int reward, int percent) {
    return '获胜：+$reward 枚金币。错过：他拿走 $percent%。';
  }

  @override
  String thiefWinMissCapped(int reward, int percent, int cap) {
    return '获胜：+$reward 枚金币。错过：他拿走 $percent%（最多 $cap）。';
  }

  @override
  String get thiefCoinLog => '金币记录';

  @override
  String get thiefLogTitle => '金币大盗记录';

  @override
  String get thiefNothingYet => '暂无记录。';

  @override
  String thiefBannerArrives(String mins) {
    return '金币大盗将在 $mins 后到达。请留在应用内。';
  }

  @override
  String thiefBannerActive(int progress, int needed, String time, String left) {
    return '金币大盗：今日已完成 $progress/$needed。将在 $time 出手（$left）。';
  }

  @override
  String watchpartyRoomCodeCopied(String code) {
    return '房间代码 $code 已复制';
  }

  @override
  String get watchpartyInviteCompanion => '邀请一位伙伴';

  @override
  String get watchpartyLobbyReady => '大厅已在此设备上准备就绪。实时同步需要派对服务器，因此朋友暂时还无法加入。';

  @override
  String get watchpartyTitle => '观影派对';

  @override
  String get watchpartyVideoPlaysHere => '视频在此播放 — 上面不会叠加任何内容';

  @override
  String get watchpartyVideoArea => '视频区域（开阔天空）';

  @override
  String get watchpartyYou => '你';

  @override
  String get watchpartyEmptySeat => '空位';

  @override
  String get watchpartyPartyStarted => '派对已开始';

  @override
  String get watchpartyStartTogether => '开始一起观看';

  @override
  String watchpartyLocalLobbyNote(int taken) {
    return '本地大厅：房间代码和座位保存在此设备上。实时同步需要派对服务器，因此朋友暂时无法用手机加入。已占用 $taken/4 个座位。';
  }

  @override
  String get tabDiscover => '发现';

  @override
  String get tabShorts => '短剧';

  @override
  String get tabRewards => '奖励';

  @override
  String get tabMyList => '我的列表';

  @override
  String get tabProfile => '我的';

  @override
  String get tabGames => '游戏';

  @override
  String get discoverSearchDramas => '搜索短剧';

  @override
  String get discoverNothingHereYet => '这里还没有内容';

  @override
  String get discoverGenreAll => '全部';

  @override
  String get discoverSortCatalogue => '目录';

  @override
  String get discoverSortMostWatched => '观看最多';

  @override
  String get discoverSortNewest => '最新';

  @override
  String get discoverSortShortest => '集数最少';

  @override
  String get discoverNothingInGenre => '该类型暂无内容';

  @override
  String discoverBecauseYouWatched(String title) {
    return '因为你看过 $title';
  }

  @override
  String get discoverArenaRank => '竞技场 · 查看你的排名';

  @override
  String get discoverPlayNow => '立即播放';

  @override
  String discoverContinueLabel(String title, int episode) {
    return '继续：$title · 第$episode集';
  }

  @override
  String get discoverNothingToPlay => '暂无可播放内容，去发现页挑一部剧吧。';

  @override
  String get discoverEpisodesLoadFailed => '剧集加载失败，请检查网络连接。';

  @override
  String get discoverContinueWatching => '继续观看';

  @override
  String discoverMinutesLeft(int count) {
    return '还剩 $count 分钟';
  }

  @override
  String discoverSecondsLeft(int count) {
    return '还剩 $count 秒';
  }

  @override
  String get discoverPickedForYou => '为你精选';

  @override
  String get discoverFilterPopular => '热门';

  @override
  String get discoverFilterNew => '最新';

  @override
  String get discoverFilterRanking => '排行榜';

  @override
  String get discoverFilterCategories => '分类';

  @override
  String get detailLoadFailed => '该剧加载失败';

  @override
  String get detailCompanionMessage => '在下面选一集，我陪你一起看。';

  @override
  String detailContinueEpisode(int episode) {
    return '继续  ·  第$episode集';
  }

  @override
  String detailPlayEpisodes(int count) {
    return '播放  ·  共$count集';
  }

  @override
  String get detailMyListUpdateFailed => '我的列表更新失败';

  @override
  String get detailAddedToMyList => '已加入我的列表';

  @override
  String get detailRemovedFromMyList => '已从我的列表移除';

  @override
  String get detailLike => '点赞';

  @override
  String get detailFollow => '关注';

  @override
  String get detailFollowing => '已关注';

  @override
  String get detailFollowUpdateFailed => '关注状态更新失败';

  @override
  String get detailFollowingSeries => '已关注这部剧';

  @override
  String get detailUnfollowed => '已取消关注';

  @override
  String get detailLikeUpdateFailed => '点赞状态更新失败';

  @override
  String get detailShareFailed => '无法打开分享';

  @override
  String detailShareText(String title) {
    return '在 HERO DRAMA 观看\"$title\"';
  }

  @override
  String get detailShowLess => '收起';

  @override
  String get detailShowMore => '展开';

  @override
  String get detailEpisodes => '剧集';

  @override
  String detailSeasonsEpisodes(int seasons, int episodes) {
    return '$seasons 季 · $episodes 集';
  }

  @override
  String detailEpisodesCount(int count) {
    return '$count 集';
  }

  @override
  String get detailMoreLikeThis => '相似推荐';

  @override
  String get detailCast => '演员';

  @override
  String get searchBrowseGenres => '浏览分类';

  @override
  String get searchTryTitle => '试试这些剧名';

  @override
  String get searchHint => '搜索短剧…';

  @override
  String get searchSurpriseMe => '随机推荐';

  @override
  String get searchRecent => '最近搜索';

  @override
  String get searchClear => '清除';

  @override
  String get searchFindNextBinge => '找到下一部要追的剧';

  @override
  String searchNoResults(String query) {
    return '没有找到「$query」';
  }

  @override
  String get shortsUnavailable => '短片暂时不可用';

  @override
  String get shortsTrialBody => '试看模式：短片流尚未加载。此版本仅包含试播集——四部剧、十集本地剧集。';

  @override
  String get shortsVipEpisode => 'VIP 剧集';

  @override
  String get shortsLockedEpisode => '已锁定剧集';

  @override
  String shortsEpisodeSeries(int episode, String title) {
    return '第$episode集 · $title';
  }

  @override
  String shortsUnlockFor(int coins) {
    return '花 $coins 金币解锁';
  }

  @override
  String get shortsWatchFullEpisode => '观看完整剧集';

  @override
  String shortsEpisodeNumber(int episode) {
    return '第$episode集';
  }

  @override
  String shortsCaptionEpisode(String caption, int episode) {
    return '$caption · 第$episode集';
  }

  @override
  String dailyQuestFinish(String genre, int progress) {
    return '本周在\"$genre\"类型中看完 3 部剧  ($progress/3)';
  }

  @override
  String get dailyQuestXpBonus => '  +60 经验';

  @override
  String dailyPeakHour(int start, int end) {
    return '今日高峰时段：$start:00 至 $end:00，观看积分翻倍';
  }

  @override
  String get myListRecentlyWatched => '最近观看';

  @override
  String get myListCollection => '我的收藏';

  @override
  String get myListNothingWatched => '还没有观看记录';

  @override
  String get myListBrowseDramas => '浏览剧集';

  @override
  String get myListStartDramaHint => '开始看一部剧，它会出现在这里';

  @override
  String get myListCollectionEmpty => '你的收藏是空的';

  @override
  String get myListSaveHint => '在任意剧集上点\"我的列表\"即可保存';

  @override
  String get categoryNoDramas => '这里还没有剧';

  @override
  String chestCoins(int coins) {
    return '+$coins 金币';
  }

  @override
  String chestWatchEpisodes(int count) {
    return '观看 $count 集';
  }

  @override
  String get coinYourCoins => '你的金币';

  @override
  String get checkinTitle => '每日签到';

  @override
  String checkinBonusCoins(int coins) {
    return '+$coins 奖励金币';
  }

  @override
  String checkinDay(int day) {
    return '第 $day 天';
  }

  @override
  String episodeCoinsToUnlock(String duration, int coins) {
    return '$duration · $coins 金币解锁';
  }

  @override
  String get featuredWatchNow => '立即观看';

  @override
  String seriesViewsCount(String label) {
    return '$label 次观看';
  }

  @override
  String posterEpisodeCount(int count) {
    return '$count 集';
  }

  @override
  String get promoAdLabel => '广告';

  @override
  String get rewardTaskDone => '已完成';

  @override
  String get premiumMember => '高级会员';

  @override
  String get premiumUnlockFull => '解锁完整观剧体验';

  @override
  String premiumPerYear(String price) {
    return '$price/年';
  }

  @override
  String get feedbackRatingSaveFailed => '评分保存失败，请登录后重试。';

  @override
  String get feedbackRateThisSeries => '给这部剧评分';

  @override
  String feedbackRatingSummary(String rating, int count) {
    return '评分 $rating（$count）';
  }

  @override
  String get feedbackComments => '评论';

  @override
  String get feedbackCommentsLoadFailed => '评论加载失败';

  @override
  String get feedbackCommentPostFailed => '评论发送失败，请登录后重试。';

  @override
  String get feedbackNoComments => '还没有评论，来抢沙发。';

  @override
  String get feedbackViewer => '观众';

  @override
  String get feedbackWriteComment => '写评论';

  @override
  String get sponsorSponsoredBy => '赞助商';

  @override
  String get streakDay => '天';

  @override
  String get streakDays => '天';

  @override
  String get streakLevel => '等级';

  @override
  String streakXpProgress(int xp, int next) {
    return '$xp / $next 经验';
  }

  @override
  String streakXpToLevel(int remaining, int level) {
    return '还差 $remaining 经验升到 $level 级';
  }

  @override
  String get streakLevelUpReady => '可以升级了！';

  @override
  String badgesLevel(int level) {
    return '$level 级';
  }

  @override
  String badgesStats(int episodes, int series, int minutes) {
    return '$episodes 集 · $series 部剧 · $minutes 分钟';
  }

  @override
  String badgesMoreToLevel(int count, int level) {
    return '再看 $count 集即可升到 $level 级';
  }

  @override
  String badgesLocked(String title) {
    return '$title · 未解锁';
  }

  @override
  String get badgeFirstEpisode => '第一集';

  @override
  String get badgeBingeWatcher => '追剧达人（10 集）';

  @override
  String get badgeMarathoner => '马拉松观众（50 集）';

  @override
  String get badgeCollector => '收藏家（列表中 5 部）';

  @override
  String get badgeExplorer => '探索者（5 部剧）';

  @override
  String get achievementWarmUp => '热身：已观看 10 分钟';

  @override
  String get achievementHooked => '上瘾：已观看 1 小时';

  @override
  String get achievementNightOwl => '夜猫子：已观看 5 小时';

  @override
  String get achievementDramaKing => '剧王：已观看 24 小时';

  @override
  String get wheelNoSpins => '当前没有可用抽奖次数';

  @override
  String get wheelSpinning => '抽奖中…';

  @override
  String wheelSpinFree(int count) {
    return '抽奖（免费 $count 次）';
  }

  @override
  String wheelSpinCoins(int cost) {
    return '抽奖（$cost 金币）';
  }

  @override
  String wheelFreeSpinsDaily(int count) {
    return '每天 $count 次免费抽奖';
  }

  @override
  String bubbleSemanticsLabel(String title) {
    return '气泡 $title';
  }

  @override
  String bubbleWatchTitle(String title) {
    return '观看 $title ›';
  }

  @override
  String coinBubbleFinishToCollect(int coins) {
    return '看完本集即可领取 $coins 金币';
  }

  @override
  String coinBubblePill(int coins) {
    return '$coins 金币 · 看完本集';
  }

  @override
  String coinBubbleSemantics(int coins) {
    return '$coins 金币气泡，看完本集即可领取';
  }

  @override
  String get coinBubbleUnavailable => '本集暂时不可用，请重试';

  @override
  String get danmakuYouPrefix => '你  ';

  @override
  String get goVip => '开通 VIP';

  @override
  String imageAdSkipIn(int seconds) {
    return '$seconds 秒后跳过';
  }

  @override
  String get musicOff => '音乐关';

  @override
  String get musicOn => '音乐开';

  @override
  String get optionsDescribeSubtitle => '描述你想做什么';

  @override
  String get optionsDescriptionHint => '输入你的描述……';

  @override
  String get optionsEnterDescription => '请输入描述';

  @override
  String get optionsSelectSubtitle => '选择你想应用的选项';

  @override
  String get playerActivate => '开通';

  @override
  String get playerActivateVipBanner => '开通 VIP 解锁全部剧集';

  @override
  String get playerAudioDubbing => '音频与配音';

  @override
  String get playerBackgroundAudio => '后台音频';

  @override
  String get playerBackgroundAudioSubtitle => '应用在后台时继续播放';

  @override
  String get playerBingeMode => '连播模式';

  @override
  String get playerBingeModeSubtitle => '立即播放下一集';

  @override
  String get playerCaptionBackground => '字幕背景';

  @override
  String get captionBgNone => '无';

  @override
  String get captionBgLight => '浅色';

  @override
  String get captionBgDark => '深色';

  @override
  String get playerCaptionSize => '字幕大小';

  @override
  String get playerCaptions => '字幕';

  @override
  String get playerConnectionBody => '请检查网络连接后重试。';

  @override
  String get playerContentHiddenRecording => '录屏期间内容已隐藏';

  @override
  String get playerCouldNotUnlock => '无法解锁本集';

  @override
  String get playerDub => '配音';

  @override
  String get playerEarnCoins => '赚金币';

  @override
  String get playerEarnMoreCoinsBody => '通过每日签到、任务和幸运转盘赚取更多金币，然后重试。';

  @override
  String get playerEndOfEpisode => '本集结束';

  @override
  String playerEpisodeNumber(int number) {
    return '第 $number 集';
  }

  @override
  String playerEpisodeTitleLabel(int number, String title) {
    return '第 $number 集 · $title';
  }

  @override
  String get playerEpisodeUnlocked => '本集已解锁';

  @override
  String get playerFreeCoinsAds => '免费：金币 + 广告';

  @override
  String playerGoToEpisode(int episode) {
    return '前往第 $episode 集';
  }

  @override
  String playerInsufficientCoinsBody(int balance, int cost, int shortfall) {
    return '你还需要 $shortfall 金币才能解锁本集（费用：$cost · 你的余额：$balance）。每日签到、任务和幸运转盘都能获得金币。';
  }

  @override
  String get playerLater => '稍后';

  @override
  String get playerLeaveAnyway => '仍然离开';

  @override
  String get playerLoadFailed => '无法加载本集';

  @override
  String playerMinutes(int minutes) {
    return '$minutes 分钟';
  }

  @override
  String get playerNext => '下一集';

  @override
  String get playerNoEpisodes => '暂无剧集';

  @override
  String get playerNoSubtitles => '本集尚未上传字幕。';

  @override
  String get playerNotEnoughCoinsTitle => '金币不足';

  @override
  String get playerNotNow => '暂不';

  @override
  String get playerOriginal => '原声';

  @override
  String get playerPerkBonusCoins => '奖励金币';

  @override
  String get playerPerkHdQuality => '更高画质';

  @override
  String get playerPerkNoAds => '无广告';

  @override
  String get playerPerkUnlockAll => '全部剧集已解锁';

  @override
  String get playerPipNotSupported => '此处不支持画中画';

  @override
  String get playerPlayNext => '播放下一集';

  @override
  String get playerPlaybackSettings => '播放设置';

  @override
  String get playerPurchaseInProgressBody =>
      '解锁仍在处理中。现在离开可能会丢失结果 — 请稍等片刻，或仍然离开。';

  @override
  String get playerPurchaseInProgressTitle => '购买处理中';

  @override
  String get playerQuality => '画质';

  @override
  String get playerReplay => '重播';

  @override
  String get playerRestart => '重新开始';

  @override
  String playerResumeFrom(String time) {
    return '从 $time 继续播放';
  }

  @override
  String get playerScreenLockedHint => '屏幕已锁定 — 长按锁定图标解锁';

  @override
  String get playerScreenshotsDisabled => '受保护内容禁止截图';

  @override
  String get playerSeeVip => '查看 VIP';

  @override
  String get playerSeriesFinished => '本剧已完结';

  @override
  String get playerSignInBody => '需要先登录才能播放本集。';

  @override
  String get playerSignInToWatch => '登录后观看';

  @override
  String get playerSkipIntro => '跳过片头';

  @override
  String get playerSleepEndLabel => '睡眠：本集结束';

  @override
  String playerSleepRemaining(String time) {
    return '睡眠：$time';
  }

  @override
  String get playerSleepTimer => '睡眠定时';

  @override
  String get playerSleepTimerEndToast => '睡眠定时：本集结束时停止';

  @override
  String get playerSleepTimerPaused => '睡眠定时：播放已暂停';

  @override
  String get playerSpeed => '速度';

  @override
  String playerSpendCoinsBody(int coins) {
    return '花费 $coins 金币解锁本集，或开通 VIP 无限观看。';
  }

  @override
  String get playerStay => '留下';

  @override
  String get playerSubtitlesRail => '字幕';

  @override
  String playerTotalEpisodes(int total) {
    return '共 $total 集';
  }

  @override
  String playerUnlockForCoins(int coins) {
    return '$coins 金币解锁';
  }

  @override
  String playerUnlockInOrderBody(
      int coins, int current, int previous, int previousAgain) {
    return '第 $current 集需在第 $previous 集之后解锁。请先解锁第 $previousAgain 集（$coins 金币）。VIP 可一次解锁全部。';
  }

  @override
  String get playerUnlockInOrderTitle => '请按顺序解锁';

  @override
  String get playerUnlockThisEpisode => '解锁本集';

  @override
  String get playerUpNext => '接下来播放';

  @override
  String get playerVipSubscribeBody => '订阅 VIP 即可观看本集及全部剧集。';

  @override
  String get playerWatch => '观看';

  @override
  String get profileAccountLinked => '账号已关联';

  @override
  String get profileAccountPrivacy => '账号与隐私';

  @override
  String get profileAppleLinkFailed => 'Apple 登录已取消或失败';

  @override
  String get profileAppleOnlyIos => 'Apple 登录仅在 iOS 上可用';

  @override
  String get profileArenaCardOff => '主页竞技场卡片：关';

  @override
  String get profileArenaCardOn => '主页竞技场卡片：开';

  @override
  String get profileChangeWorld => '更换世界';

  @override
  String get profileCoins => '金币';

  @override
  String get profileCollection => '收藏';

  @override
  String get profileCompanionBannerOff => '伙伴横幅：关';

  @override
  String get profileCompanionBannerOn => '伙伴横幅：开';

  @override
  String profileCompanionName(String name) {
    return '伙伴：$name';
  }

  @override
  String get profileEditProfile => '编辑资料';

  @override
  String get profileExitWorldClassic => '退出世界（经典）';

  @override
  String get profileFreeMember => '免费会员';

  @override
  String get profileFreeTrial => '免费试用';

  @override
  String get profileGoogleLinkFailed => 'Google 登录已取消或失败';

  @override
  String get profileGuest => '游客';

  @override
  String get profileGuestAccount => '游客账号';

  @override
  String get profileLegal => '法律信息';

  @override
  String get profileLevelProgress => '等级与进度';

  @override
  String get profileLinkAccount => '关联账号';

  @override
  String get profileLogout => '退出登录';

  @override
  String get profileLogoutBody => '你需要重新登录才能继续。';

  @override
  String get profileLogoutTitle => '退出登录？';

  @override
  String get profileMember => '会员';

  @override
  String profileMyCoins(int coins) {
    return '我的金币（$coins）';
  }

  @override
  String get profilePurchaseHistory => '购买记录';

  @override
  String get profileRewardsCoins => '奖励与金币';

  @override
  String get profileScrapbook => '剪贴簿';

  @override
  String get profileSound => '声音';

  @override
  String get profileSubscription => '订阅';

  @override
  String get profileSubscriptionsManaged => '订阅在 App Store / Google Play 中管理';

  @override
  String get profileUpgradeSubtitle => '无限剧集、无广告、高清';

  @override
  String get profileVipMember => 'VIP 会员';

  @override
  String profileVipUntil(String date) {
    return 'VIP 有效期至 $date';
  }

  @override
  String get rewardsAdUnavailable => '广告暂不可用，请稍后再试';

  @override
  String get rewardsAlreadyClaimed => '已领取';

  @override
  String get rewardsAlreadyCompleted => '已完成';

  @override
  String get rewardsApply => '应用';

  @override
  String rewardsBonusCoins(int coins) {
    return '+$coins 奖励金币！';
  }

  @override
  String get rewardsChestNotReady => '宝箱尚未就绪';

  @override
  String rewardsClaimCoins(int coins) {
    return '领取 $coins 金币';
  }

  @override
  String rewardsCoinsEarned(int coins) {
    return '+$coins 金币！';
  }

  @override
  String get rewardsDailyBonusLimit => '今日奖励已达上限';

  @override
  String get rewardsEnterCode => '输入邀请码';

  @override
  String rewardsEventBanner(String multiplier, String name) {
    return '$name — 奖励 ×$multiplier！';
  }

  @override
  String get rewardsHaveFriendCode => '有好友的邀请码？';

  @override
  String get rewardsInvalidReferral => '邀请码无效';

  @override
  String get rewardsInviteFriends => '邀请好友';

  @override
  String get rewardsInviteFriendsSubtitle => '分享你的邀请码，双方都能获得金币';

  @override
  String get rewardsLuckyWheel => '幸运转盘';

  @override
  String get rewardsLuckyWheelSubtitle => '每日转动赢奖励金币';

  @override
  String rewardsMinWatchedToday(int minutes) {
    return '今日已观看 $minutes 分钟';
  }

  @override
  String get rewardsNoCoinsToClaim => '暂无金币可领取';

  @override
  String get rewardsNothingToClaim => '暂无可领取';

  @override
  String rewardsReferralBonus(int coins) {
    return '+$coins 邀请奖励金币！';
  }

  @override
  String get rewardsReferralCopied => '邀请码已复制';

  @override
  String get rewardsReferralWindowClosed => '使用邀请码的 24 小时窗口已关闭。';

  @override
  String rewardsReferralWindowOpen(String deadline) {
    return '邀请码可在注册后 24 小时内使用 — 截止 $deadline。';
  }

  @override
  String get rewardsSeriesRewards => '剧集奖励';

  @override
  String get rewardsSeriesRewardsSubtitle => '继续观看，赚取更多金币';

  @override
  String get rewardsStarterTasks => '新手任务';

  @override
  String get rewardsStarterTasksSubtitle => '完成一次即可获得奖励金币';

  @override
  String get rewardsStreakChestMessage => '保持连续签到，开启宝箱。';

  @override
  String get rewardsStreakRisk => '你的连续签到今天到期 — 在下方签到以保持！';

  @override
  String rewardsTodayProgress(int cap, int claimed) {
    return '今日 $claimed/$cap';
  }

  @override
  String get rewardsTreasureChests => '宝箱';

  @override
  String get rewardsTreasureChestsSubtitle => '观看剧集解锁宝箱';

  @override
  String rewardsWatchProgress(int block, int coins, int into) {
    return '$into/$block 分钟，再看即可获得下一次 +$coins 金币';
  }

  @override
  String get rewardsWatchTime => '观看时长奖励';

  @override
  String get rewardsWatchTimeSubtitle => '观看即可赚金币';

  @override
  String rewardsWheelCoins(int coins) {
    return '转盘赢得 +$coins 金币！';
  }

  @override
  String get rewardsYourReferralCode => '你的邀请码';

  @override
  String get tasteQuizChooseWorld => '选择这个世界';

  @override
  String get tasteQuizKeepWorld => '保留我当前的世界';

  @override
  String get worldClassic => '经典';

  @override
  String get worldCup26Badge => '世界杯 \'26';

  @override
  String get worldJustWatch => '纯粹观看';

  @override
  String get worldJustWatchShort => '纯粹观看。';

  @override
  String get worldPickerOrPick => '或选择一个伙伴世界';

  @override
  String get worldPureWatching => '纯粹的观看体验。纯粹观看。';

  @override
  String get coinHistoryTitle => '我的金币';

  @override
  String get coinBalanceLabel => '金币余额';

  @override
  String get coinHistoryLoadError => '无法加载您的金币记录。';

  @override
  String get coinHistoryEmpty => '暂无交易记录。\n观看并完成奖励即可赚取金币！';

  @override
  String get loadMore => '加载更多';

  @override
  String coinHistoryBalanceLine(String date, int balance) {
    return '$date • 余额：$balance';
  }

  @override
  String coinHistoryBalanceOnly(String balance) {
    return '• 余额：$balance';
  }

  @override
  String get deleteAccountDialogTitle => '删除账号？';

  @override
  String get deleteAccountWarningText =>
      '这将永久删除您的账号、金币、观看历史和订阅数据，此操作无法撤销。\n\n输入 DELETE 以确认。';

  @override
  String get deleteAccountTypeDelete => '输入 DELETE';

  @override
  String get deleteAccountPasswordLabel => '密码（邮箱账号）';

  @override
  String get deleteAccountConfirmButton => '删除账号';

  @override
  String get editProfileNameLengthError => '名称须为 1–60 个字符。';

  @override
  String get editProfileSaved => '资料已保存';

  @override
  String editProfileSaveError(String error) {
    return '无法保存：$error';
  }

  @override
  String get editProfileDisplayName => '显示名称';

  @override
  String get editProfileChooseAvatar => '选择头像';

  @override
  String get editProfileSignInProvider => '登录方式';

  @override
  String get save => '保存';

  @override
  String get appLockIncorrectPin => 'PIN 不正确，请重试';

  @override
  String get appLockLockedTitle => 'HERO DRAMA 已锁定';

  @override
  String get appLockEnterPin => '输入 PIN 以继续';

  @override
  String get appLockUseBiometrics => '使用生物识别';

  @override
  String get appLockForgotPin => '忘记 PIN？';

  @override
  String get appLockResetTitle => '重置应用锁？';

  @override
  String get appLockResetBody => '这将退出您的账号并移除应用锁。重新登录后，您可以在设置中设置新的 PIN。';

  @override
  String get appLockSignOutReset => '退出并重置锁';

  @override
  String get soundNotAvailable => '声音不可用';

  @override
  String get soundMusic => '音乐';

  @override
  String get soundMusicSubtitle => '浏览时播放，视频期间不播放';

  @override
  String get soundEffects => '音效';

  @override
  String get soundEffectsSubtitle => '点击、标签、装备和升级音效';

  @override
  String get soundNightSubtitle => '更大、更柔和的字幕，适合夜晚';

  @override
  String get soundCinemaSubtitle => '打开剧集时隐藏控件且无弹幕';

  @override
  String get soundDanmakuSubtitle => '少量预设表情和短语飘过视频。不可输入，无聊天';

  @override
  String get soundWeatherEvents => '天气事件';

  @override
  String get soundWeatherSubtitle => '雨、云等天气，伙伴会做出反应。不会覆盖视频';

  @override
  String get soundCalmMode => '平静模式';

  @override
  String get soundCalmSubtitle => '仅环境音，无动画';

  @override
  String get soundFrequency => '频率';

  @override
  String get soundFreqRare => '稀少';

  @override
  String get soundFreqNormal => '正常';

  @override
  String get soundFreqOften => '频繁';

  @override
  String soundPreviewKind(String name) {
    return '预览$name';
  }

  @override
  String get pleaseConfirmYourPassword => '请确认您的密码';

  @override
  String get emailAuthTermsAgreement => '创建账号即表示您同意我们的服务条款和隐私政策';

  @override
  String get emailAuthAccountCreated => '账号创建成功';

  @override
  String get legalHubSubtitle => '法律文件及应用相关信息。';

  @override
  String get legalPrivacySubtitle => '我们收集哪些数据以及如何使用';

  @override
  String get legalTermsSubtitle => '使用 HERO DRAMA 的规则';

  @override
  String get legalSubscriptionTitle => '订阅与购买';

  @override
  String get legalSubscriptionSubtitle => '计费、续订、取消和退款';

  @override
  String get legalLicensesTitle => '许可证与关于';

  @override
  String get legalLicensesSubtitle => '开源许可证和应用信息';

  @override
  String legalEffectiveDate(String date) {
    return '生效日期：$date';
  }

  @override
  String legalVersionLabel(String version) {
    return '版本 $version';
  }

  @override
  String get legalOpenSourceLicenses => '开源许可证';

  @override
  String get legalOpenSourceLicensesSubtitle => '本应用所用开源软件的许可证';

  @override
  String get missionsTitle => '任务';

  @override
  String get missionsLoadFailed => '任务加载失败。重试';

  @override
  String get sectionToday => '今天';

  @override
  String get sectionThisWeek => '本周';

  @override
  String get sectionEarlier => '更早';

  @override
  String missionsResetsIn(String label) {
    return '$label后重置';
  }

  @override
  String get missionsLongGame => '长期挑战';

  @override
  String get missionsNeverResets => '永不重置。仅奖励一次。';

  @override
  String get missionsCountingNote =>
      '每个任务只统计观看：一集播放到结尾才计数，分钟数来自实际播放时间，不来自进度条拖动。';

  @override
  String missionsCoinsEarnedLine(int coins) {
    return '今日已从任务获得 $coins 金币';
  }

  @override
  String missionsCoinsReady(int coins) {
    return '$coins 金币可领取';
  }

  @override
  String get missionsAllDoneToday => '今日全部完成 · 明天再来';

  @override
  String missionsNextLine(String unit, String when, int coins) {
    return '下一步：$when$unit · +$coins 金币';
  }

  @override
  String get missionsWhenToday => '今天';

  @override
  String get missionsWhenThisWeek => '本周';

  @override
  String get missionsWhenInTotal => '累计';

  @override
  String missionsUnitEpisodes(int n) {
    return '再追 $n 集';
  }

  @override
  String missionsUnitMinutes(int n) {
    return '再看 $n 分钟';
  }

  @override
  String missionsUnitSeries(int n) {
    return '再看 $n 部剧';
  }

  @override
  String missionsUnitWorlds(int n) {
    return '再逛 $n 个世界';
  }

  @override
  String missionsUnitPeakHour(int n) {
    return '黄金时段再追 $n 集';
  }

  @override
  String missionsUnitDays(int n) {
    return '再活跃 $n 天';
  }

  @override
  String missionsUnitSeriesFinished(int n) {
    return '再追完 $n 部剧';
  }

  @override
  String missionsProgressMin(int progress, int target) {
    return '$progress/$target 分钟';
  }

  @override
  String missionsProgressDays(int progress, int target) {
    return '$progress/$target 天';
  }

  @override
  String missionsEntryStart(int coins) {
    return '看一集开始 · 今日最高 $coins 金币';
  }

  @override
  String missionsEntryProgressWaiting(int done, int total, int coins) {
    return '今日已完成 $done/$total · $coins 金币待领取';
  }

  @override
  String missionsEntryProgress(int done, int total) {
    return '今日已完成 $done/$total';
  }

  @override
  String get mission_d_peak_title => '黄金时段';

  @override
  String get mission_d_peak_desc => '在 20:00 到 23:00 之间看完一集。';

  @override
  String get mission_d_min20_title => '二十分钟投入';

  @override
  String get mission_d_min20_desc => '今天观看 20 分钟。';

  @override
  String get mission_d_series3_title => '尝鲜者';

  @override
  String get mission_d_series3_desc => '今天在 3 部不同的剧中各看完一集。';

  @override
  String get mission_d_worlds2_title => '两个世界';

  @override
  String get mission_d_worlds2_desc => '今天在 2 个世界各看完 1 集';

  @override
  String get mission_d_ep3_title => '今晚三集';

  @override
  String get mission_d_ep3_desc => '今天看完 3 集。';

  @override
  String get mission_w_min180_title => '三小时';

  @override
  String get mission_w_min180_desc => '本周观看 3 小时。';

  @override
  String get mission_w_ep15_title => '本周十五集';

  @override
  String get mission_w_ep15_desc => '本周看完 15 集。';

  @override
  String get mission_w_days5_title => '连续五天';

  @override
  String get mission_w_days5_desc => '本周在 5 个不同的日子各看完一集。';

  @override
  String get mission_w_series2_title => '两部完整剧';

  @override
  String get mission_w_series2_desc => '本周把 2 部剧看到最后一集。';

  @override
  String get mission_l_min600_title => '十小时马拉松';

  @override
  String get mission_l_min600_desc => '累计观看 10 小时。';

  @override
  String get mission_l_ep100_title => '百集俱乐部';

  @override
  String get mission_l_ep100_desc => '累计看完 100 集。';

  @override
  String get mission_l_series10_title => '十部剧达成';

  @override
  String get mission_l_series10_desc => '把 10 部剧看到最后一集。';

  @override
  String get notificationsMarkAllRead => '全部标为已读';

  @override
  String get notificationsEmptyTitle => '暂无通知';

  @override
  String get notificationsEmptyBody => '有新动态时我们会通知您。';

  @override
  String get notificationsJustNow => '刚刚';

  @override
  String get notificationsYesterday => '昨天';

  @override
  String notificationsWeeksAgo(int weeks) {
    return '$weeks 周前';
  }

  @override
  String get purchaseHistoryTitle => '购买记录';

  @override
  String purchaseHistoryLoadError(String error) {
    return '加载购买记录出错：$error';
  }

  @override
  String get purchaseHistoryEmptyTitle => '暂无购买记录';

  @override
  String get purchaseHistoryEmptyBody => '您的购买记录将显示在这里';

  @override
  String get purchaseHistoryTxnCopied => '交易 ID 已复制';

  @override
  String get scrapbookChooseMemory => '选择一段回忆';

  @override
  String get scrapbookCompanionPoses => '伙伴姿势';

  @override
  String get scrapbookPosters => '海报';

  @override
  String get scrapbookLeaveEmpty => '让相框空着';

  @override
  String get scrapbookTapToAdd => '点按添加';

  @override
  String get scrapbookPickSticker => '选一张贴纸，然后点按页面';

  @override
  String get scrapbookTapToPlace => '点按页面放置贴纸';

  @override
  String get scrapbookClearStickers => '清除贴纸';

  @override
  String get trialStarted => '试用已在此设备上开始。';

  @override
  String get trialIntro => '在此设备上享受七天完整的伙伴体验。';

  @override
  String get trialActiveOneDay => '试用中 — 还剩 1 天';

  @override
  String trialActiveDays(int days) {
    return '试用中 — 还剩 $days 天';
  }

  @override
  String get trialManageSubscription => '管理订阅';

  @override
  String get trialStart => '开始 7 天试用';

  @override
  String get trialSeePlans => '查看订阅方案';

  @override
  String get trialCoversTitle => '试用包含什么';

  @override
  String get trialBenefitWorldsTitle => '每个世界和伙伴';

  @override
  String get trialBenefitWorldsBody => '五个世界及其夜景、天气和姿势。';

  @override
  String get trialBenefitCinemaTitle => '影院模式、弹幕、分享卡';

  @override
  String get trialBenefitCinemaBody => '带着评论层观看，并导出分享卡。';

  @override
  String get trialBenefitBondTitle => '羁绊日记、观影派对、剪贴簿';

  @override
  String get trialBenefitBondBody => '伙伴页面：星座卡、派对大厅、相册。';

  @override
  String get trialBillingNote =>
      '试用期保存在此设备上。此页面不会启动计费：订阅状态仍来自 Google Play 或 App Store。';

  @override
  String get maintenanceTitle => '我们马上回来';

  @override
  String get maintenanceDefaultMessage => 'HERO DRAMA 正在维护中，暂时无法使用。请稍后再试！';

  @override
  String get maintenanceStillDown => '仍在维护中 — 请稍后再试。';

  @override
  String get progressMaxLevel => '满级';

  @override
  String progressXpToLevel(int xp, int next, int level) {
    return '$xp / $next 经验，升至 $level 级';
  }

  @override
  String get progressStreak => '连续天数';

  @override
  String get progressStreakHow => '连续每天打开应用。漏一天就会重新开始。';

  @override
  String get progressOneDay => '1 天';

  @override
  String progressDays(int count) {
    return '$count 天';
  }

  @override
  String progressBondWith(String name) {
    return '与$name的羁绊';
  }

  @override
  String get progressBondHow => '每天打开应用都会增长。第 3 天和第 7 天解锁外观。';

  @override
  String get progressWatching => '观看';

  @override
  String progressXpAmount(int xp) {
    return '$xp 经验';
  }

  @override
  String get progressWatchingHow => '你看完的每一集、追完的每一部剧、每天的访问。';

  @override
  String get progressAccessories => '配饰';

  @override
  String get progressAccessoriesHow => '你为伙伴购买或赠送的配饰。';

  @override
  String get progressSupportHow => '商店购买。可选，从不是升级必需。';

  @override
  String get paywallPurchaseSuccess => '购买成功！Pro 功能已解锁。';

  @override
  String paywallPurchaseSaveError(String error) {
    return '购买完成，但保存数据时出错：$error';
  }

  @override
  String get paywallContinueToApp => '继续进入应用';

  @override
  String get featureListTitle => 'Pro 功能';

  @override
  String get featureUnlimitedRecordingsTitle => '无限录制';

  @override
  String get featureUnlimitedRecordingsDesc => '随心录制，不受时长限制';

  @override
  String get featureCloudSyncTitle => '云同步';

  @override
  String get featureCloudSyncDesc => '自动备份并在所有设备间同步';

  @override
  String get featureAudioProcessingTitle => '高级音频处理';

  @override
  String get featureAudioProcessingDesc => '降噪、回声消除与音频增强';

  @override
  String get featureExportFormatsTitle => '多种导出格式';

  @override
  String get featureExportFormatsDesc => '导出为 MP3、WAV、FLAC 等更多专业格式';

  @override
  String get featureCustomCategoriesTitle => '自定义分类';

  @override
  String get featureCustomCategoriesDesc => '用无限的自定义分类整理你的录音';

  @override
  String get featureAutoBackupTitle => '自动备份';

  @override
  String get featureAutoBackupDesc => '自动备份，防止数据丢失';

  @override
  String get featurePrioritySupportTitle => '优先支持';

  @override
  String get featurePrioritySupportDesc => '通过优先客服更快获得帮助';

  @override
  String get featureAdvancedAnalyticsTitle => '高级分析';

  @override
  String get featureAdvancedAnalyticsDesc => '详细了解你的录制模式和使用情况';

  @override
  String get benefitsTitle => '为什么选择 Pro？';

  @override
  String get benefitProQualityTitle => '专业品质';

  @override
  String get benefitProQualityDesc => '通过高级处理和降噪录制录音室级音频';

  @override
  String get benefitNeverLoseTitle => '永不丢失你的作品';

  @override
  String get benefitNeverLoseDesc => '自动云备份确保你的录音始终安全';

  @override
  String get benefitWorkAnywhereTitle => '随时随地工作';

  @override
  String get benefitWorkAnywhereDesc => '通过无缝同步从任何设备访问你的录音';

  @override
  String get benefitSaveTimeTitle => '节省时间和金钱';

  @override
  String get benefitSaveTimeDesc => '专业功能，单独购买需花费数百元';

  @override
  String get discountYearlyProPlan => '年度 PRO 计划';

  @override
  String get discountNoThanks => '不用了';

  @override
  String get discountSpecialOffer => '特别优惠';

  @override
  String discountOffLabel(String discount) {
    return '立减 $discount';
  }

  @override
  String discountClaimOff(String discount) {
    return '立即领取 $discount 优惠';
  }

  @override
  String get discountFeatureUnlimited => '无限音乐创作';

  @override
  String get discountFeatureVoices => '全部 AI 声音与风格';

  @override
  String get discountFeatureNoAds => '无广告 · 优先支持';

  @override
  String get interestPickerTitle => '你喜欢什么？';

  @override
  String get interestPickerSkip => '跳过';

  @override
  String get interestPickerSubtitle => '选择几个类型，你喜欢的剧会优先出现在发现页。';

  @override
  String get interestPickerGenres => '类型';

  @override
  String get interestPickerCountry => '国家';

  @override
  String interestPickerContinueWithCount(int count) {
    return '继续（已选 $count 项）';
  }

  @override
  String get privacySettingsTitle => '隐私设置';

  @override
  String get privacySettingsIntro =>
      '在您同意的情况下，我们和第三方合作伙伴将使用以下应用内跟踪技术。您可以选择我们使用哪些非技术性跟踪技术。';

  @override
  String get privacySettingsTechnical => '技术性';

  @override
  String get privacySettingsTechnicalDesc => '对应用正常运行必不可少，或仅供我们进行汇总统计分析。';

  @override
  String get privacySettingsAnalytics => '分析';

  @override
  String get privacySettingsAnalyticsDesc =>
      '用于跟踪应用的流量和性能、最受欢迎和最不受欢迎的功能，以及您在应用中的浏览方式。这些跟踪器可能由我们或第三方合作伙伴设置。';

  @override
  String get privacySettingsAnalyticsDetail =>
      '分析跟踪器帮助我们了解用户如何与应用互动、识别热门功能并改善整体用户体验。';

  @override
  String get privacySettingsProfiling => '用户画像';

  @override
  String get privacySettingsProfilingDesc =>
      '用于根据您共享的数据和应用内行为提供定制服务和广告，并衡量我们广告的效果。这些跟踪器可能由我们或第三方合作伙伴设置。';

  @override
  String get privacySettingsProfilingDetail =>
      '画像跟踪器让我们能够个性化您的体验，并根据您的兴趣和行为向您展示相关内容和广告。';

  @override
  String get privacySettingsDenyNonEssential => '拒绝非必要项';

  @override
  String get privacySettingsAcceptAll => '全部接受';

  @override
  String get onboardingLegalPrefix => '继续即表示您同意我们的';

  @override
  String get onboardingLegalMiddle => '，并确认您已阅读我们的';

  @override
  String onboardingWelcomeTo(String appName) {
    return '欢迎来到 $appName';
  }

  @override
  String get onboardingWelcomeToLabel => '欢迎来到';

  @override
  String get onboardingPageWelcomeDesc => '成千上万部短剧，随时畅快追剧。';

  @override
  String get onboardingPageBiteSizedTitle => '短小精悍的短剧';

  @override
  String get onboardingPageBiteSizedDesc => '节奏飞快的竖屏剧集，让人欲罢不能的故事。';

  @override
  String get onboardingPageNeverMissTitle => '不再错过任何一集';

  @override
  String get onboardingPageNeverMissDesc => '关注你喜欢的剧，从上次停下的地方继续看。';

  @override
  String get onboardingPageEarnTitle => '赚取与解锁';

  @override
  String get onboardingPageEarnDesc => '收集每日金币，解锁高级剧集。';

  @override
  String get onboardingStartWatching => '开始观看';

  @override
  String get onboardingHeroThousandsOfDramas => '成千上万部短剧';

  @override
  String get welcomeToHeroDrama => '欢迎来到 HERO DRAMA！';

  @override
  String get paywallFeatureUnlockAll => '剧集无限看';

  @override
  String get paywallFeatureAdFree => '无广告观看';

  @override
  String get paywallFeatureHdQuality => '高清播放';

  @override
  String get paywallFeatureBonusCoins => '奖励金币';

  @override
  String get paywallFeatureVipOnly => 'VIP专属剧集';

  @override
  String get guestServerUnreachable => '无法连接服务器，请检查网络连接后重试。';

  @override
  String get guestSignInFailedRetry => '访客登录失败，请重试。';

  @override
  String get guestSignInFailedConnection => '访客登录失败，请检查网络连接后重试。';

  @override
  String get discoverSearchHint => '搜索短剧';

  @override
  String get discoverEmpty => '暂无内容';

  @override
  String get discoverGenreEmpty => '该分类暂无内容';

  @override
  String get continueWatchingTitle => '继续观看';

  @override
  String continueWatchingMinLeft(int minutes) {
    return '还剩 $minutes 分钟';
  }

  @override
  String continueWatchingSecLeft(int seconds) {
    return '还剩 $seconds 秒';
  }

  @override
  String get sortCatalogue => '目录';

  @override
  String get sortMostWatched => '最多观看';

  @override
  String get sortNewest => '最新';

  @override
  String get sortShortest => '最短';

  @override
  String shortsLikeCount(int count) {
    return '$count 个赞';
  }
}
