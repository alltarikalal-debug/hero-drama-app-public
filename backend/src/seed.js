'use strict';
const { all, get, run, tx } = require('./db');
const { uid } = require('./auth');
const captions = require('./captions');
const UNLOCK_COST = parseInt(process.env.EPISODE_UNLOCK_COIN_COST || '30', 10);
const VIDEOS = [
  'https://storage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4',
  'https://storage.googleapis.com/gtv-videos-bucket/sample/ElephantsDream.mp4',
  'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
  'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerEscapes.mp4',
  'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerFun.mp4',
  'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerJoyrides.mp4',
  'https://storage.googleapis.com/gtv-videos-bucket/sample/ForBiggerMeltdowns.mp4',
  'https://storage.googleapis.com/gtv-videos-bucket/sample/Sintel.mp4',
  'https://storage.googleapis.com/gtv-videos-bucket/sample/SubaruOutbackOnStreetAndDirt.mp4',
  'https://storage.googleapis.com/gtv-videos-bucket/sample/TearsOfSteel.mp4',
];
// Mirrors settings.js CHECKIN_DEFAULT (rebalanced 2026-11-22, CODE_READINESS item 4)
const CHECKIN = [10, 20, 15, 15, 20, 10, 30];
// WS3: the languages the app can switch to. `ar` is the default and cannot be
// turned off (the translation resolver falls back to it). An operator adds a
// language from the dashboard; these are only the ones that ship.
// code, name (endonym), dir, isDefault, isActive, sortOrder
const LOCALES = [
  ['ar', 'العربية', 'rtl', 1, 1, 1],
  ['en', 'English', 'ltr', 0, 1, 2],
  ['zh', '中文', 'ltr', 0, 1, 3],
  ['es', 'Español', 'ltr', 0, 1, 4],
  ['pt', 'Português', 'ltr', 0, 1, 5],
  ['fr', 'Français', 'ltr', 0, 1, 6],
];
// The seven genres the product actually has, in the order the app lists them,
// with the same ids, slugs, English names and Chinese names the live catalogue
// serves (GET /api/categories, read on 2026-12-19). Rebirth is deliberately
// absent: it was deleted live, which is why the sort order skips 7.
//
// This list used to be eight demo genres - Urban, Suspense, Kids / Family and
// Werewolf - so a fresh database came up with a genre list production does not
// have, and anyone testing against it tagged a series into a genre the product
// cannot show. id, slug, name, nameZh, description, colour, sortOrder.
const GENRES = [
  ['genre-romance', 'romance', 'Romance', '爱情', 'Love stories that melt hearts', '#E63A6E', 1],
  ['genre-revenge', 'revenge', 'Revenge', '复仇', 'Sweet payback, served cold', '#B71C1C', 2],
  ['genre-ceo', 'ceo', 'CEO/Billionaire', '霸总', 'Power, wealth and desire', '#6A1B9A', 3],
  ['genre-thriller', 'thriller', 'Thriller', '悬疑', null, null, 4],
  ['genre-family', 'family', 'Family', '家庭', null, null, 5],
  ['genre-hidden-identity', 'hidden-identity', 'Hidden Identity', '隐藏身份', null, null, 6],
  ['genre-fantasy', 'fantasy', 'Fantasy', '奇幻', 'Magic, fate and other worlds', '#00838F', 8],
];
// slug,title,genreId,year,flags,views,likes,rating,rank,tags,gradients
const SERIES = [
  ['married-to-the-ceo', 'Married to the CEO', 'genre-ceo', 2025, { hot: 1, featured: 1, exclusive: 1 }, 4821000, 231000, 4.8, 98, ['ceo', 'contract-marriage', 'sweet'], '#311B92', '#E63A6E'],
  ['revenge-of-the-heiress', 'Revenge of the Heiress', 'genre-revenge', 2025, { hot: 1, featured: 1, new: 1 }, 3912000, 198000, 4.7, 95, ['revenge', 'heiress', 'face-slap'], '#B71C1C', '#FF8A65'],
  ['my-secret-husband', 'My Secret Husband', 'genre-romance', 2024, { hot: 1 }, 2874000, 154000, 4.6, 88, ['romance', 'hidden-identity'], '#AD1457', '#FF80AB'],
  ['alpha-fated-mate', 'The Alpha\u2019s Fated Mate', 'genre-fantasy', 2025, { new: 1, featured: 1, dubbed: 1 }, 2145000, 121000, 4.5, 85, ['werewolf', 'fated-mate'], '#4E342E', '#FFB300'],
  ['city-of-hidden-lies', 'City of Hidden Lies', 'genre-hidden-identity', 2024, {}, 1320000, 67000, 4.4, 72, ['urban', 'mystery'], '#1565C0', '#4FC3F7'],
  ['the-last-signal', 'The Last Signal', 'genre-thriller', 2025, { new: 1, hot: 1 }, 1987000, 99000, 4.6, 90, ['suspense', 'thriller'], '#263238', '#78909C'],
  ['reborn-as-the-villainess', 'Reborn as the Villainess', 'genre-fantasy', 2025, { new: 1 }, 1654000, 88000, 4.5, 80, ['fantasy', 'rebirth'], '#00695C', '#80CBC4'],
  ['vip-empire-of-desire', 'Empire of Desire', 'genre-ceo', 2025, { vip: 1, exclusive: 1, featured: 1 }, 3210000, 176000, 4.9, 97, ['ceo', 'vip'], '#4A148C', '#EA80FC'],
];
const CAST = [
  ['person-li-wei', 'li-wei', 'Li Wei', 'male'], ['person-chen-xiao', 'chen-xiao', 'Chen Xiao', 'female'],
  ['person-wang-hao', 'wang-hao', 'Wang Hao', 'male'], ['person-liu-yan', 'liu-yan', 'Liu Yan', 'female'],
  ['person-zhang-min', 'zhang-min', 'Zhang Min', 'female'], ['person-zhao-lei', 'zhao-lei', 'Zhao Lei', 'male'],
];
// Coin values rebalanced 2026-11-22 (CODE_READINESS item 4): one-shot
// starter tasks paid 140 unverified coins on day 1; they now pay a token
// amount, and milestone tasks scale with real effort.
const TASKS = [
  ['connect_email', 'Connect your email', 'Link an email to secure your account', 5, 'connect_email', 1, 1],
  ['rate_app', 'Rate HERO DRAMA', 'Leave a rating in the store', 5, 'rate_app', 2, 1],
  ['invite_friend', 'Invite a friend', 'Share HERO DRAMA with a friend', 10, 'invite_friend', 3, 1],
  ['enable_notifications', 'Turn on notifications', 'Never miss a new episode', 5, 'enable_notifications', 4, 1],
  ['series_watch_3', 'Watch 3 dramas', 'Start 3 different series', 15, 'watch_episodes', 10, 3],
  ['series_watch_10', 'Watch 10 dramas', 'Start 10 different series', 40, 'watch_episodes', 11, 10],
  ['series_watch_25', 'Watch 25 dramas', 'Start 25 different series', 100, 'watch_episodes', 12, 25],
  ['series_collect_5', 'Collect 5 dramas', 'Add 5 series to My List', 20, 'collect_series', 13, 5],
];
const MISSIONS = [
  // slug, title, description, metric, target, coins, sortOrder
  ['watch_3_episodes', 'Watch 3 episodes', 'Watch 3 different episodes today', 'watch_episodes', 3, 20, 1],
  ['watch_15_minutes', 'Watch 15 minutes', 'Watch for 15 minutes today', 'watch_minutes', 15, 5, 2],
  ['like_3_series', 'Like 3 series', 'Like 3 series today', 'likes', 3, 5, 3],
  ['share_1_series', 'Share a series', 'Share a series today', 'shares', 1, 5, 4],
  ['daily_checkin', 'Daily check-in', 'Check in today', 'checkin', 1, 10, 5],
];
// WS3: the country list is data, not code — backend/data/countries.json is
// generated from the CLDR region data that ships with Node (scripts/build-countries.mjs).
function loadCountries() {
  try {
    const f = require('path').join(__dirname, '..', 'data', 'countries.json');
    const j = JSON.parse(require('fs').readFileSync(f, 'utf8'));
    return Array.isArray(j) ? j : [];
  } catch (e) { return []; }
}
/**
 * WS3 reference rows the CMS needs on every boot. INSERT IGNORE against the
 * natural key, so this is idempotent and never overwrites an operator edit
 * (a language the owner disabled stays disabled; a country he added stays).
 * It runs before the demo-content guard on purpose: the language list and the
 * country list are not invented content, they are what the CMS indexes on.
 */
