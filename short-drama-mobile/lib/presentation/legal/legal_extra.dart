/// Store-compliance pages. English and Simplified Chinese. Drafts for the
/// owner's lawyer to review, not legal advice. Tokens in {BRACES} are filled
/// by [LegalConfig.fill]; unfilled ones show as [PLACEHOLDERS].
library;

class LegalPage {
  const LegalPage(this.slug, this.titleEn, this.titleZh, this.en, this.zh);
  final String slug;
  final String titleEn, titleZh, en, zh;
}





const String _deleteEn = r'''
Delete your account and data

Both Apple and Google require an easy way to delete an account. HERO DRAMA offers two.

In the app: Settings > Delete account. Confirm. This is permanent. It removes your profile, watch history and progress, favourites, coin balance and ledger.

Without the app: send a deletion request via {CONTACT}, writing from the email address linked to your account, or use {WEBSITE_URL}/delete-account. We confirm by email and complete deletion within 30 days. Some records may be kept where the law requires it (for example purchase and tax records held by Apple, Google or RevenueCat).

Subscriptions: deleting your account does not cancel a VIP subscription. Cancel it in your Apple ID subscriptions or in Google Play > Payments & subscriptions before deleting.

Guest accounts: clearing the app data or uninstalling removes local data; the guest id on our servers is deleted on request.

Website: {WEBSITE}
''';

const String _deleteZh = r'''
删除账号和数据

Apple 和 Google 都要求提供便捷的账号删除方式。HERO DRAMA 提供两种。

在应用内：设置 > 删除账号，确认即可。此操作不可恢复，将清除您的个人资料、观看历史和进度、收藏、金币余额和流水。

不使用应用：通过{CONTACT_ZH}并使用与账号绑定的邮箱提交删除请求，或访问 {WEBSITE_URL}/delete-account。我们会通过邮件确认，并在 30 天内完成删除。法律要求保留的记录（例如 Apple、Google 或 RevenueCat 保存的购买和税务记录）可能会保留。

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

Your rights: access, correction, deletion, export, objection and restriction, and withdrawing consent at any time. To use them, contact us via {CONTACT}. We answer within 30 days. Legal bases we use: contract (running your account), legitimate interests (security, stability), and consent (notifications, tracking, personalised ads).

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

您的权利：访问、更正、删除、导出、反对和限制处理，以及随时撤回同意。请通过{CONTACT_ZH}联系我们，我们会在 30 天内回复。我们依据的法律基础：合同（运营您的账号）、合法利益（安全、稳定）和同意（通知、跟踪、个性化广告）。

加州及类似法律：我们不出售个人信息，除隐私政策中列出的广告和分析服务外，不为跨情境行为广告共享个人信息；您可以通过跟踪提示拒绝。

儿童：不面向 13 岁以下儿童。

数据控制者：{COMPANY}，{ADDRESS}。官方网站：{WEBSITE}
''';

const String _dmcaEn = r'''
Copyright and DMCA notice

HERO DRAMA respects copyright. Dramas, images, music and other content in the app are shown with permission of their owners or under licence by the operator.

To report content that infringes your copyright, send a notice via {CONTACT} with:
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

如需举报侵犯您版权的内容，请通过{CONTACT_ZH}发送通知，并包含：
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
Contact: {CONTACT_LABEL}
Contact: {CONTACT_LABEL}
Legal pages on the website: {WEBSITE_URL}/privacy, {WEBSITE_URL}/terms, {WEBSITE_URL}/delete-account
''';

const String _contactZh = r'''
关于与联系

HERO DRAMA。官方网站：{WEBSITE}
运营方：{COMPANY}
地址：{ADDRESS}
联系方式：{CONTACT_LABEL_ZH}
联系方式：{CONTACT_LABEL_ZH}
网站上的法律页面：{WEBSITE_URL}/privacy、{WEBSITE_URL}/terms、{WEBSITE_URL}/delete-account
''';

const List<LegalPage> kExtraLegalPages = [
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
