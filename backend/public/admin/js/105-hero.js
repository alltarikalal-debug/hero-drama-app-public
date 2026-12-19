'use strict';
/* ---------- Hero settings (hero_json) ---------- */
const HERO_SCHEMA = [
  ['Social links', [['social.facebook','Facebook page URL','text','https://www.facebook.com/profile.php?id=1340333599167943'],['social.instagram','Instagram URL','text','https://www.instagram.com/heroapp2026/']]],
  ['Sign-in options (what the login screen shows)', [
    ['login.guestEnabled','Continue as Guest','bool',true],
    ['login.emailEnabled','Email and password','bool',true],
    ['login.googleEnabled','Google','bool',true],
    ['login.appleEnabled','Apple (needs an Apple Services ID)','bool',false],
    ['login.wechatEnabled','WeChat (needs an app id)','bool',false],
    ['login.qqEnabled','QQ (needs an app id)','bool',false],
    ['login.weiboEnabled','Weibo (needs an app key)','bool',false],
    ['login.douyinEnabled','Douyin (needs a client key)','bool',false]]],
  ['Login provider keys (public app ids; secrets stay in server env)', [
    ['login.wechatAppId','WeChat app id','text',''],
    ['login.qqAppId','QQ app id','text',''],
    ['login.weiboAppId','Weibo app key','text',''],
    ['login.douyinAppId','Douyin client key','text','']]],
  ['Episode unlocking', [
    ['unlock.freeEpisodes','Free episodes per series','int',3],
    ['unlock.sequential','Strict sequential unlock (episode n needs n-1)','bool',true],
    ['unlock.ladder','Price of each paid episode, in order. After the list ends the last price repeats. 45,45,45,60,60,60,45 is his ladder: the first three paid episodes cost 45, the next three 60, and everything after that 45','prices','45,45,45,60,60,60,45']]],
  ['Ads', [
    ['ads.fromEpisode','First episode that can show an interstitial','int',3],
    ['ads.placement','Interstitial placement: mid (random moment) or break (end of episode)','text','mid'],
    ['ads.rewardedCoins','Coins per rewarded ad (overrides Economy tab)','int',20],['ads.rewardedDailyAds','Rewarded ads per day (overrides Economy tab)','int',5],['ads.bannerUnit','AdMob banner unit id (empty = no banner)','text',''],['ads.interstitialUnit','AdMob interstitial unit id','text',''],['ads.rewardedUnit','AdMob rewarded unit id','text','']]],
  ['Search (Chinese titles, sorting, suggestions)', [
    ['search.defaultSort','Default sort: relevance | newest | rating | views','text','relevance'],
    ['search.enabledSorts','Sort buttons shown in the app (comma separated)','text','relevance, newest, rating, views'],
    ['search.suggestionsEnabled','Show suggestion chips while typing','bool',true],
    ['search.maxSuggestions','Maximum suggestions','int',6]]],
  ['Network states (what the viewer reads when a request fails)', [
    ['network.offlineTitle','No connection: title','text','No internet connection'],
    ['network.offlineBody','No connection: message','text','Check your connection, then tap Retry. Your coins and progress are safe.'],
    ['network.slowTitle','Slow connection: title','text','Slow connection'],
    ['network.slowBody','Slow connection: message','text','This is taking too long. Try again where the signal is better.'],
    ['network.serverTitle','Server problem: title','text','We could not load this'],
    ['network.serverBody','Server problem: message','text','Something went wrong on our side. Try again in a moment.'],
    ['network.retryLabel','Retry button label','text','Retry'],
    ['network.slowSeconds','Seconds before a request is reported as slow','int',8]]],
  ['Paywall honesty (nothing is shown unless you set it here)', [
    ['paywall.offerEndsAt','Real offer end, ISO-8601 (e.g. 2026-12-05T23:59:00Z). Empty = no countdown at all','text',''],
    ['paywall.socialProof','Social proof line on the paywall. Empty = hidden (never a made-up stat)','text','']]],
  ['Subscription (free = coins + ads; paid = ...)', [
    ['subscription.noAds','VIP: no ads','bool',true],['subscription.unlockAll','VIP: every episode unlocked','bool',true],
    ['subscription.hdQuality','VIP: higher quality','bool',true],['subscription.bonusCoinsMultiplier','VIP: bonus coins','bool',true],['subscription.vipOnly','VIP-only content exists (lets the paywall list the VIP-only perk; switch on only once series are flagged VIP-only)','bool',false]]],
  ['Snake game', [
    ['snake.enabled','Games enabled (Snake, Match-3, Arena)','bool',true],
    ['snake.pointsPerCoin','Points per coin (all games)','int',15],
    ['snake.dailyCapCoins','Daily coin cap, shared by all games','int',120],
    ['snake.resetHour','Daily reset hour (0-23)','int',0]]],
  ['World picker', [['worlds.classicOnTop','Classic shown alone above the worlds','bool',true]]],
  ['Poster bubbles', [
    ['bubbles.checkSeconds','Bubble roll interval (seconds, 5-600)','int',15]]],
  ['Browsing image ad (picture ad on Home)', [['ads.imageMaxPerSession','Image ads per app session (1-5)','int',1],['ads.imageMinGapMinutes','Minutes between two image ads (1-1440)','int',10]]],
  ['Lantern', [['rewards.lanternCoinsPerDay','Lantern coins per day (server and app)','int',5]]],
  ['Weather (visual)', [['weather.art','Storm art: pack (layered lightning) or drawn','text','pack'],['weather.clouds.art','Cloud art: pack, drawn or muse','text','pack'],['weather.clouds.count','Clouds drifting at once (1-4)','int',3],['weather.fog.enabled','Fog layer under the clouds','bool',false],['weather.force','Force a weather kind for testing (rain, storm, clouds, snow, petals, sparks). Empty = by world','text','']]],
  ['Companion pack (the five animated characters)', [['characters.pack.enabled','Show the pack characters','bool',true],['characters.pack.character','Which character is shown (thunder, viper, frost, blaze, luna)','text','thunder'],['companions.bust','Bust portraits','bool',true]]],
  ['Share', [['share.baseUrl','Share link base URL','text','https://www.herodramaapp.com'],['share.text','Share message','text','Watch this on HERO Drama']]],
  ['Push notification types', [['push.appId','OneSignal app id (empty = use Settings tab)','text',''],['push.newEpisode','New episode in a followed series','bool',true],['push.streakReminder','Streak reminder','bool',true],['push.coinsReady','Coins ready','bool',true]]],
  ['Arena (九州擂台) — switch and rules', [
    ['arena.enabled','Arena on (off removes its Discover row and screens)','bool',true],
    ['arena.roundsPerDay','Challenge rounds per player per day','int',3],
    ['arena.episodesPerRound','Episodes a round is made of (1-20)','int',3],
    ['arena.episodeMinutes','Minutes of a typical episode, used to price a round (1-240)','int',2],
    ['arena.pointsPerWatchMinute','Power per watch minute','int',1],
    ['arena.pointsPerEpisode','Power per finished episode','int',10],
    ['arena.pointsPerStreakDay','Power per streak day','int',5],
    ['arena.peakHourStart','Peak window start hour (0-23)','int',19],
    ['arena.peakHourEnd','Peak window end hour (0-24, equal = off)','int',22],
    ['arena.peakMultiplier','Power multiplier inside the peak window','int',2],
    ['arena.emotes','Emote strip phrases, comma separated (max 6)','list','Go!, Great, Respect']]],
  ['Arena — modes and seasons', [
    ['arena.modes.challenge','Challenge rounds (擂台赛)','bool',true],
    ['arena.modes.ladder','Season ladder (天梯)','bool',true],
    ['arena.modes.groups','Watch groups (茶馆)','bool',true],
    ['arena.schoolStandings','School standings: ranks or lobby','text','ranks'],
    ['arena.seasonWeeks','Weeks per season','int',4],
    ['arena.resetWeekday','Reset weekday (1 = Monday)','int',1],
    ['arena.groupsMax','Group memberships per player','int',1],
    ['arena.groupGoalEpisodes','Weekly group goal in episodes','int',500],
    ['arena.demoPlayers','Seeded demo players','int',60],
    ['arena.tasteQuiz','Taste quiz on first Arena run','bool',true]]],
  ['Arena — names (empty falls back to the built-in name)', [
    ['arena.fighters.thunder','Thunder (惊雷)','text','惊雷'],
    ['arena.fighters.viper','Viper (竹影)','text','竹影'],
    ['arena.fighters.frost','Frost (寒霜)','text','寒霜'],
    ['arena.fighters.blaze','Blaze (烈焰)','text','烈焰'],
    ['arena.fighters.luna','Luna (月华)','text','月华']]],
  ['Arena - scoring, duels and sessions', [
    ['arena.cheerPower','Power per cheer sent','int',0],
    ['arena.cheersPerRound','Cheers allowed per round','int',3],
    ['arena.comebackMultiplierPct','Comeback multiplier (%)','int',125],
    ['arena.comebackThresholdPct','Comeback threshold (% behind)','int',25],
    ['arena.completionBonusMaxSec','Completion bonus: longest counted watch (sec)','int',90],
    ['arena.completionBonusMinSec','Completion bonus: shortest counted watch (sec)','int',20],
    ['arena.completionBonusPct','Completion bonus (% of the episode)','int',50],
    ['arena.dailyPowerCap','Daily power cap per player','int',180],
    ['arena.pointsPerSessionWp','Watch-party power per session','int',2],
    ['arena.roundPowerCap','Power cap inside one round','int',60],
    ['arena.sessionPowerCap','Power cap inside one session','int',20],
    ['arena.streakMinViews','Minimum views that keep a streak','int',5],
    ['arena.viewsPerRoundCap','Views counted per round','int',8],
    ['arena.wpPerMinute','Watch-party power per minute','int',1]]],
  ['Arena - visuals', [
    ['arenaVisuals.backdrop','Arena backdrop art','bool',true],
    ['arenaVisuals.sigils','Arena sigils','bool',true]]],
  ['Coin thief and coin day', [
    ['thief.comebackPercent','Comeback boost after a robbery (%)','int',25],
    ['thief.completePercent','Share of an episode that counts as complete (%)','int',85],
    ['thief.consolation','Consolation coins when robbed','int',20],
    ['thief.dormantDays','Days inactive before the thief may visit','int',3],
    ['thief.enabled','Coin thief on','bool',true],
    ['thief.episodesNeeded','Episodes needed to protect the pot','int',3],
    ['thief.freeVisits','Free visits per player','int',2],
    ['thief.minToSteal','Minimum pot before a steal','int',20],
    ['thief.spawnFromHour','Thief window start hour (0-23)','int',18],
    ['thief.spawnToHour','Thief window end hour (0-24)','int',22],
    ['thief.startDay','Day the thief first appears','int',3],
    ['thief.reward','Coins awarded when the pot is protected','int',50],
    ['thief.stealCap','Maximum coins stolen per visit','int',300],
    ['thief.stealPercent','Share of the pot stolen (%)','int',50],
    ['thief.warnMinutes','Warning minutes before a visit','int',60],
    ['thief.windowMinutes','Minutes the pot stays open','int',120],
    ['coins.resetHour','Coin day reset hour (0-23)','int',0],
    ['coins.dailyCeiling','Daily coin ceiling, all sources together (100-100000). 2400 is his number; the app keeps 2400 if this is unset','int',2400],
    ['coins.sources.arena.dailyCap','Arena: coins per day (0 = the daily ceiling is the only limit)','int',0],
    ['coins.sources.arena.maxUnits','Arena: units per day (0 = no unit cap)','int',0],
    ['coins.sources.arena.coinsPerWatchMinute','Arena coins per watched minute (the rate the coin ceiling multiplies)','int',20],
    ['coins.sources.arena.coinsPerEpisode','Arena coins for a finished episode','int',40],
    ['coins.sources.arena.averageEpisodeSeconds','Arena: average episode length in seconds','int',76]]],
  ['Coin sources - the other four (what each can pay in a day)', [
    ['coins.sources.bubble.dailyCap','Bubbles: coins per day','int',400],
    ['coins.sources.bubble.maxUnits','Bubbles: units per day','int',4],
    ['coins.sources.thief.dailyCap','Coin thief: coins per day','int',300],
    ['coins.sources.thief.maxUnits','Coin thief: units per day','int',0],
    ['coins.sources.mission.dailyCap','Missions: coins per day','int',400],
    ['coins.sources.mission.maxUnits','Missions: units per day','int',12],
    ['coins.sources.games.dailyCap','Games: coins per day','int',120],
    ['coins.sources.games.maxUnits','Games: units per day','int',0]]],
];
let HERO_BOUNDS = {}; // filled from GET /admin/settings .heroBounds (generated: backend/src/hero_bounds.js)
function heroGet(o, path) { return path.split('.').reduce((a, k) => (a && a[k] !== undefined ? a[k] : undefined), o); }
function heroSet(o, path, v) { const ks = path.split('.'); let a = o; ks.slice(0, -1).forEach((k) => { a[k] = a[k] || {}; a = a[k]; }); a[ks[ks.length - 1]] = v; }
async function loadHero() {
  get('/wiring').then((w) => { $('hero_wiring').textContent = 'API wired to app ' + w.appVersion + '\nToday: ' + JSON.stringify(w.counters) + '\n\nEffective hero config (stored value over app default):\n' + JSON.stringify(w.effective, null, 1); }).catch((e) => { $('hero_wiring').textContent = 'Unavailable: ' + e.message; });
  const sres = await get('/settings'); const st = sres.settings;
  // One bounds table: the server serves the generated backend/src/hero_bounds.js, so this page
  // checks a field against exactly the range the write path enforces. A copy kept here would
  // drift, and the copy the owner reads would be the wrong one.
  HERO_BOUNDS = sres.heroBounds || {};
  let o = {}; try { o = JSON.parse(st.hero_json || '{}'); } catch (e) { o = {}; }
  $('coin_ceiling').textContent = 'Daily coin ceiling: 2,400 coins a day, fixed in the app at hero_config.dart:635 and enforced at mock_api.dart:306. No field on this tab moves it: the arena coins-a-minute rate changes how fast coins accrue, not the ceiling.';
  $('arena_power_note').textContent = 'Round power is not a stored cap: a round yields episodesPerRound x (episodeMinutes + the completion bonus) at one power a minute, so 3 x (2 + 1.5) = 10.5 by default (hero_config.dart:464), and the opponent is a fraction of that. arena.powerCeiling and arena.roundMinutes are both gone: the opponent is sized from the round the app plays, and no app or server code reads either key. Duel scoring is not on this tab either: the settle scores the round the way the ladder does, from watch minutes and finished episodes, and pays coins at the Arena rates (coins.sources.arena).';
  $('hero_form').innerHTML = HERO_SCHEMA.map(([title, fields]) => '<h3>' + title + '</h3><div style="display:grid;gap:10px;grid-template-columns:1fr 1fr">' + fields.map(([path, label, type, dflt]) => {
    let v = heroGet(o, path);
    // prices: an ordered list of coin prices per paid episode. Older rows are
    // {upToPct, price} objects; read their prices in order so a dashboard that
    // was never touched still shows a ladder instead of a blank field.
    if (type === 'prices' && Array.isArray(v)) v = v.map((x) => (x && typeof x === 'object' ? x.price : x)).join(', ');
    if (type === 'list' && Array.isArray(v)) v = v.join(', ');
    const id = 'hero__' + path.replace(/\./g, '__');
    if (type === 'bool') return '<div><label>' + label + '</label><select id="' + id + '" data-type="bool"><option value="">default (' + (dflt ? 'on' : 'off') + ')</option><option value="1"' + (v === true ? ' selected' : '') + '>on</option><option value="0"' + (v === false ? ' selected' : '') + '>off</option></select></div>';
    return '<div' + (type === 'prices' || path.indexOf('.facebook') > 0 || path.indexOf('.instagram') > 0 ? ' style="grid-column:1/3"' : '') + '><label>' + label + '</label><input id="' + id + '" data-type="' + type + '" placeholder="' + String(dflt) + '" value="' + (v === undefined ? '' : String(v).replace(/"/g, '&quot;')) + '"></div>';
  }).join('') + '</div>').join('');
  // Mark stored values the app will not use, before the owner touches anything: the all-or-nothing refusal below would otherwise be the first he hears of them.
  const oor = [];
  HERO_SCHEMA.forEach(([t, fields]) => fields.forEach(([path, , type]) => {
    if (type !== 'int') return;
    const el = $('hero__' + path.replace(/\./g, '__')); if (!el) return;
    const raw = el.value.trim(); if (raw === '') return;
    const bd = HERO_BOUNDS[path]; const n = Number(raw);
    if (bd && (n < bd.min || n > bd.max)) { el.classList.add('field-err'); oor.push(path + ' is ' + raw + ', allowed ' + bd.min + ' to ' + bd.max); }
  }));
  if ($('hero_warn')) $('hero_warn').textContent = oor.length ? oor.length + ' stored value' + (oor.length > 1 ? 's are' : ' is') + ' outside the range the app uses, marked in red: ' + oor.slice(0, 3).join('; ') + (oor.length > 3 ? '; and ' + (oor.length - 3) + ' more' : '') : '';
}
$('hero_save').addEventListener('click', async () => {
  // Start from what is stored so keys this form does not show (anything the app reads that is set elsewhere) are never wiped; an emptied field is removed so the app default applies again.
  let o = {}; try { o = JSON.parse(((await get('/settings')).settings || {}).hero_json || '{}') || {}; } catch (e) { o = {}; }
  const heroDel = (path) => { const ks = path.split('.'); let a = o; for (const k of ks.slice(0, -1)) { if (!a || typeof a[k] !== 'object') return; a = a[k]; } if (a) delete a[ks[ks.length - 1]]; };
  // Refuse before writing: an int field must be a whole number, and inside the range the value is actually honoured in. Bounds come from the server's own override where one exists, otherwise from the clamp in hero_config.dart; ads.rewardedDailyAds is an override case (the server stores 0-100, the app only clamps at 1000), so the two numbers differ on purpose and must not be 'fixed' to match each other.
  const bad = [];
  HERO_SCHEMA.forEach(([t, fields]) => fields.forEach(([path, , type]) => {
    if (type !== 'int') return;
    const el = $('hero__' + path.replace(/\./g, '__')); if (!el) return;
    const raw = el.value.trim(); el.classList.remove('field-err'); if (raw === '') return;
    if (!/^-?\d+$/.test(raw) || !Number.isSafeInteger(Number(raw))) { bad.push({ path, msg: 'must be a whole number' }); el.classList.add('field-err'); return; }
    const bd = HERO_BOUNDS[path]; const n = Number(raw);
    if (bd && (n < bd.min || n > bd.max)) { bad.push({ path, msg: 'must be between ' + bd.min + ' and ' + bd.max }); el.classList.add('field-err'); }
  }));
  if (bad.length) {
    $('hero_msg').textContent = 'Not saved: ' + bad.slice(0, 3).map((b) => b.path + ' ' + b.msg).join('; ') + (bad.length > 3 ? '; and ' + (bad.length - 3) + ' more' : '');
    $('hero_msg').style.color = 'var(--danger)';
    const firstEl = $('hero__' + bad[0].path.replace(/\./g, '__')); if (firstEl && firstEl.scrollIntoView) firstEl.scrollIntoView({ block: 'center' });
    toast('Hero settings not saved: ' + bad.length + ' field' + (bad.length > 1 ? 's' : '') + ' out of range', true);
    return;
  }
  HERO_SCHEMA.forEach(([t, fields]) => fields.forEach(([path, , type]) => {
    const el = $('hero__' + path.replace(/\./g, '__')); if (!el) return; const raw = el.value.trim(); if (raw === '') { heroDel(path); return; }
    if (type === 'bool') heroSet(o, path, raw === '1');
    else if (type === 'int') heroSet(o, path, parseInt(raw, 10));
    else if (type === 'list') heroSet(o, path, raw.split(',').map((x) => x.trim()).filter(Boolean).slice(0, 6));
    else if (type === 'prices') heroSet(o, path, raw.split(',').map((x) => Number(x.trim())).filter((n) => Number.isFinite(n) && n >= 0));
    else heroSet(o, path, raw);
  }));
  try { await patch('/settings', { hero_json: JSON.stringify(o) }); $('hero_msg').textContent = '✓ Saved. The app picks it up on next launch.'; $('hero_msg').style.color = 'var(--ok)'; toast('Hero settings saved'); }
  catch (err) { $('hero_msg').textContent = 'Failed: ' + err.message; $('hero_msg').style.color = 'var(--danger)'; }
});

/* The screen registers itself: id, the nav label and slot it has always
   had, and the loader the shell calls when the nav entry opens it. */
HD.register({ id: 'hero', title: 'Hero settings', nav: 12, load: loadHero });
