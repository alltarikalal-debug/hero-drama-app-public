# Store submission forms (not shown in the app)

These two pages were in the legal hub and were removed from it: they are
answers written for the operator, not user-facing policy, and one of them
literally opens by saying it is the basis for the Google Play form.

Keep them here, update them before every submission, and paste them into the
store consoles.

## Age rating & content (EN)

Content and age notes

HERO DRAMA is a short-drama video app. Dramas are mostly historical and fantasy stories and can include stylised fighting and weapons, romance, and dramatic or emotional themes.

- Violence: stylised fantasy and martial-arts violence, no graphic gore.
- Sexual content: none shown; romance is mild.
- Language: no strong profanity by design; content is reviewed by the operator.
- Gambling: none. Virtual coins have no cash value and cannot be cashed out.
- User-generated content: none. Users cannot post text, images or video, and there is no chat or private messaging. Social features use fixed buttons and preset emoji or phrases only.
- Purchases: yes (virtual coins and VIP subscription through Apple App Store or Google Play).
- Advertising: yes (Google AdMob and operator banners).
- Location: not collected.
- Minimum age: 13 (or the minimum age of digital consent in your country).

Suggested store answers (to be confirmed by the owner when filling the forms): Google Play IARC questionnaire: violence mild/fantasy, no sexual content, no user interaction beyond preset reactions, in-app purchases yes, ads yes. Apple App Store age rating: suggested 12+ (infrequent/mild fantasy violence, in-app purchases); confirm in App Store Connect.

Website: {WEBSITE}

## Age rating & content (ZH)

内容与年龄说明

HERO DRAMA 是一款短剧视频应用。剧集以古装和奇幻故事为主，可能包含风格化的打斗与兵器、爱情以及情感剧情。

- 暴力：风格化的奇幻武侠打斗，无血腥画面。
- 色情内容：无；爱情情节较为含蓄。
- 语言：设计上不含粗俗用语，内容由运营方审核。
- 赌博：无。虚拟金币没有现金价值，不能提现。
- 用户生成内容：无。用户不能发布文字、图片或视频，也没有聊天或私信。社交功能只使用固定按钮和预设表情或短语。
- 内购：有（通过 Apple App Store 或 Google Play 购买虚拟金币和 VIP 会员）。
- 广告：有（Google AdMob 及运营方横幅）。
- 位置信息：不收集。
- 最低年龄：13 岁（或您所在国家/地区的数字同意最低年龄）。

建议的商店填写：Google Play IARC 问卷：轻度奇幻暴力，无色情内容，除预设反应外无用户互动，有内购，有广告。Apple App Store 年龄分级：建议 12+，请在 App Store Connect 中确认。

官方网站：{WEBSITE}

## Data safety (store labels) (EN)

Data safety and privacy labels (what the app collects)

This table matches the app's current code. It is the basis for the Google Play "Data safety" form and the Apple "App Privacy" labels. Check it again before every release and whenever an SDK is added or removed.

Collected data, purpose, shared with a third party, optional:
- Email address: account and sign-in, support. Processed by Firebase Authentication. Optional (guest mode exists).
- User ID (account id, sign-in provider id): account, security. Firebase. Required for an account.
- Name and profile picture (only if the sign-in provider shares them): profile display. Optional.
- Purchase history and subscription status: unlock VIP, restore purchases. RevenueCat, Apple, Google. Only if you buy.
- App activity (screens, episodes watched, search in app, playback position): features, analytics. Firebase Analytics and Meta App Events (iOS, only if tracking is allowed). Analytics can be limited in settings.
- Crash logs and diagnostics: stability. Firebase Crashlytics.
- Device or other IDs (installation id, advertising id, push token): security, ads, notifications. AdMob, OneSignal, Meta (with permission).
- Approximate location (derived from IP by ad and analytics services): ads and analytics. Not precise location.
- Device and app info (model, OS version, language, time zone): compatibility, analytics.

Not collected: precise location, contacts, photos or videos, microphone or camera recordings, health or financial account data, messages, calendar.

Security: data is sent over encrypted connections (HTTPS). Delete your account in the app (Settings > Delete account) or via {WEBSITE_URL}/delete-account. Sold to data brokers: no.

Apple App Privacy mapping: Contact Info (email) linked to you; Identifiers (user id, device id) linked to you; Purchases linked to you; Usage Data linked to you; Diagnostics not linked; Tracking: yes only if you allow it in the iOS prompt (advertising and Meta App Events).

Website: {WEBSITE}

## Data safety (store labels) (ZH)

数据安全与隐私标签（应用收集的数据）

下表与应用当前代码一致，是填写 Google Play「数据安全」表单和 Apple「App 隐私」标签的依据。每次发布前，以及增加或移除 SDK 时都要重新核对。

收集的数据、用途、是否与第三方共享、是否可选：
- 电子邮箱：账号与登录、客服。由 Firebase Authentication 处理。可选（有游客模式）。
- 用户 ID（账号 ID、登录方 ID）：账号、安全。Firebase。创建账号时必需。
- 昵称和头像（仅当登录方分享时）：个人资料显示。可选。
- 购买记录和订阅状态：开通 VIP、恢复购买。RevenueCat、Apple、Google。仅在购买时。
- 应用活动（浏览的页面、观看的剧集、应用内搜索、播放进度）：功能与分析。Firebase Analytics 与 Meta App Events（仅 iOS 且允许跟踪时）。可在设置中限制分析。
- 崩溃日志和诊断：稳定性。Firebase Crashlytics。
- 设备或其他标识（安装 ID、广告标识、推送令牌）：安全、广告、通知。AdMob、OneSignal、Meta（经许可）。
- 大致位置（由广告和分析服务根据 IP 推断）：广告与分析。不是精确位置。
- 设备与应用信息（型号、系统版本、语言、时区）：兼容性、分析。

不收集：精确位置、通讯录、照片或视频、麦克风或相机录音、健康或金融账户数据、消息、日历。

安全：数据通过加密连接（HTTPS）传输。可在应用内删除账号（设置 > 删除账号），或通过 {WEBSITE_URL}/delete-account 申请。不向数据经纪商出售数据。

Apple App 隐私映射：联系信息（邮箱）与您关联；标识符（用户 ID、设备 ID）与您关联；购买项目与您关联；使用数据与您关联；诊断数据不与您关联；跟踪：仅在您于 iOS 提示中允许时（广告与 Meta App Events）。

官方网站：{WEBSITE}
