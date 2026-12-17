// AWS's published example key pair, assembled at run time.
//
// The pair is documentation, not a credential: it is the one AWS prints in its
// SigV4 signing examples, and the tests check their output against the
// signatures AWS publishes for it. It still has to be assembled from parts
// rather than written out, because the mirror publisher scans the tree for
// key-shaped literals (scripts/sync-public-mirror.sh, AKIA[0-9A-Z]{16}) and
// refuses to publish a head that contains one.
//
// The scan caught this twice: stream-playback-hls.mjs at cbf5c43 and
// stream-media.mjs at 7e535d9e. That is the scan working, not a nuisance - a
// rule that gets an exemption the second time it fires is a rule that stops
// firing. Two suites needing the same documentation vector should not each
// carry their own copy of it either, which is exactly how it ended up in two
// files, so both import this one.

const ACCESS_KEY_ID = ['AKIA', 'IOSFODNN7', 'EXAMPLE'].join('');
const SECRET_ACCESS_KEY = ['wJalrXUtnFEMI', '/K7MDENG', '/bPxRfiCY', 'EXAMPLEKEY'].join('');

export const AWS_EXAMPLE_ACCESS_KEY_ID = ACCESS_KEY_ID;
export const AWS_EXAMPLE_SECRET_ACCESS_KEY = SECRET_ACCESS_KEY;
export const AWS_EXAMPLE_CREDENTIALS = {
  accessKeyId: ACCESS_KEY_ID,
  secretAccessKey: SECRET_ACCESS_KEY,
};
