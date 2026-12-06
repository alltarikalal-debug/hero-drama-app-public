'use strict';
// Ranked catalogue search (U4 upgrade wave).
//
// Replaces the old single LIKE '%q%' pass (whose only ranking was
// title > tags > synopsis) with weighted field tiers, pinyin matching for
// Chinese titles, and edit-distance typo tolerance:
//
//   tier 0  exact match on the primary title
//   tier 1  exact match on titleZh / titleEn / titleAr
//   tier 2  prefix match on any title field
//   tier 3  substring match on any title field
//   tier 4  pinyin exact (full syllable string or initials)
//   tier 5  tag match
//   tier 6  pinyin prefix (full string or initials)
//   tier 7  synopsis match
//   tier 8  pinyin substring
//   tier 9  fuzzy title match (edit distance within threshold)
//
// Within a tier, relevance ordering falls back to popularity
// (viewCount, then ratingAvg, then ratingCount) instead of raw table
// order, so the best-known match wins ties.
const { pinyinStrings, pinyinInitials } = require('./pinyin');

const TITLE_FIELDS = ['title', 'titleZh', 'titleEn', 'titleAr'];
const SYNOPSIS_FIELDS = ['synopsis', 'synopsisZh', 'synopsisAr'];

// Lowercase, trim, collapse internal whitespace, and drop punctuation
// that carries no search meaning. Han characters are kept as-is.
function normalizeText(v) {
  return String(v || '')
    .toLowerCase()
    .replace(/[，。！？、；：·…—「」『』（）《》〈〉“”‘’]/g, ' ')
    .replace(/[^\p{L}\p{N}]+/gu, ' ')
    .trim()
    .replace(/\s+/g, ' ');
}

// The query reduced to pinyin-comparable form: latin letters and digits
// only, no spaces. Empty when the query carries Han/Arabic script (those
// match directly, not through pinyin).
function pinyinQueryOf(rawQ) {
  if (/[\u4e00-\u9fff]/.test(rawQ)) return '';
  return String(rawQ || '').toLowerCase().replace(/[^a-z0-9]/g, '');
}

function hasHan(v) {
  return /[\u4e00-\u9fff]/.test(String(v || ''));
}

// Classic Levenshtein distance with an early-exit cap: returns cap+1 as
// soon as the distance provably exceeds cap.
function levenshtein(a, b, cap) {
  if (a === b) return 0;
  const la = a.length, lb = b.length;
  if (Math.abs(la - lb) > cap) return cap + 1;
  let prev = new Array(lb + 1);
  for (let j = 0; j <= lb; j++) prev[j] = j;
  for (let i = 1; i <= la; i++) {
    const cur = new Array(lb + 1);
    cur[0] = i;
    let rowMin = cur[0];
    for (let j = 1; j <= lb; j++) {
      const cost = a[i - 1] === b[j - 1] ? 0 : 1;
      cur[j] = Math.min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost);
      if (cur[j] < rowMin) rowMin = cur[j];
    }
    if (rowMin > cap) return cap + 1;
    prev = cur;
  }
  return prev[lb];
}

// Typo tolerance budget by query length: short queries get none (too
// noisy), mid queries one edit, long queries two.
function fuzzyBudget(needle) {
  const n = needle.replace(/ /g, '').length;
  if (n < 4) return 0;
  if (n <= 6) return 1;
  return 2;
}

