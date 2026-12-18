'use strict';
/**
 * The public site's words (WS-WEB).
 *
 * Two languages, Chinese and English, because the owner's design is Chinese and
 * the site has an EN switch. Nothing here is user data: every string is the
 * design's own copy, translated, and every string can be replaced from the
 * dashboard through the `web_site` setting (see src/settings.js). The defaults
 * in this file are the fallback for a fresh install, not the only source.
 *
 * Rule for anything that makes a factual claim: if the number or the claim
 * cannot be backed by the database or by the owner, it does not go here. That
 * is why the design's invented testimonials and its fake "100K+ views" strip
 * are absent: the counts are rendered from real rows instead.
 */

const DEFAULT_COPY = {
  zh: {
    brand: 'Hero Drama',
    langSwitch: 'EN',
    langSwitchLabel: 'English',
    nav: { discover: '发现', trending: '热门', genres: '分类', about: '关于', contact: '联系' },
    join: '免费加入',
    skip: '跳到主要内容',
    hero: {
      lines: ['让每一段故事，', '都值得被感受。', '一部短剧，', '一个心动瞬间。'],
      lede: '沉浸式短剧平台，汇聚竖屏剧集与令人反复回味的精彩瞬间。',
      watch: '开始观看',
      browse: '浏览剧库',
      facts: ['竖屏短剧', '中韩片库', 'App 即将上线'],
    },
    numbers: { labels: ['部剧集', '部中国短剧', '部韩国短剧', '集剧集'], hours: '小时内容', users: '位观众' },
    trending: {
      title: '你的下一部上头短剧，从这里开始。',
      lede: '精选短剧，每个结局都让你忍不住说：再看一集。',
      badge: '编辑精选',
      play: '查看剧集',
      rankHead: '当前热门',
      live: '实时',
      score: '评分',
      noScore: '暂无评分',
    },
    latest: { title: '最新收录', lede: '按片库收录顺序展示剧集。', all: '查看全部' },
    discover: {
      title: '为下一集而生',
      lede: '短篇故事，强烈情绪，拒绝冗长。',
      all: '全部剧集',
      cn: '中国剧集',
      kr: '韩国剧集',
      search: '搜索短剧',
      count: '共 {n} 部短剧',
      emptyTitle: '没有找到相关短剧',
      emptyText: '没有匹配的结果，换个片名试试，或清除筛选。',
      emptyCta: '显示全部短剧',
      more: '加载更多',
      page: '第 {n} 页',
      prev: '上一页',
      next: '下一页',
    },
    plus: {
      title: '深入每一个故事。',
      lede: '解锁抢先观看、无广告体验和创作者专属空间。',
      cta: '了解 Plus',
      sub: '上线后可在 App 内订阅。',
      perks: [
        { b: '抢先观看', s: '比所有人更早看到新剧。' },
        { b: '无广告', s: '你与下一幕之间，没有任何打扰。' },
        { b: '创作者空间', s: '与创作故事的人直接交流。' },
        { b: '多语言字幕', s: '中英文字幕，随剧附上。' },
      ],
    },
    top: { title: '片库排行', lede: '按片库排序展示，不含播放量统计。' },
    premiere: { badge: '即将首播', title: '下一部重磅短剧，倒计时开始。', lede: '首播当天准时上线。', cta: '查看剧集' },
    experience: { caption: '竖屏播放', sub: '第 1 集' },
    why: {
      title: '不止好看，更是一整套影院级体验。',
      lede: '从画质、音效到播放器，每个细节都按旗舰标准打磨。',
      items: [
        { big: '竖屏', t: '为手机而拍', s: '每一集都为竖屏构图，通勤十分钟刚好一集。' },
        { big: 'HD', t: '清晰画质', s: '片库按原始画质保存。' },
        { big: '0', t: '广告打扰', s: '浏览页面没有弹窗，没有插播。' },
        { big: '中/EN', t: '双语界面', s: '中文与英文随时切换。' },
      ],
    },
    voices: { title: '平台数据。', lede: '实时统计，不含任何虚构评价。' },
    mood: {
      title: '今天想要什么心情？',
      lede: '选一个心情，立刻为你挑选短剧。',
      chips: [
        { label: '想心动', genre: 'romance' },
        { label: '想紧张', genre: 'suspense' },
        { label: '想治愈', genre: 'kids-family' },
        { label: '想看反转', genre: 'revenge' },
      ],
    },
    plans: {
      title: '选择适合你的观看方式。',
      lede: '观看免费，App 内可解锁更多。',
      tba: '即将公布',
      list: [
        { name: '免费版', price: '', unit: '', items: ['大部分剧集免费看', '标准画质', '含少量广告'], cta: '即将上线' },
        { name: 'Plus 月度', price: '', unit: '/月', items: ['全程无广告', '新剧抢先看', '创作者专属空间'], cta: '即将上线', hot: true, hotLabel: '最受欢迎' },
        { name: 'Plus 年度', price: '', unit: '/年', items: ['包含全部 Plus 权益', '多设备同步', '优先客服'], cta: '即将上线' },
      ],
    },
    app: {
      title: '把整座影院装进口袋。',
      lede: '完整剧集、离线缓存与续看记录都在 App 里。',
      note: '即将上线 Google Play 与 App Store。',
      ios: 'App Store', android: 'Google Play', soon: '即将上线',
    },
    faq: { title: '常见问题' },
    cta: { title: '现在，开始你的第一集。', lede: '在网站先看第一集，完整的剧集在 App 里。', join: '免费加入', plus: '了解 Plus' },
    creator: { title: '你的故事，值得被看见。', lede: 'Hero Drama 为大胆的创作者提供工具、观众和舞台，把 60 秒的灵感变成令人难忘的系列作品。', cta: '进入创作者工作室' },
    process: {
      title: '从灵感到上线，只需四步。',
      lede: '清晰的创作者入驻流程，让好故事更快被看见。',
      steps: [
        { b: '提交作品', s: '上传剧本、样片或已完成的作品。' },
        { b: '团队评审', s: '内容团队评估题材、制作与受众匹配度。' },
        { b: '签约制作', s: '确认合作方式，进入制作与包装阶段。' },
        { b: '全球上线', s: '多端发布，配套推广与数据反馈。' },
      ],
    },
    trust: [
      { b: '正版授权', s: '内容来源清晰合规' },
      { b: '隐私保护', s: '用户数据加密存储' },
      { b: '多语言字幕', s: '中英文字幕随剧附上' },
      { b: '全球观众', s: '面向全球发行' },
    ],
    contact: {
      title: '认识 Hero Drama 背后的团队。',
      lede: '关注官方页面，获取最新微短剧动态与作品发布。',
      note: '官方资料',
      labels: { company: '公司名称', page: '页面名称', brand: '品牌简介', category: '分类', phone: '电话', location: '所在地', facebook: 'Facebook 页面', instagram: 'Instagram' },
      brandText: '全球微短剧平台，专注于高质量、沉浸式短剧内容。',
      category: '影视 · 数字内容',
      location: '中国 · 广州',
      company: '广州大白小黑影视传媒有限公司',
    },
    footer: { rights: 'Hero Drama © 2026 · 广州大白小黑影视传媒有限公司', tagline: '每一段故事，都值得被感受。', privacy: '隐私', support: '支持', creator: '创作者' },
    series: {
      back: '返回片库',
      episodes: '共 {n} 集',
      country: { CN: '中国', KR: '韩国', TW: '台湾', HK: '香港', TH: '泰国', JP: '日本', US: '美国' },
      preview: '试看第 1 集',
      comingTitle: '即将上线 App',
      comingText: '这部剧还没有可播放的剧集。上线后，这里可以试看第一集，完整剧集在 App 里。',
      appCta: 'App 即将上线',
      synopsis: '剧情简介',
      noSynopsis: '剧情简介即将补充。',
      more: '同类型推荐',
      meta: { episodes: '集数', country: '地区', genre: '类型', year: '年份' },
      lang: '语言',
    },
    player: {
      label: '第 1 集试看',
      ended: '第一集结束',
      endedText: '完整剧集在 Hero Drama App 里。',
      endedCta: 'App 即将上线',
      close: '关闭',
      loading: '正在加载…',
      error: '视频暂时无法播放。',
    },
    modal: {
      plus: { title: 'Hero Drama 会员', text: '会员服务将随 App 一起上线，具体价格与权益以 App 内为准。' },
      creator: { title: '创作者中心', text: '创作者入驻通道将随 App 上线开放。届时可通过官方页面联系我们。' },
      join: { title: '加入 Hero Drama', text: 'App 即将上线 Google Play 与 App Store，上线后即可注册。' },
      soon: { title: '即将上线', text: '完整剧集在 Hero Drama App 里，上线后这里会直接跳转。' },
    },
    cms: { updated: '最后更新' },
    notFound: { title: '页面不存在', text: '这个地址没有内容。', cta: '返回首页' },
  },
  en: {
    brand: 'Hero Drama',
    langSwitch: '中文',
    langSwitchLabel: 'Chinese',
    nav: { discover: 'Discover', trending: 'Trending', genres: 'Genres', about: 'About', contact: 'Contact' },
    join: 'Join free',
    skip: 'Skip to content',
    hero: {
      lines: ['Every story', 'deserves to be felt.', 'One short drama,', 'one heartbeat.'],
      lede: 'An immersive short-drama platform: vertical series and the moments you keep replaying.',
      watch: 'Start watching',
      browse: 'Browse the library',
      facts: ['Vertical drama', 'Chinese & Korean', 'App coming soon'],
    },
    numbers: { labels: ['series', 'Chinese series', 'Korean series', 'episodes'], hours: 'hours of content', users: 'viewers' },
    trending: {
      title: 'Your next binge starts here.',
      lede: 'Hand-picked short dramas, each ending with "just one more".',
      badge: "Editor's pick",
      play: 'View series',
      rankHead: 'Trending now',
      live: 'Live',
      score: 'Rating',
      noScore: 'No rating yet',
    },
    latest: { title: 'Recently added', lede: 'In the order the library was built.', all: 'View all' },
    discover: {
      title: 'Built for the next episode',
      lede: 'Short stories, strong feelings, no filler.',
      all: 'All series',
      cn: 'Chinese series',
      kr: 'Korean series',
      search: 'Search series',
      count: '{n} series',
      emptyTitle: 'Nothing matched',
      emptyText: 'No series match that search. Try another title, or clear the filters.',
      emptyCta: 'Show all series',
      more: 'Load more',
      page: 'Page {n}',
      prev: 'Previous',
      next: 'Next',
    },
    plus: {
      title: 'Go deeper into every story.',
      lede: 'Early access, no ads, and a creator space.',
      cta: 'About Plus',
      sub: 'Subscriptions open in the app at launch.',
      perks: [
        { b: 'Early access', s: 'See new series before anyone else.' },
        { b: 'No ads', s: 'Nothing between you and the next scene.' },
        { b: 'Creator space', s: 'Talk to the people who make the stories.' },
        { b: 'Subtitles', s: 'Chinese and English, shipped with each series.' },
      ],
    },
    top: { title: 'Library ranking', lede: 'Ordered by the library ranking, not by view counts.' },
    premiere: { badge: 'Coming soon', title: 'The next big short drama, counting down.', lede: 'Live on premiere day.', cta: 'View series' },
    experience: { caption: 'Vertical playback', sub: 'Episode 1' },
    why: {
      title: 'More than good looks: a cinema-grade experience.',
      lede: 'Picture, sound and player, each built to flagship standard.',
      items: [
        { big: '9:16', t: 'Shot for the phone', s: 'Every episode is framed vertical. Ten minutes fits a commute.' },
        { big: 'HD', t: 'Clean picture', s: 'The library keeps each title at its original quality.' },
        { big: '0', t: 'Interruptions', s: 'No pop-ups, no ad breaks while you browse.' },
        { big: '中/EN', t: 'Bilingual', s: 'Switch between Chinese and English at any time.' },
      ],
    },
    voices: { title: 'Platform numbers.', lede: 'Counted live. No invented reviews.' },
    mood: {
      title: 'What do you feel like?',
      lede: 'Pick a mood and the library picks for you.',
      chips: [
        { label: 'Romance', genre: 'romance' },
        { label: 'Suspense', genre: 'suspense' },
        { label: 'Family', genre: 'kids-family' },
        { label: 'Revenge', genre: 'revenge' },
      ],
    },
    plans: {
      title: 'Choose how you watch.',
      lede: 'Watching is free. More opens up in the app.',
      tba: 'Announced at launch',
      list: [
        { name: 'Free', price: '', unit: '', items: ['Most series free', 'Standard quality', 'A few ads'], cta: 'Coming soon' },
        { name: 'Plus monthly', price: '', unit: '/mo', items: ['No ads at all', 'Early access', 'Creator space'], cta: 'Coming soon', hot: true, hotLabel: 'Most popular' },
        { name: 'Plus yearly', price: '', unit: '/yr', items: ['Everything in Plus', 'Multi-device sync', 'Priority support'], cta: 'Coming soon' },
      ],
    },
    app: {
      title: 'A whole cinema, in your pocket.',
      lede: 'Full series, offline caching and your place in every story, in the app.',
      note: 'Coming soon to Google Play and the App Store.',
      ios: 'App Store', android: 'Google Play', soon: 'Coming soon',
    },
    faq: { title: 'Questions' },
    cta: { title: 'Start your first episode.', lede: 'Watch episode one here. The full series lives in the app.', join: 'Join free', plus: 'About Plus' },
    creator: { title: 'Your story deserves to be seen.', lede: 'Hero Drama gives bold creators the tools, the audience and the stage to turn a 60-second idea into a series people remember.', cta: 'Enter the creator studio' },
    process: {
      title: 'From idea to launch, in four steps.',
      lede: 'A clear path in, so good stories get seen sooner.',
      steps: [
        { b: 'Submit', s: 'Upload a script, a sample or a finished series.' },
        { b: 'Review', s: 'Our team looks at the genre, the craft and the audience.' },
        { b: 'Produce', s: 'Agree the terms, then production and packaging.' },
        { b: 'Launch', s: 'Publish everywhere, with promotion and data.' },
      ],
    },
    trust: [
      { b: 'Licensed', s: 'Clear, compliant content sourcing' },
      { b: 'Privacy', s: 'User data stored encrypted' },
      { b: 'Subtitles', s: 'Chinese and English with each series' },
      { b: 'Worldwide', s: 'Distributed globally' },
    ],
    contact: {
      title: 'Meet the team behind Hero Drama.',
      lede: 'Follow the official pages for new series and releases.',
      note: 'Official details',
      labels: { company: 'Company', page: 'Page', brand: 'About', category: 'Category', phone: 'Phone', location: 'Location', facebook: 'Facebook', instagram: 'Instagram' },
      brandText: 'A global short-drama platform focused on high-quality, immersive series.',
      category: 'Film & digital content',
      location: 'Guangzhou, China',
      company: 'Guangzhou Dabai Xiaohei Film & Television Media Co., Ltd.',
    },
    footer: { rights: 'Hero Drama © 2026 · Guangzhou Dabai Xiaohei Film & Television Media Co., Ltd.', tagline: 'Every story deserves to be felt.', privacy: 'Privacy', support: 'Support', creator: 'Creators' },
    series: {
      back: 'Back to the library',
      episodes: '{n} episodes',
      country: { CN: 'China', KR: 'Korea', TW: 'Taiwan', HK: 'Hong Kong', TH: 'Thailand', JP: 'Japan', US: 'United States' },
      preview: 'Preview episode 1',
      comingTitle: 'Coming to the app',
      comingText: 'This series has no playable episode yet. When it launches you can watch episode one here; the full series lives in the app.',
      appCta: 'App coming soon',
      synopsis: 'Synopsis',
      noSynopsis: 'A synopsis is on its way.',
      more: 'More like this',
      meta: { episodes: 'Episodes', country: 'Country', genre: 'Genre', year: 'Year' },
      lang: 'Language',
    },
    player: {
      label: 'Episode 1 preview',
      ended: 'End of episode one',
      endedText: 'The full series is in the Hero Drama app.',
      endedCta: 'App coming soon',
      close: 'Close',
      loading: 'Loading…',
      error: 'This video cannot play right now.',
    },
    modal: {
      plus: { title: 'Hero Drama Plus', text: 'Membership launches with the app. Prices and benefits are set in the app.' },
      creator: { title: 'Creator studio', text: 'Creator submissions open with the app. Until then, reach us through the official pages.' },
      join: { title: 'Join Hero Drama', text: 'The app is coming soon to Google Play and the App Store. Sign-up opens then.' },
      soon: { title: 'Coming soon', text: 'The full series lives in the Hero Drama app. This button will open it once the app is live.' },
    },
    cms: { updated: 'Last updated' },
    notFound: { title: 'Page not found', text: 'There is nothing at this address.', cta: 'Back to home' },
  },
};

const LOCALES = ['zh', 'en'];
const DEFAULT_LOCALE = 'zh';

function isPlain(v) { return v && typeof v === 'object' && !Array.isArray(v); }

/** Deep merge, so an override can replace one nested line without losing the rest. */
function merge(base, extra) {
  if (!isPlain(extra)) return extra === undefined ? base : extra;
  const out = Array.isArray(base) ? base.slice() : { ...base };
  for (const [k, v] of Object.entries(extra)) {
    out[k] = isPlain(v) && isPlain(out[k]) ? merge(out[k], v) : v;
  }
  return out;
}

/**
 * The copy for one locale: defaults, overlaid with whatever the dashboard saved
 * under web_site.<locale>.
 */
function copyFor(locale, overrides) {
  const loc = LOCALES.includes(locale) ? locale : DEFAULT_LOCALE;
  const base = DEFAULT_COPY[loc];
  const extra = overrides && isPlain(overrides[loc]) ? overrides[loc] : null;
  return extra ? merge(base, extra) : base;
}

module.exports = { DEFAULT_COPY, LOCALES, DEFAULT_LOCALE, copyFor, merge };