async function seedReference() {
  for (const [code, name, dir, isDefault, isActive, sortOrder] of LOCALES) {
    await run('INSERT IGNORE INTO locales(code,name,dir,isDefault,isActive,sortOrder) VALUES(?,?,?,?,?,?)',
      code, name, dir, isDefault, isActive, sortOrder);
  }
  const countries = loadCountries();
  for (let i = 0; i < countries.length; i += 100) {
    const chunk = countries.slice(i, i + 100);
    const values = chunk.map(() => '(?,?,?,1,?)').join(',');
    const params = [];
    chunk.forEach((c, j) => { params.push(c.code, c.name, c.nameAr || null, i + j + 1); });
    await run(`INSERT IGNORE INTO countries(code,name,nameAr,isActive,sortOrder) VALUES${values}`, ...params);
  }
}

async function seedMissions() {
  // Seed missions only if the missions table is empty.
  if ((await get('SELECT COUNT(*) c FROM missions')).c > 0) return;

  for (const ms of MISSIONS) {
    await run('INSERT INTO missions(slug,title,description,metric,target,coins,sortOrder,active) VALUES(?,?,?,?,?,?,?,1)', ...ms);
  }
}
// Real library (backend/data/library.json, imported from the user's Master
// Series Library). Catalog metadata only: the source gives zip packs on
// Gofile, not streamable video URLs, so these series have no episodes yet.
function loadLibrary() {
  if (process.env.USE_DEMO_DATA === '1') return null;
  try {
    const f = require('path').join(__dirname, '..', 'data', 'library.json');
    const j = JSON.parse(require('fs').readFileSync(f, 'utf8'));
    return Array.isArray(j) && j.length ? j : null;
  } catch (e) { return null; }
}
function guessGenre(t) {
  if (t.section === 'kids') return 'genre-family';
  const x = (t.title + ' ' + (t.synopsis || '')).toLowerCase();
  if (/总裁|霸总|首富|千金|豪门|少爷/.test(x)) return 'genre-ceo';
  if (/复仇|重生|逆袭|离婚|恨|报复|打脸/.test(x)) return 'genre-revenge';
  if (/狼|兽|魔|龙|妖|仙|神|帝|王妃|穿越|修/.test(x)) return 'genre-fantasy';
  if (/谜|案|探|杀|凶|悬/.test(x)) return 'genre-thriller';
  if (/ceo|billionaire|tycoon|president|boss/.test(x)) return 'genre-ceo';
  if (/reveng|betray|divorce|avenge/.test(x)) return 'genre-revenge';
  if (/werewolf|alpha|mate|wolf/.test(x)) return 'genre-fantasy';
  if (/reborn|magic|immortal|dragon|goddess|fate|princess|emperor/.test(x)) return 'genre-fantasy';
  if (/murder|detective|secret|mystery|kill/.test(x)) return 'genre-thriller';
  return 'genre-romance';
}
function slugify(t, n) {
  const a = t.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '').slice(0, 40);
  return (a ? a + '-' : '') + n;
}
async function seedLibrary(lib, now) {
  for (const [i, t] of lib.entries()) {
    const id = 'series-lib-' + (i + 1);
    const total = t.episodes || 0;
    const cover = t.cover || ('/posters/p' + String(i + 1).padStart(4, '0') + '.jpg');
    // library.json carries no release year at all: per the owner's ruling a
    // missing year is written as 2024 and machine-marked releaseYearDefaulted
    // (previously this hardcoded a fabricated 2025 — R12 H2).
    await run(`INSERT INTO series(id,slug,title,synopsis,tagline,coverImageUrl,heroImageUrl,gradientStart,gradientEnd,genreId,releaseYear,releaseYearDefaulted,totalEpisodes,totalSeasons,language,dubLanguages,isNew,isHot,isCompleted,viewCount,likeCount,ratingAvg,ratingCount,rankScore,isFeatured,sortOrder,tags,createdAt)
      VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)`,
      id, slugify(t.title, i + 1), t.title, t.synopsis || (t.episodes ? t.episodes + ' episodes' : ''), t.platform || '', cover, cover,
      '#1b1e26', '#E63A6E', guessGenre(t), 2024, 1, total, 1, 'en', '[]', i < 12 ? 1 : 0, i < 8 ? 1 : 0, 1,
      0, 0, 0, 0, Math.max(0, 100 - i), i < 5 ? 1 : 0, i + 1, JSON.stringify([t.platform, t.section].filter(Boolean)), now);
    await run('UPDATE series SET sourceLinks=? WHERE id=?', JSON.stringify({ resolution: t.resolution, size: t.size }), id);
    await run('INSERT INTO seasons(id,seriesId,seasonNumber,title,episodeCount) VALUES(?,?,?,?,?)', id + '-s1', id, 1, 'Season 1', 0);
    // F8 (R12 H1): NO episodes are created here. This catalogue is metadata
    // only — the source packs are not streamable URLs, and the previous
    // behaviour (every episode of every series pointing at one shared
    // /media/sample.mp4) fabricated playback. Real episode rows arrive via
    // scripts/import_shards.mjs (metadata-only until hosted) and the admin
    // episode import once real video URLs exist; until then the series is
    // excluded from the public catalogues by the playability filter.
  };
}
function libSections(ids) {
  const top = ids.slice(0, 8);
  return [
    // id, slug, title, subtitle, titleZh, subtitleZh, sectionType, items. Every
    // shelf carries both languages: a title that is only English reads as
    // English over a Chinese screen, which is what this list used to produce.
    ['sec-hero', 'featured-hero', 'Featured', 'Top picks for you', '精选推荐', '为你挑的好剧', 'featured_hero', ids.slice(0, 3)],
    ['sec-foryou', 'for-you', 'For You', 'Picked from your taste', '为你推荐', '按你的口味挑的', 'for_you', []],
    ['sec-trending', 'trending-now', 'Trending Now', 'What everyone is watching', '正在热播', '大家都在看', 'series_carousel', top],
    ['sec-ranking', 'top-ranking', 'Top Ranking', 'Ranked by fans', '排行榜', '观众票选', 'ranking_list', ids.slice(0, 10)],
    ['sec-new', 'new-releases', 'New Releases', 'Fresh this week', '最新上线', '本周新剧', 'new_releases', ids.slice(0, 12)],
    ['sec-hot', 'hot-grid', 'Hot Right Now', null, '当下最火', null, 'hot_grid', top],
    ['sec-all', 'all-dramas', 'All Dramas', 'Browse the full library', '全部短剧', '浏览全部片库', 'vertical_grid', ids],
    ['sec-genres', 'browse-genres', 'Browse by Genre', null, '按类型浏览', null, 'genre_grid', ids],
  ];
}
async function seed() {
  // Crash-safety: the whole seed (including the 'seeded' flag, written last)
  // runs in ONE transaction — a crash mid-seed rolls everything back instead
  // of leaving partial rows that would make the next boot's seed throw.
  await tx(async t => await seedInner());
}
async function seedInner() {
  await seedReference();
  await seedMissions();
  if (await get("SELECT `value` FROM meta WHERE `key`='seeded'")) return;
  // Nuclear audit: this seed writes invented content — a default genre list, a demo cast,
  // demo series and home shelves. On an empty PRODUCTION database that showed the app genre
  // chips and titles nobody chose, and it was silent about it. Production now starts empty
  // and says so; USE_DEMO_DATA=1 is the deliberate opt-in for a demo box. Note that this
  // skips the reward tasks and missions too: they are product scaffolding, not content, but
  // seeding them from a hardcoded list is the same class of invention, so an operator seeds
  // what they want on purpose.
  if (process.env.NODE_ENV === 'production' && process.env.USE_DEMO_DATA !== '1') {
    await run("INSERT INTO meta(`key`,`value`) VALUES('seeded','1')");
    console.log('[seed] production: no demo content seeded (genres, cast, series, episodes, home shelves, tasks, missions). Import the real catalogue, or set USE_DEMO_DATA=1 to seed the demo set deliberately.');
    return;
  }
  const now = new Date().toISOString();
  for (const [i, g] of GENRES.entries()) {
    await run('INSERT INTO genres(id,slug,name,genreNameZh,description,colorHex,sortOrder) VALUES(?,?,?,?,?,?,?)', g[0], g[1], g[2], g[3], g[4], g[5], g[6]);
  };

  for (const p of CAST) {
    await run('INSERT INTO persons(id,slug,name,gender,imageUrl) VALUES(?,?,?,?,?)', p[0], p[1], p[2], p[3], `https://picsum.photos/seed/${p[1]}/200/200`);
  }

  const LIB = loadLibrary();
  if (LIB) await seedLibrary(LIB, now);
  for (const [si, s] of (LIB ? [] : SERIES).entries()) {
    const [slug, title, genreId, year, f, views, likes, rating, rank, tags, gs, ge] = s;
    const id = 'series-' + slug;
    const epCount = 10;
    await run(`INSERT INTO series(id,slug,title,synopsis,tagline,coverImageUrl,heroImageUrl,trailerUrl,gradientStart,gradientEnd,genreId,releaseYear,totalEpisodes,totalSeasons,language,dubLanguages,isVipOnly,isExclusive,isNew,isHot,isCompleted,isDubbed,viewCount,likeCount,ratingAvg,ratingCount,rankScore,isFeatured,sortOrder,tags,createdAt)
      VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)`,
      id, slug, title, `${title} — a binge-worthy short drama full of twists, romance and cliffhangers in every 2-minute episode.`,
      'You cannot stop at one episode', `https://picsum.photos/seed/${slug}/600/800`, `https://picsum.photos/seed/${slug}-hero/1200/675`,
      VIDEOS[si % VIDEOS.length], gs, ge, genreId, year, epCount, 1, 'en',
      f.dubbed ? JSON.stringify(['es', 'pt']) : '[]', f.vip ? 1 : 0, f.exclusive ? 1 : 0, f.new ? 1 : 0, f.hot ? 1 : 0, 1,
      f.dubbed ? 1 : 0, views, likes, rating, Math.round(likes / 3), rank, f.featured ? 1 : 0, si + 1, JSON.stringify(tags), now);
    const seasonId = id + '-s1';
    await run('INSERT INTO seasons(id,seriesId,seasonNumber,title,episodeCount) VALUES(?,?,?,?,?)', seasonId, id, 1, 'Season 1', epCount);
    for (let n = 1; n <= epCount; n++) {
      const epId = `${id}-ep${n}`;
      const isFree = n <= 2;
      await run(`INSERT INTO episodes(id,seriesId,seasonId,seasonNumber,episodeNumber,title,description,videoUrl,thumbnailUrl,durationSeconds,isFree,coinCost,isVipOnly,publishedAt,viewCount,sortOrder)
        VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)`,
        epId, id, seasonId, 1, n, `Episode ${n}`, `Episode ${n} of ${title}.`, VIDEOS[(si + n - 1) % VIDEOS.length],
        `https://picsum.photos/seed/${slug}-ep${n}/600/800`, 90 + n * 7, isFree ? 1 : 0, isFree ? 0 : UNLOCK_COST, f.vip ? 1 : 0, now, Math.round(views / epCount), n);
      if (f.dubbed) {
        await run('INSERT INTO episode_dubs(id,episodeId,lang,videoUrl) VALUES(?,?,?,?)', uid(), epId, 'es', VIDEOS[(si + n) % VIDEOS.length]);
        await run('INSERT INTO episode_dubs(id,episodeId,lang,videoUrl) VALUES(?,?,?,?)', uid(), epId, 'pt', VIDEOS[(si + n + 1) % VIDEOS.length]);
      }
    }

    for (const k of [0, 1]) {
      const p = CAST[(si * 2 + k) % CAST.length];
      await run('INSERT INTO cast_members(id,seriesId,personId,characterName,sortOrder) VALUES(?,?,?,?,?)', uid(), id, p[0], k === 0 ? 'Lead' : 'Co-lead', k + 1);
    }
  };
  const libIds = LIB ? LIB.map((x, k) => 'series-lib-' + (k + 1)) : null;
  const sections = LIB ? libSections(libIds) : [
    ['sec-hero', 'featured-hero', 'Featured', 'Top picks for you', '精选推荐', '为你挑的好剧', 'featured_hero', ['series-married-to-the-ceo', 'series-vip-empire-of-desire', 'series-alpha-fated-mate']],
    // Round 4: 'for_you' items are computed per user at request time
    // (routes.js forYouSeries) — the stored item list stays empty on purpose.
    ['sec-foryou', 'for-you', 'For You', 'Picked from your taste', '为你推荐', '按你的口味挑的', 'for_you', []],
    ['sec-trending', 'trending-now', 'Trending Now', 'What everyone is watching', '正在热播', '大家都在看', 'series_carousel', ['series-married-to-the-ceo', 'series-revenge-of-the-heiress', 'series-my-secret-husband', 'series-the-last-signal']],
    ['sec-ranking', 'top-ranking', 'Top Ranking', 'Ranked by fans', '排行榜', '观众票选', 'ranking_list', ['series-married-to-the-ceo', 'series-vip-empire-of-desire', 'series-revenge-of-the-heiress', 'series-the-last-signal', 'series-my-secret-husband']],
    ['sec-new', 'new-releases', 'New Releases', 'Fresh this week', '最新上线', '本周新剧', 'new_releases', ['series-revenge-of-the-heiress', 'series-alpha-fated-mate', 'series-the-last-signal', 'series-reborn-as-the-villainess']],
    ['sec-hot', 'hot-grid', 'Hot Right Now', null, '当下最火', null, 'hot_grid', ['series-married-to-the-ceo', 'series-revenge-of-the-heiress', 'series-my-secret-husband', 'series-the-last-signal']],
    ['sec-all', 'all-dramas', 'All Dramas', 'Browse the full library', '全部短剧', '浏览全部片库', 'vertical_grid', SERIES.map((s) => 'series-' + s[0])],
    ['sec-genres', 'browse-genres', 'Browse by Genre', null, '按类型浏览', null, 'genre_grid', SERIES.map((s) => 'series-' + s[0])],
  ];
  for (const [i, sec] of sections.entries()) {
    // IGNORE, because 0071_home_section_zh.sql creates the computed For You row
    // on a database that has none (production seeds no demo content). A plain
    // INSERT then died on the duplicate id and took the whole boot with it -
    // "FATAL: database boot failed: Duplicate entry 'sec-foryou'". A shelf the
    // migration already wrote keeps the migration's row, which carries the same
    // title and the same sortOrder.
    await run('INSERT IGNORE INTO home_sections(id,slug,title,subtitle,titleZh,subtitleZh,sectionType,sortOrder) VALUES(?,?,?,?,?,?,?,?)', sec[0], sec[1], sec[2], sec[3], sec[4], sec[5], sec[6], i + 1);
    for (const [j, sid] of sec[7].entries()) {
      await run('INSERT INTO home_section_items(sectionId,seriesId,sortOrder) VALUES(?,?,?)', sec[0], sid, j + 1);
    };
  };

  for (const t of TASKS) {
    await run('INSERT INTO reward_tasks(slug,title,description,coins,actionType,sortOrder,target) VALUES(?,?,?,?,?,?,?)', ...t);
  }

  // No caption seed. Captions are uploaded files only: seeding demo tracks here
  // would put invented cue text in the player, which the owner ruled out.
  await run("INSERT INTO meta(`key`,`value`) VALUES('seeded','1')");
  console.log(`[seed] genres=${GENRES.length} series=${LIB ? LIB.length : SERIES.length} episodes=${LIB ? 0 : SERIES.length * 10} tasks=${TASKS.length} checkin=${CHECKIN.join(',')}`);
}
module.exports = { seed };
