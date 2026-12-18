'use strict';
/**
 * The relationship gate, at the point where a series row is created.
 *
 * The owner's rule: the library does not carry series whose story is a
 * same-sex romance. That has to be a database consequence rather than an app
 * filter - a filter in the client is bypassable and invisible from outside, and
 * a row that exists will come back the moment something else renders it.
 *
 * So the gate sits in the two write paths that create or change a series row
 * (POST /admin/series and PATCH /admin/series/:id) and answers one of three
 * things:
 *
 *   reject   the series' own title or tags name a same-sex romance. The row is
 *            not created, the request is refused, and the reason is logged with
 *            the title so the decision is auditable.
 *   review   the signal is weaker - it appears in the synopsis rather than the
 *            title, or the wording is ambiguous. The row IS created, with
 *            isActive=0, which the public catalogue already excludes through
 *            publishSql. A person can look at it and activate it if the gate
 *            guessed wrong. Nothing is silently dropped.
 *   allow    no signal.
 *
 * Deliberately a word list and not a model: a wrong guess here removes
 * someone's work, and a list can be read, argued with and corrected in one
 * place. The list is matched on word boundaries where the word is short enough
 * to appear inside others ("gl" inside "glory"), and as a phrase otherwise.
 *
 * What this does NOT do: it does not look at tags alone to decide. A tag like
 * "romance" says nothing, and a series with a same-sex side character is not a
 * series about that relationship. Only an explicit marker in the title or the
 * tags rejects; anything softer is held for review.
 */

/**
 * Titles the gate cannot infer from wording, listed by hand.
 *
 * "Love Under His Command" names nothing a word list can catch: no tag, no
 * phrase, no marker. It is a BL series because the owner says it is, and the
 * only honest way to encode that is a list someone maintains. Adding a title
 * here is a one-line change and a reviewable one, which is the point; the
 * alternative is a model guessing and being wrong in silence.
 */
const KNOWN = [
  /love\s+under\s+his\s+command/i,
  /good\s+boy\s+for\s+the\s+mafia\s+boss/i,
  /the\s+rival\s+who\s+became\s+my\s+boyfriend/i,
];

/** Explicit markers that name the relationship itself. */
const STRONG = [
  // English
  /\bboys?[\s-]?love\b/i,
  /\bgirls?[\s-]?love\b/i,
  /\byaoi\b/i,
  /\byuri\b/i,
  /\bbl\s*(drama|series|novel|anime)\b/i,
  /\bgl\s*(drama|series|novel|anime)\b/i,
  /\b(male|man)\s*[/\-x×]\s*(male|man)\b/i,
  /\b(female|woman)\s*[/\-x×]\s*(female|woman)\b/i,
  /\b(men|women)\s*[/\-x×]\s*(men|women)\b/i,
  /\bm\s*\/\s*m\b/i,
  /\bf\s*\/\s*f\b/i,
  /\bsame[\s-]sex\b/i,
  /\bgay\s+(romance|love|relationship)\b/i,
  /\blesbian\s+(romance|love|relationship)\b/i,
  // Chinese
  /耽美/,
  /百合/,
  /男男/,
  /女女/,
  // Arabic
  /مثلي(ة|ين|ون)?\s+(الحب|الرومانسي|حب)/,
  /حب\s+مثلي/,
];

/** Softer wording: enough to hold a row for a person, not enough to refuse it. */
const WEAK = [
  /\bgay\b/i,
  /\blesbian\b/i,
  /\bqueer\b/i,
  /\bhomoerotic\b/i,
  /مثلي/,
  /مثلية/,
];

/** A tag that means nothing on its own; listed so the intent is explicit. */
const IGNORED_TAGS = new Set(['romance', 'drama', 'love', 'bl', 'gl']);

function textOf(series) {
  const t = (v) => (typeof v === 'string' ? v : '');
  const tags = Array.isArray(series.tags)
    ? series.tags
    : (typeof series.tags === 'string' ? series.tags.split(',') : []);
  const cleanTags = tags.map((x) => String(x).trim()).filter((x) => x && !IGNORED_TAGS.has(x.toLowerCase()));
  return {
    title: [t(series.title), t(series.titleEn), t(series.titleAr), t(series.titleZh)].filter(Boolean).join(' | '),
    tags: cleanTags.join(' | '),
    synopsis: [t(series.synopsis), t(series.synopsisAr), t(series.synopsisEn), t(series.synopsisZh)].filter(Boolean).join(' | '),
  };
}

function firstMatch(list, haystack) {
  for (const re of list) {
    const m = haystack.match(re);
    if (m) return m[0];
  }
  return null;
}

/**
 * @returns {{decision:'reject'|'review'|'allow', reason:string, signal?:string, field?:string}}
 */
function classifyRelationship(series) {
  if (!series || typeof series !== 'object') return { decision: 'allow', reason: 'no series payload' };
  const { title, tags, synopsis } = textOf(series);

  const knownTitle = firstMatch(KNOWN, title);
  if (knownTitle) {
    return { decision: 'reject', field: 'known', signal: knownTitle, reason: `the title is on the hand-maintained list of same-sex romance series ("${knownTitle}")` };
  }
  const strongTitle = firstMatch(STRONG, title);
  if (strongTitle) {
    return { decision: 'reject', field: 'title', signal: strongTitle, reason: `the title names a same-sex romance ("${strongTitle}")` };
  }
  const strongTags = firstMatch(STRONG, tags);
  if (strongTags) {
    return { decision: 'reject', field: 'tags', signal: strongTags, reason: `the tags name a same-sex romance ("${strongTags}")` };
  }
  const strongSynopsis = firstMatch(STRONG, synopsis);
  if (strongSynopsis) {
    return { decision: 'review', field: 'synopsis', signal: strongSynopsis, reason: `the synopsis names a same-sex romance ("${strongSynopsis}") but the title and tags do not` };
  }
  const weak = firstMatch(WEAK, [title, tags, synopsis].join(' | '));
  if (weak) {
    return { decision: 'review', field: 'wording', signal: weak, reason: `ambiguous wording ("${weak}"); a person should decide` };
  }
  return { decision: 'allow', reason: 'no same-sex romance signal in the title, tags or synopsis' };
}

/** One line for the log, always naming the title and the reason. */
function logLine(decision, series, verdict) {
  const title = (series && (series.title || series.slug)) || '(untitled)';
  return `relationship-gate: ${decision} "${title}" - ${verdict.reason}`;
}

module.exports = { classifyRelationship, logLine, STRONG, WEAK };
