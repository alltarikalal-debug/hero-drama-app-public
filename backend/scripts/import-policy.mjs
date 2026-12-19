// The import merge policy, on its own so it can be tested without a database.
//
// An import must fill a library that is missing data. It must not undo work a
// person did by hand: before 2026-12-18 a shard that carried its own title,
// cover, Chinese title, free flag or coin price overwrote whatever the owner had
// set in the dashboard, silently and with no error - the same shape as the other
// second paths that reverted a person tonight.
//
// The rule now: a shard value fills an empty stored field and never replaces a
// non-empty one. Every skip is reported with the record, the field and both
// values, so "which of his edits would an import have eaten" is a line in the
// output. `--force` restores the old overwrite for the deliberate correction run,
// where a corrected shard must replace a wrong stored value.

export const isEmptyValue = (v) =>
  v === null || v === undefined || (typeof v === 'string' && v.trim() === '');

/// Build a picker bound to one run.
///   force   - the shard wins even over a non-empty stored value
///   onSkip  - called with { record, field, stored, shard } for every skip
export function makePickStored({ force = false, onSkip = () => {} } = {}) {
  return function pickStored(label, row, col, shardValue) {
    const have = row[col];
    if (isEmptyValue(shardValue)) return isEmptyValue(have) ? null : have;
    if (force || isEmptyValue(have)) return shardValue;
    if (String(have) !== String(shardValue)) {
      onSkip({ record: label, field: col, stored: String(have), shard: String(shardValue) });
    }
    return have;
  };
}
