'use strict';
/**
 * The clock the wall-clock dwell guards read.
 *
 * Two rules ask "how much real time has passed since X?" and are therefore
 * untestable at speed: watch-credit accrual (a report can only be credited for
 * time the server has actually seen elapse, see POST /me/watch-history) and the
 * rewarded-ad minimum dwell (a session token younger than
 * ad_min_watch_seconds cannot have played a whole ad, see POST /rewards/ad).
 *
 * Production reads real time. A test advances the clock through
 * POST /api/v1/admin/clock/advance, which needs the admin token and refuses
 * when NODE_ENV=production, so nothing can tell a deployed server that time
 * passed. Everything else in the server keeps using Date.now() directly: only
 * these dwell guards read this clock, so advancing it cannot move a day key,
 * expire a session or roll a daily cap.
 */
let offsetMs = 0;

/** Current time for the dwell guards, in milliseconds. */
const nowMs = () => Date.now() + offsetMs;

/** Move the dwell clock forward by `ms`. Returns the new total offset. */
const advance = (ms) => { offsetMs += ms; return offsetMs; };

/** Back to real time. Used by the tests and by nothing else. */
const reset = () => { offsetMs = 0; return offsetMs; };

module.exports = { nowMs, advance, reset };