// Does any title field of s fuzzy-match the needle within budget?
// Compares the whole normalized title and each whitespace token.
function fuzzyTitleHit(s, needle, budget) {
  if (!budget) return false;
  const flat = needle.replace(/ /g, '');
  for (const f of TITLE_FIELDS) {
    const t = normalizeText(s[f]);
    if (!t) continue;
    const tFlat = t.replace(/ /g, '');
    if (levenshtein(flat, tFlat, budget) <= budget) return true;
    for (const tok of t.split(' ')) {
      if (tok.length >= 3 && levenshtein(flat, tok, budget) <= budget) return true;
    }
    // Token-set match: every query token matches some title token exactly
    // or within budget — catches one garbled word inside a phrase query
    // ("dominerng ceo" -> "Domineering CEO ...").
    const qToks = needle.split(' ').filter((x) => x.length >= 2);
    if (qToks.length > 1) {
      const tToks = t.split(' ').filter((x) => x.length >= 2);
      const allHit = qToks.every((qt) => tToks.some((tt) =>
        tt === qt || (qt.length >= 4 && levenshtein(qt, tt, budget) <= budget)));
      if (allHit) return true;
    }
    // Han titles have no spaces: also compare fixed windows so a typo in
    // the middle of a long title still lands.
    if (hasHan(tFlat) && tFlat.length > flat.length) {
      for (let i = 0; i + flat.length <= tFlat.length; i++) {
        if (levenshtein(flat, tFlat.slice(i, i + flat.length), budget) <= budget) return true;
      }
    }
  }
  return false;
}

// Pinyin match strength for one series row against the pinyin query:
// 'exact' | 'prefix' | 'substring' | null.
function pinyinHit(s, pq) {
  if (!pq) return null;
  let best = null;
  for (const f of ['titleZh', 'title']) {
    const t = s[f];
    if (!t || !hasHan(t)) continue;
    for (const ps of pinyinStrings(t)) {
      if (ps === pq) return 'exact';
      if (ps.startsWith(pq)) best = 'prefix';
      else if (!best && ps.includes(pq)) best = 'substring';
    }
    const ini = pinyinInitials(t);
    if (ini === pq) return 'exact';
    if (ini.length > 1 && ini.startsWith(pq) && pq.length >= 2) {
      if (best !== 'prefix') best = 'prefix';
    }
  }
  return best;
}

// The ranking tier of a series for this query, or -1 when it does not
// match at all. needle is the normalized query, pq its pinyin form.
function tierOf(s, needle, pq) {
  if (!needle) return -1; // C1 repair: an empty needle matches NOTHING.
  // It used to return 0 ("browse"), so a query of pure LIKE wildcards
  // (q=%) — which normalizeText reduces to '' — scored every series in
  // the catalogue as a tier-0 exact match. Catalogue browse (genuinely
  // no query) is the caller's case; it never reaches tierOf with an
  // empty needle.
  const titles = TITLE_FIELDS.map((f) => normalizeText(s[f]));
  if (titles[0] && titles[0] === needle) return 0;
  for (let i = 1; i < titles.length; i++) {
    if (titles[i] && titles[i] === needle) return 1;
  }
  for (const t of titles) if (t && t.startsWith(needle)) return 2;
  for (const t of titles) if (t && t.includes(needle)) return 3;
  const ph = pinyinHit(s, pq);
  if (ph === 'exact') return 4;
  let tags = [];
  try { tags = JSON.parse(s.tags || '[]'); } catch { tags = []; }
  if ((Array.isArray(tags) && tags.some((t) => normalizeText(t).includes(needle))) ||
      normalizeText(s.tags).includes(needle)) return 5;
  if (ph === 'prefix') return 6;
  for (const f of SYNOPSIS_FIELDS) {
    if (normalizeText(s[f]).includes(needle)) return 7;
  }
  if (ph === 'substring') return 8;
  if (fuzzyTitleHit(s, needle, fuzzyBudget(needle))) return 9;
  return -1;
}

const num = (v) => (typeof v === 'number' && isFinite(v) ? v : 0);

// Relevance comparator over precomputed tiers: tier first, then
// popularity. Stable for exact ties (Array.prototype.sort is stable).
function compareRelevance(ta, tb, a, b) {
  if (ta !== tb) return ta - tb;
  return (num(b.viewCount) - num(a.viewCount)) ||
         (num(b.ratingAvg) - num(a.ratingAvg)) ||
         (num(b.ratingCount) - num(a.ratingCount));
}

module.exports = {
  TITLE_FIELDS,
  normalizeText,
  pinyinQueryOf,
  levenshtein,
  fuzzyBudget,
  fuzzyTitleHit,
  pinyinHit,
  tierOf,
  compareRelevance,
};
