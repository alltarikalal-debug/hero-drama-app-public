/// Store-compliance pages. English and Simplified Chinese. Drafts for the
/// owner's lawyer to review, not legal advice. Tokens in {BRACES} are filled
/// by [LegalConfig.fill]; unfilled ones show as [PLACEHOLDERS].
library;

class LegalPage {
  const LegalPage(this.slug, this.titleEn, this.titleZh, this.en, this.zh);
  final String slug;
  final String titleEn, titleZh, en, zh;
}

const String _ageEn = r'''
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
''';

const String _ageZh = r'''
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
''';

const String _dataSafetyEn = r'''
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
''';

const String _dataSafetyZh = r'''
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
''';

const String _deleteEn = r'''
Delete your account and data

Both Apple and Google require an easy way to delete an account. HERO DRAMA offers two.

In the app: Settings > Delete account. Confirm. This is permanent. It removes your profile, watch history and progress, favourites, coin balance and ledger.

Without the app: send a deletion request from the email address linked to your account to {EMAIL}, or use {WEBSITE_URL}/delete-account. We confirm by email and complete deletion within 30 days. Some records may be kept where the law requires it (for example purchase and tax records held by Apple, Google or RevenueCat).

Subscriptions: deleting your account does not cancel a VIP subscription. Cancel it in your Apple ID subscriptions or in Google Play > Payments & subscriptions before deleting.

Guest accounts: clearing the app data or uninstalling removes local data; the guest id on our servers is deleted on request.

Website: {WEBSITE}
''';

const String _deleteZh = r'''
删除账号和数据

Apple 和 Google 都要求提供便捷的账号删除方式。HERO DRAMA 提供两种。

在应用内：设置 > 删除账号，确认即可。此操作不可恢复，将清除您的个人资料、观看历史和进度、收藏、金币余额和流水。

不使用应用：用与账号绑定的邮箱向 {EMAIL} 发送删除请求，或访问 {WEBSITE_URL}/delete-account。我们会通过邮件确认，并在 30 天内完成删除。法律要求保留的记录（例如 Apple、Google 或 RevenueCat 保存的购买和税务记录）可能会保留。

订阅：删除账号不会取消 VIP 订阅。请在删除前到 Apple ID 订阅或 Google Play > 付款和订阅中取消。

游客账号：清除应用数据或卸载会删除本地数据；服务器上的游客 ID 可应请求删除。

官方网站：{WEBSITE}
''';

const String _consentEn = r'''
Consent and your choices (GDPR / UK GDPR / CCPA style notice)

What we ask your permission for:
- Notifications: we ask before sending push notifications. Turn them off any time in the app (Settings > Notifications) or in your device settings.
- Tracking and personalised ads (iOS App Tracking Transparency, and consent prompts in the EEA/UK where required): you can say no and still use the app. Ads then are not personalised.
- Analytics: you can limit analytics in app settings where offered.

Your rights: access, correction, deletion, export, objection and restriction, and withdrawing consent at any time. To use them, write to {EMAIL}. We answer within 30 days. Legal bases we use: contract (running your account), legitimate interests (security, stability), and consent (notifications, tracking, personalised ads).

California and similar laws: we do not sell personal information and do not share it for cross-context behavioural advertising except through the ad and analytics services listed in the Privacy Policy, which you can refuse with the tracking prompt.

Children: not for children under 13.

Data controller: {COMPANY}, {ADDRESS}. Website: {WEBSITE}
''';

const String _consentZh = r'''
同意与您的选择（GDPR / 英国 GDPR / CCPA 类通知）

我们会征求您许可的事项：
- 通知：发送推送通知前会先询问。您可随时在应用（设置 > 通知）或设备设置中关闭。
- 跟踪与个性化广告（iOS 应用跟踪透明度提示，以及欧洲经济区/英国要求的同意提示）：您可以拒绝，仍可正常使用应用，此时广告不会个性化。
- 分析：在提供选项的地方，您可以在应用设置中限制分析。

您的权利：访问、更正、删除、导出、反对和限制处理，以及随时撤回同意。请发送邮件至 {EMAIL}，我们会在 30 天内回复。我们依据的法律基础：合同（运营您的账号）、合法利益（安全、稳定）和同意（通知、跟踪、个性化广告）。

加州及类似法律：我们不出售个人信息，除隐私政策中列出的广告和分析服务外，不为跨情境行为广告共享个人信息；您可以通过跟踪提示拒绝。

儿童：不面向 13 岁以下儿童。

数据控制者：{COMPANY}，{ADDRESS}。官方网站：{WEBSITE}
''';

