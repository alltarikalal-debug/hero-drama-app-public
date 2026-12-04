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
    return '语言已切换为 ${languageName}';
  }

  @override
  String failedToChangeLanguage(String error) {
    return '切换语言失败：${error}';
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
    return '✦ 今日 ${amount}';
  }

  @override
  String rewardDailyCheckInTomorrowHint(int amount) {
    return '明天签到可得 ✦ ${amount}';
  }

  @override
  String get rewardClaimed => '已领取';

  @override
  String get rewardClaim => '领取';

  @override
  String get rewardShare => '分享';

  @override
  String rewardCreditsEarned(int count) {
    return '+${count} 福利';
  }

  @override
  String rewardCreditsEarnedPlural(int count) {
    return '+${count} 福利';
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
    return ' / 次分享，最多 ${maxShares} 次';
  }

  @override
  String rewardShareEarnedFooter(int maxPerDay, int earnedSoFar) {
    return '每天分享最多可赚 ✦ ${maxPerDay}，你已赚得 ✦ ${earnedSoFar}。';
  }

  @override
  String get rewardView => '查看';

  @override
  String get rewardInviteNewFriend => '邀请新朋友';

  @override
  String get rewardPerFriendSuffix => ' / 位朋友';

  @override
  String rewardInviteFriendsFooter(int maxFriends, int invitedCount) {
    return '最多可邀请 ${maxFriends} 位朋友赚取 Pro 福利，你已邀请 ${invitedCount} 位。';
  }

  @override
  String get rewardInvite => '邀请';

  @override
  String settingsProfileFriendsPlaceholder(int count) {
    return '${count} 位朋友';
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
    return '+${count} 免费福利';
  }

  @override
  String get weeklyStreakModalFootnote => '已加入你的 Pro 福利余额。';

  @override
  String get weeklyStreakCollect => '领取福利';

  @override
  String get weeklyStreakCollecting => '领取中…';

  @override
  String weeklyStreakSuccess(int count) {
    return '已添加 ${count} 免费福利！';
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
    return '加载聊天出错：${error}';
  }

  @override
  String get chatDeleted => '聊天已删除';

  @override
  String errorDeletingChat(String error) {
    return '删除聊天出错：${error}';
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
      other: '${countString} 条消息',
      one: '1 条消息',
      zero: '没有消息',
    );

    return '$_temp0';
  }

  @override
  String get justNow => '刚刚';

  @override
  String minutesAgo(int minutes) {
    return '${minutes}分钟前';
  }

  @override
  String hoursAgo(int hours) {
    return '${hours}小时前';
  }

  @override
  String get yesterday => '昨天';

  @override
  String daysAgo(int days) {
    return '${days}天前';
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
    return '使用 Google 登录出错：${error}';
  }

  @override
  String get appleSignInOnlyAvailableOnIOS => 'Apple 登录仅适用于 iOS 和 macOS';

  @override
  String get successfullySignedInWithApple => '已使用 Apple 成功登录';

  @override
  String get appleSignInCancelledOrFailed => 'Apple 登录已取消或失败';

  @override
  String errorSigningInWithApple(String error) {
    return '使用 Apple 登录出错：${error}';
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
    return '错误：${error}';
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
  String get welcomeToHeroDrama => '欢迎来到 HERO DRAMA！';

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
    return '加载聊天记录出错：${error}';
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
    return '${count} 次播放';
  }

  @override
  String get readyToStartHeadline => '全球精彩短剧，随时随地看';

  @override
  String readyToStartLegalText(String appName) {
    return '点按下一步，即表示你同意 ${appName} 的使用条款和隐私政策。';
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
    return '使用 ${appName} 无限制观看';
  }

  @override
  String get paywallSocialProof => '超过 80% 的观众选择此套餐';

  @override
  String get paywallContinue => '继续';

  @override
  String paywallPerWeek(String price) {
    return '${price} / 周';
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
    return '${price}/年';
  }

  @override
  String paywallBillingJustYear(String price) {
    return '仅 ${price}/年';
  }

  @override
  String paywallBillingJustMonth(String price) {
    return '仅 ${price}/月';
  }

  @override
  String paywallBillingWeek(String price) {
    return '${price}/周';
  }

  @override
  String paywallSavePercent(int percent) {
    return '省 ${percent}%';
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
  String get paywallPurchaseFailed => '购买失败';

  @override
  String get paywallRestoreSuccess => '购买已恢复。Pro 已生效。';

  @override
  String get paywallRestoreNone => '未找到可恢复的有效订阅。';

  @override
  String get paywallRestoreFailed => '恢复失败';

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
    return '恢复购买出错：${error}';
  }

  @override
  String get couldNotOpenSubscriptionPage => '无法打开订阅页面。请前往你设备的应用商店设置。';

  @override
  String get couldNotOpenLink => '无法打开链接';

  @override
  String get topUpSheetTitle => '充值';

  @override
  String topUpBalanceHint(int count) {
    return '余额：${count} 金币';
  }

  @override
  String topUpPerCredit(String price) {
    return '${price} / 点';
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
    return '${count} 点数';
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
    return '充值成功！你现在有 ${count} 点数。';
  }

  @override
  String topUpPurchaseFailed(String error) {
    return '购买失败：${error}';
  }

  @override
  String get topUpSignInRequired => '请登录后购买充值。';

  @override
  String proBudgetLongPressToast(int dailyLeft, int topUpLeft) {
    String _temp0 = intl.Intl.pluralLogic(
      dailyLeft,
      locale: localeName,
      other: '${dailyLeft} 集免费剧集',
    );
    String _temp1 = intl.Intl.pluralLogic(
      topUpLeft,
      locale: localeName,
      other: '${topUpLeft} 集加赠剧集',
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
    return '${languageName} 已保存为字幕和配音语言。界面语言不变。';
  }

  @override
  String get languageSheetHint => '应用界面提供英文、中文和阿拉伯文。其他语言将保存为字幕和配音语言。';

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
  String get guestServerUnreachable => '无法连接服务器，请检查网络连接后重试。';

  @override
  String get guestSignInFailedRetry => '访客登录失败，请重试。';

  @override
  String get guestSignInFailedConnection => '访客登录失败，请检查网络连接后重试。';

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
  String get discoverSearchHint => '搜索短剧';

  @override
  String get discoverEmpty => '暂无内容';

  @override
  String get discoverGenreAll => '全部';

  @override
  String get discoverGenreEmpty => '该分类暂无内容';

  @override
  String get discoverPickedForYou => '为你精选';

  @override
  String get discoverArenaRank => '竞技场 · 查看你的排名';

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
  String get searchHint => '搜索短剧…';

  @override
  String get searchBrowseGenres => '浏览分类';

  @override
  String get searchTryTitle => '试试这些剧名';

  @override
  String get searchSurpriseMe => '随机推荐';

  @override
  String get searchRecent => '最近搜索';

  @override
  String get searchClear => '清除';

  @override
  String searchNoResults(String query) {
    return '没有找到「$query」';
}
}