const String _dmcaEn = r'''
Copyright and DMCA notice

HERO DRAMA respects copyright. Dramas, images, music and other content in the app are shown with permission of their owners or under licence by the operator.

To report content that infringes your copyright, send a notice to {DMCA_EMAIL} with:
1. Your name, address, phone and email.
2. A description of the work you say is infringed.
3. Where the material appears in the app (series and episode).
4. A statement that you believe in good faith the use is not authorised.
5. A statement that the information is accurate and, under penalty of perjury, that you own or may act for the owner.
6. Your physical or electronic signature.

We review notices promptly, remove or disable access to material that infringes, and may end the accounts of repeat infringers. If you think material was removed by mistake, you may send a counter-notice to the same address.

Website: {WEBSITE}
''';

const String _dmcaZh = r'''
版权与 DMCA 声明

HERO DRAMA 尊重版权。应用内的剧集、图片、音乐和其他内容，均经权利人许可或由运营方获得授权后展示。

如需举报侵犯您版权的内容，请将通知发送至 {DMCA_EMAIL}，并包含：
1. 您的姓名、地址、电话和邮箱。
2. 您认为被侵权作品的说明。
3. 该内容在应用中的位置（剧集和集数）。
4. 您善意认为该使用未获授权的声明。
5. 信息准确的声明，并在伪证罪处罚之下声明您是权利人或获权代表权利人。
6. 您的实体或电子签名。

我们会及时审核通知，删除或禁止访问侵权内容，并可能终止多次侵权用户的账号。如果您认为内容被误删，可向同一地址发送反通知。

官方网站：{WEBSITE}
''';

const String _adsEn = r'''
Ads and notifications disclosure

Ads: HERO DRAMA shows ads. They come from Google AdMob (including rewarded ads that give coins when watched) and from the operator's own image banners and sponsor logos. AdMob may use your advertising id and approximate location to show and measure ads. On iOS, personalised ads and Meta App Events only run if you allow tracking. You can reset your advertising id in your device settings. Ads are labelled, and rewarded ads are always optional. Sponsor logos shown on videos are paid or promotional placements.

Notifications: push notifications are optional. We send them through OneSignal for new episodes, rewards and announcements written by the operator. The in-app notification inbox shows the same messages. You can turn push off in the app or in device settings. We do not send notifications about other people's activity.

Virtual coins and purchases: coins have no cash value. Subscriptions renew until cancelled (see Subscription terms).

Website: {WEBSITE}
''';

const String _adsZh = r'''
广告与通知披露

广告：HERO DRAMA 会展示广告，来源包括 Google AdMob（含观看后可获得金币的激励广告）以及运营方自己的图片横幅和赞助商标志。AdMob 可能使用您的广告标识和大致位置来展示和衡量广告。在 iOS 上，只有在您允许跟踪时才会运行个性化广告和 Meta App Events。您可以在设备设置中重置广告标识。广告有明确标注，激励广告始终可选。视频上显示的赞助商标志属于付费或推广位。

通知：推送通知是可选的。我们通过 OneSignal 发送新剧集、奖励和运营方撰写的公告。应用内通知中心显示相同的消息。您可以在应用或设备设置中关闭推送。我们不会发送关于其他用户行为的通知。

虚拟金币与购买：金币没有现金价值。订阅会持续续费直到取消（见订阅条款）。

官方网站：{WEBSITE}
''';

const String _contactEn = r'''
About and contact

HERO DRAMA. Official website: {WEBSITE}
Operator: {COMPANY}
Address: {ADDRESS}
Support: {EMAIL}
Copyright notices: {DMCA_EMAIL}
Legal pages on the website: {WEBSITE_URL}/privacy, {WEBSITE_URL}/terms, {WEBSITE_URL}/delete-account
''';

const String _contactZh = r'''
关于与联系

HERO DRAMA。官方网站：{WEBSITE}
运营方：{COMPANY}
地址：{ADDRESS}
客服：{EMAIL}
版权通知：{DMCA_EMAIL}
网站上的法律页面：{WEBSITE_URL}/privacy、{WEBSITE_URL}/terms、{WEBSITE_URL}/delete-account
''';

const List<LegalPage> kExtraLegalPages = [
  LegalPage('age', 'Age rating & content', '年龄分级与内容', _ageEn, _ageZh),
  LegalPage('data-safety', 'Data safety (store labels)', '数据安全（商店标签）', _dataSafetyEn, _dataSafetyZh),
  LegalPage('delete-account', 'Delete account & data', '删除账号和数据', _deleteEn, _deleteZh),
  LegalPage('consent', 'Consent & your choices', '同意与您的选择', _consentEn, _consentZh),
  LegalPage('copyright', 'Copyright / DMCA', '版权 / DMCA', _dmcaEn, _dmcaZh),
  LegalPage('ads-notifications', 'Ads & notifications', '广告与通知', _adsEn, _adsZh),
  LegalPage('contact', 'About & contact', '关于与联系', _contactEn, _contactZh),
];

LegalPage? legalPageFor(String slug) {
  for (final p in kExtraLegalPages) {
    if (p.slug == slug) return p;
  }
  return null;
}
